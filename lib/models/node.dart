// models/node.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
// ignore: unused_import
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../widgets/message_bubble.dart';

/// Represents a network node in the NodeLink 2 system
class Node {
  final String macAddress;
  final String displayName;
  final bool isAdmin;
  final bool isConnected;
  final DateTime lastActive;

  const Node({
    required this.macAddress,
    required this.displayName,
    required this.isAdmin,
    required this.isConnected,
    required this.lastActive,
  });

  /// Create a copy of this node with updated fields
  Node copyWith({
    String? macAddress,
    String? displayName,
    bool? isAdmin,
    bool? isConnected,
    DateTime? lastActive,
  }) {
    return Node(
      macAddress: macAddress ?? this.macAddress,
      displayName: displayName ?? this.displayName,
      isAdmin: isAdmin ?? this.isAdmin,
      isConnected: isConnected ?? this.isConnected,
      lastActive: lastActive ?? this.lastActive,
    );
  }

  /// Convert node to JSON for network transmission
  Map<String, dynamic> toJson() {
    return {
      'macAddress': macAddress,
      'displayName': displayName,
      'isAdmin': isAdmin,
      'isConnected': isConnected,
      'lastActive': lastActive.toIso8601String(),
    };
  }

  /// Create node from JSON data
  factory Node.fromJson(Map<String, dynamic> json) {
    return Node(
      macAddress: json['macAddress'] as String,
      displayName: json['displayName'] as String,
      isAdmin: json['isAdmin'] as bool,
      isConnected: json['isConnected'] as bool,
      lastActive: DateTime.parse(json['lastActive'] as String),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Node &&
        other.macAddress == macAddress &&
        other.displayName == displayName &&
        other.isAdmin == isAdmin &&
        other.isConnected == isConnected &&
        other.lastActive == lastActive;
  }

  @override
  int get hashCode {
    return Object.hash(
      macAddress,
      displayName,
      isAdmin,
      isConnected,
      lastActive,
    );
  }

  @override
  String toString() {
    return 'Node(macAddress: $macAddress, displayName: $displayName, isAdmin: $isAdmin, isConnected: $isConnected, lastActive: $lastActive)';
  }
}

/// Core singleton class managing NodeLink 2 network operations
/// Handles node discovery, messaging, and network state management
class NodeManager {
  static NodeManager? _instance;
  static NodeManager get instance => _instance ??= NodeManager._();

  NodeManager._();

  // Network configuration
  static const int _broadcastPort = 8888;
  static const int _tcpPort = 8889;
  static const String _networkSignature = 'NODELINK2';

  // Current node state
  Node? _currentNode;
  bool _isInitialized = false;
  bool _isNetworkActive = false;

  // Network sockets
  RawDatagramSocket? _udpSocket;
  ServerSocket? _tcpServer;
  final Map<String, Socket> _clientConnections = {};

  // State management with ValueNotifiers for UI reactivity
  final ValueNotifier<List<Node>> _nodesNotifier = ValueNotifier([]);
  final ValueNotifier<List<ChatMessage>> _messagesNotifier = ValueNotifier([]);
  final ValueNotifier<bool> _networkStatusNotifier = ValueNotifier(false);

  // Stream controllers for events
  final StreamController<Node> _nodeConnectedController =
      StreamController.broadcast();
  final StreamController<Node> _nodeDisconnectedController =
      StreamController.broadcast();
  final StreamController<ChatMessage> _messageReceivedController =
      StreamController.broadcast();

  // Public getters
  Node? get currentNode => _currentNode;
  bool get isInitialized => _isInitialized;
  bool get isNetworkActive => _isNetworkActive;

  ValueListenable<List<Node>> get nodesListenable => _nodesNotifier;
  ValueListenable<List<ChatMessage>> get messagesListenable =>
      _messagesNotifier;
  ValueListenable<bool> get networkStatusListenable => _networkStatusNotifier;

  Stream<Node> get onNodeConnected => _nodeConnectedController.stream;
  Stream<Node> get onNodeDisconnected => _nodeDisconnectedController.stream;
  Stream<ChatMessage> get onMessageReceived =>
      _messageReceivedController.stream;

  /// Initialize NodeManager with user role and display name
  Future<bool> init(String displayName, bool isAdmin) async {
    try {
      // Create current node
      _currentNode = Node(
        macAddress: isAdmin
            ? 'ADMIN-${DateTime.now().millisecondsSinceEpoch}'
            : 'CLIENT-${DateTime.now().millisecondsSinceEpoch}',
        displayName: displayName,
        isAdmin: isAdmin,
        isConnected: true,
        lastActive: DateTime.now(),
      );

      if (isAdmin) {
        await _startAsAdmin();
      } else {
        await _startAsClient();
      }

      _isInitialized = true;
      _networkStatusNotifier.value = true;

      // Add system welcome message
      _addSystemMessage('Connected to NodeLink 2 network');

      return true;
    } catch (e) {
      debugPrint('NodeManager init failed: $e');
      return false;
    }
  }

  /// Start network as admin (server mode)
  Future<void> _startAsAdmin() async {
    try {
      // Start UDP broadcast listener for client discovery
      _udpSocket =
          await RawDatagramSocket.bind(InternetAddress.anyIPv4, _broadcastPort);
      _udpSocket!.broadcastEnabled = true;
      _udpSocket!.listen(_handleUdpMessage);

      // Start TCP server for client connections
      _tcpServer = await ServerSocket.bind(InternetAddress.anyIPv4, _tcpPort);
      _tcpServer!.listen(_handleNewTcpConnection);

      _isNetworkActive = true;
      debugPrint(
          'Admin server started on ports $_broadcastPort (UDP) and $_tcpPort (TCP)');

      // Add current admin node to list
      _addNode(_currentNode!);
    } catch (e) {
      debugPrint('Failed to start admin server: $e');
      rethrow;
    }
  }

  /// Start network as client (connect to admin)
  Future<void> _startAsClient() async {
    try {
      // Discover admin via UDP broadcast
      final adminAddress = await _discoverAdmin();

      if (adminAddress != null) {
        // Connect to admin via TCP
        final socket = await Socket.connect(adminAddress, _tcpPort);
        _clientConnections['ADMIN'] = socket;

        // Send join request
        await _sendJoinRequest(socket);

        // Listen for messages from admin
        socket.listen(
          _handleTcpMessage,
          onError: (error) => debugPrint('TCP client error: $error'),
          onDone: () => _handleClientDisconnection('ADMIN'),
        );

        _isNetworkActive = true;
        debugPrint('Client connected to admin at $adminAddress');
      } else {
        throw Exception('Could not discover admin node');
      }
    } catch (e) {
      debugPrint('Failed to start client: $e');
      rethrow;
    }
  }

  /// Discover admin node via UDP broadcast
  Future<InternetAddress?> _discoverAdmin() async {
    try {
      final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;

      // Send discovery request
      final discoveryMessage = json.encode({
        'type': 'discovery_request',
        'signature': _networkSignature,
        'client': _currentNode!.toJson(),
      });

      socket.send(
        utf8.encode(discoveryMessage),
        InternetAddress('255.255.255.255'),
        _broadcastPort,
      );

      // Wait for admin response
      final completer = Completer<InternetAddress?>();
      late StreamSubscription subscription;

      subscription = socket.listen((event) {
        if (event == RawSocketEvent.read) {
          final datagram = socket.receive();
          if (datagram != null) {
            try {
              final message = json.decode(utf8.decode(datagram.data));
              if (message['type'] == 'discovery_response' &&
                  message['signature'] == _networkSignature) {
                subscription.cancel();
                socket.close();
                completer.complete(datagram.address);
              }
            } catch (e) {
              debugPrint('Error parsing discovery response: $e');
            }
          }
        }
      });

      // Timeout after 5 seconds
      Timer(const Duration(seconds: 5), () {
        if (!completer.isCompleted) {
          subscription.cancel();
          socket.close();
          completer.complete(null);
        }
      });

      return await completer.future;
    } catch (e) {
      debugPrint('Discovery failed: $e');
      return null;
    }
  }

  /// Handle UDP messages (admin side)
  void _handleUdpMessage(RawSocketEvent event) {
    if (event == RawSocketEvent.read && _currentNode?.isAdmin == true) {
      final datagram = _udpSocket!.receive();
      if (datagram != null) {
        try {
          final message = json.decode(utf8.decode(datagram.data));

          if (message['type'] == 'discovery_request' &&
              message['signature'] == _networkSignature) {
            // Send discovery response
            final response = json.encode({
              'type': 'discovery_response',
              'signature': _networkSignature,
              'admin': _currentNode!.toJson(),
            });

            _udpSocket!.send(
              utf8.encode(response),
              datagram.address,
              datagram.port,
            );
          }
        } catch (e) {
          debugPrint('Error handling UDP message: $e');
        }
      }
    }
  }

  /// Handle new TCP connections (admin side)
  void _handleNewTcpConnection(Socket socket) {
    debugPrint('New TCP connection from ${socket.remoteAddress}');

    socket.listen(
      (data) => _handleTcpMessage(data, socket),
      onError: (error) => debugPrint('TCP connection error: $error'),
      onDone: () => _handleClientDisconnection(socket.remoteAddress.toString()),
    );
  }

  /// Handle TCP messages
  void _handleTcpMessage(List<int> data, [Socket? socket]) {
    try {
      final message = json.decode(utf8.decode(data));

      switch (message['type']) {
        case 'join_request':
          if (_currentNode?.isAdmin == true) {
            _handleJoinRequest(message, socket!);
          }
          break;
        case 'chat_message':
          _handleChatMessage(message);
          break;
        case 'node_update':
          _handleNodeUpdate(message);
          break;
        case 'system_message':
          _handleSystemMessage(message);
          break;
      }
    } catch (e) {
      debugPrint('Error handling TCP message: $e');
    }
  }

  /// Handle join request from client
  void _handleJoinRequest(Map<String, dynamic> message, Socket socket) {
    try {
      final clientNode = Node.fromJson(message['client']);
      _clientConnections[clientNode.macAddress] = socket;

      // Add client to nodes list
      _addNode(clientNode);

      // Send welcome message
      sendChatMessage('${clientNode.displayName} joined the network',
          isAdmin: true, isSystem: true);

      // Send current network state to new client
      final networkState = {
        'type': 'network_state',
        'nodes': _nodesNotifier.value.map((n) => n.toJson()).toList(),
        'messages':
            _messagesNotifier.value.map((m) => _chatMessageToJson(m)).toList(),
      };

      socket.add(utf8.encode(json.encode(networkState)));
    } catch (e) {
      debugPrint('Error handling join request: $e');
    }
  }

  /// Send join request to admin
  Future<void> _sendJoinRequest(Socket socket) async {
    final joinRequest = {
      'type': 'join_request',
      'client': _currentNode!.toJson(),
    };

    socket.add(utf8.encode(json.encode(joinRequest)));
  }

  /// Handle chat message
  void _handleChatMessage(Map<String, dynamic> message) {
    final chatMessage = ChatMessage(
      content: message['content'],
      sender: message['sender'],
      timestamp: DateTime.parse(message['timestamp']),
      isAdmin: message['isAdmin'] ?? false,
      isSystem: message['isSystem'] ?? false,
    );

    _addMessage(chatMessage);
    _messageReceivedController.add(chatMessage);
  }

  /// Handle node updates
  void _handleNodeUpdate(Map<String, dynamic> message) {
    final updatedNode = Node.fromJson(message['node']);
    _updateNode(updatedNode);
  }

  /// Handle system messages
  void _handleSystemMessage(Map<String, dynamic> message) {
    _addSystemMessage(message['content']);
  }

  /// Send chat message to network
  void sendChatMessage(String content,
      {required bool isAdmin, bool isSystem = false}) {
    final message = ChatMessage(
      content: content,
      sender: isSystem
          ? '[System]'
          : (isAdmin ? '[Admin]' : '> ${_currentNode?.displayName}'),
      timestamp: DateTime.now(),
      isAdmin: isAdmin,
      isSystem: isSystem,
      isOwnMessage: !isSystem,
    );

    _addMessage(message);

    // Broadcast message to network
    final messageData = {
      'type': 'chat_message',
      'content': content,
      'sender': message.sender,
      'timestamp': message.timestamp.toIso8601String(),
      'isAdmin': isAdmin,
      'isSystem': isSystem,
    };

    _broadcastMessage(messageData);
  }

  /// Remove node (admin only)
  Future<bool> removeNode(String macAddress) async {
    if (_currentNode?.isAdmin != true) return false;

    try {
      final socket = _clientConnections[macAddress];
      if (socket != null) {
        socket.close();
        _clientConnections.remove(macAddress);
      }

      final removedNode = _removeNode(macAddress);
      if (removedNode != null) {
        sendChatMessage('${removedNode.displayName} was removed by admin',
            isAdmin: true, isSystem: true);
        return true;
      }

      return false;
    } catch (e) {
      debugPrint('Error removing node: $e');
      return false;
    }
  }

  /// Rename node (admin only)
  Future<bool> renameNode(String macAddress, String newName) async {
    if (_currentNode?.isAdmin != true) return false;

    try {
      final node = _nodesNotifier.value.firstWhere(
        (n) => n.macAddress == macAddress,
        orElse: () => throw Exception('Node not found'),
      );

      final updatedNode = node.copyWith(displayName: newName);
      _updateNode(updatedNode);

      // Broadcast update
      final updateData = {
        'type': 'node_update',
        'node': updatedNode.toJson(),
      };
      _broadcastMessage(updateData);

      return true;
    } catch (e) {
      debugPrint('Error renaming node: $e');
      return false;
    }
  }

  /// Broadcast message to all connected clients
  void _broadcastMessage(Map<String, dynamic> message) {
    final data = utf8.encode(json.encode(message));

    for (final socket in _clientConnections.values) {
      try {
        socket.add(data);
      } catch (e) {
        debugPrint('Error broadcasting to client: $e');
      }
    }
  }

  /// Add node to network
  void _addNode(Node node) {
    final nodes = List<Node>.from(_nodesNotifier.value);
    final existingIndex =
        nodes.indexWhere((n) => n.macAddress == node.macAddress);

    if (existingIndex != -1) {
      nodes[existingIndex] = node;
    } else {
      nodes.add(node);
      _nodeConnectedController.add(node);
    }

    _nodesNotifier.value = nodes;
  }

  /// Update node in network
  void _updateNode(Node node) {
    final nodes = List<Node>.from(_nodesNotifier.value);
    final index = nodes.indexWhere((n) => n.macAddress == node.macAddress);

    if (index != -1) {
      nodes[index] = node;
      _nodesNotifier.value = nodes;
    }
  }

  /// Remove node from network
  Node? _removeNode(String macAddress) {
    final nodes = List<Node>.from(_nodesNotifier.value);
    final index = nodes.indexWhere((n) => n.macAddress == macAddress);

    if (index != -1) {
      final removedNode = nodes.removeAt(index);
      _nodesNotifier.value = nodes;
      _nodeDisconnectedController.add(removedNode);
      return removedNode;
    }

    return null;
  }

  /// Add message to chat
  void _addMessage(ChatMessage message) {
    final messages = List<ChatMessage>.from(_messagesNotifier.value);
    messages.add(message);
    _messagesNotifier.value = messages;
  }

  /// Add system message
  void _addSystemMessage(String content) {
    final message = ChatMessage(
      content: content,
      sender: '[System]',
      timestamp: DateTime.now(),
      isSystem: true,
    );
    _addMessage(message);
  }

  /// Handle client disconnection
  void _handleClientDisconnection(String identifier) {
    _clientConnections.remove(identifier);
    // Note: In a real implementation, you'd identify the node by IP and remove it
    debugPrint('Client disconnected: $identifier');
  }

  /// Convert ChatMessage to JSON for network transmission
  Map<String, dynamic> _chatMessageToJson(ChatMessage message) {
    return {
      'content': message.content,
      'sender': message.sender,
      'timestamp': message.timestamp.toIso8601String(),
      'isAdmin': message.isAdmin,
      'isSystem': message.isSystem,
      'isOwnMessage': message.isOwnMessage,
    };
  }

  /// Shutdown network and cleanup resources
  Future<void> shutdown() async {
    try {
      // Close all client connections
      for (final socket in _clientConnections.values) {
        socket.close();
      }
      _clientConnections.clear();

      // Close server sockets
      _udpSocket?.close();
      _tcpServer?.close();

      // Reset state
      _isNetworkActive = false;
      _isInitialized = false;
      _networkStatusNotifier.value = false;
      _nodesNotifier.value = [];
      _messagesNotifier.value = [];

      debugPrint('NodeManager shutdown complete');
    } catch (e) {
      debugPrint('Error during shutdown: $e');
    }
  }

  /// Dispose resources
  void dispose() {
    _nodeConnectedController.close();
    _nodeDisconnectedController.close();
    _messageReceivedController.close();
    _nodesNotifier.dispose();
    _messagesNotifier.dispose();
    _networkStatusNotifier.dispose();
  }
}

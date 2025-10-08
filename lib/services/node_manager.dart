// services/node_manager.dart
// ignore_for_file: unused_local_variable, duplicate_ignore

import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../models/node.dart';
import '../widgets/message_bubble.dart';
import 'udp_service.dart';

/// High-level network and chat management service
/// Manages connected nodes, chat messages, and network operations
class NodeManager {
  static NodeManager? _instance;
  static NodeManager get instance => _instance ??= NodeManager._();

  NodeManager._();

  final UdpService _udpService = UdpService();
  StreamSubscription<String>? _messageSubscription;
  Timer? _heartbeatTimer;
  Timer? _nodeCleanupTimer;

  // State management
  final ValueNotifier<List<Node>> _nodesNotifier = ValueNotifier([]);
  final ValueNotifier<List<ChatMessage>> _messagesNotifier = ValueNotifier([]);
  final ValueNotifier<bool> _isConnectedNotifier = ValueNotifier(false);

  // Current node info
  Node? _currentNode;
  bool _isInitialized = false;
  final List<String> _messageBuffer = [];

  // Protocol constants
  static const String _protocolVersion = '2.0';
  static const Duration _heartbeatInterval = Duration(seconds: 15);
  static const Duration _nodeTimeoutDuration = Duration(seconds: 45);

  /// Expose state as read-only ValueListenables
  ValueListenable<List<Node>> get nodesListenable => _nodesNotifier;
  ValueListenable<List<ChatMessage>> get messagesListenable =>
      _messagesNotifier;
  ValueListenable<bool> get isConnectedListenable => _isConnectedNotifier;

  /// Current connected nodes
  List<Node> get nodes => List.unmodifiable(_nodesNotifier.value);

  /// Current chat messages
  List<ChatMessage> get messages => List.unmodifiable(_messagesNotifier.value);

  /// Current node information
  Node? get currentNode => _currentNode;

  /// Whether the service is connected and ready
  bool get isConnected => _isConnectedNotifier.value;

  /// Initialize the NodeManager with user info
  Future<void> init(String displayName, bool isAdmin) async {
    if (_isInitialized) {
      print('NodeManager: Already initialized');
      return;
    }

    try {
      print(
          'NodeManager: Initializing for $displayName (${isAdmin ? 'Admin' : 'Client'})');

      // Initialize UDP service
      await _udpService.initialize();
      print('NodeManager: UDP service initialized');

      // Create current node
      _currentNode = Node(
        macAddress: await _generateMacAddress(),
        displayName: displayName,
        isAdmin: isAdmin,
        isConnected: true,
        lastActive: DateTime.now(),
      );

      print(
          'NodeManager: Current node created with MAC: ${_currentNode!.macAddress}');

      // Set up message listener
      _messageSubscription =
          _udpService.onMessage.listen(_handleIncomingMessage);
      print('NodeManager: Message listener set up');

      // Start periodic tasks
      _startHeartbeat();
      _startNodeCleanup();

      // Send buffered messages
      _flushMessageBuffer();

      // Announce presence
      await _announcePresence();

      _isConnectedNotifier.value = true;
      _isInitialized = true;

      // Add welcome message
      _addSystemMessage('Connected to NodeLink 2 network');

      print(
          'NodeManager initialized for ${_currentNode!.displayName} (${isAdmin ? 'Admin' : 'Client'})');
    } catch (e) {
      print('NodeManager ERROR: Failed to initialize: $e');
      _isConnectedNotifier.value = false;
      rethrow;
    }
  }

  /// Send a chat message
  void sendChatMessage(String text, {required bool isAdmin}) {
    if (text.trim().isEmpty) {
      print('NodeManager: Cannot send empty message');
      return;
    }

    print('NodeManager: Sending chat message: "${text.trim()}"');

    final message = ChatMessage(
      content: text.trim(),
      sender: isAdmin
          ? '[${_currentNode?.displayName ?? 'Admin'}]'
          : '> ${_currentNode?.displayName ?? 'User'}',
      timestamp: DateTime.now(),
      isAdmin: isAdmin,
      isOwnMessage: true,
    );

    // Add to local messages immediately
    _addMessage(message);
    print('NodeManager: Added message to local chat');

    // Send over network
    _sendNetworkMessage({
      'type': 'chat',
      'content': text.trim(),
      'sender': _currentNode?.displayName ?? 'Unknown',
      'isAdmin': isAdmin,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
      'nodeId': _currentNode?.macAddress,
    });
  }

  /// Send admin command to remove a node
  Future<void> removeNode(String macAddress) async {
    if (_currentNode?.isAdmin != true) {
      throw UnauthorizedException('Only admin can remove nodes');
    }

    print('NodeManager: Admin removing node: $macAddress');

    // Find the node
    final nodeToRemove = _nodesNotifier.value.firstWhere(
      (node) => node.macAddress == macAddress,
      orElse: () => throw NotFoundException('Node not found'),
    );

    // Send removal command
    await _sendNetworkMessage({
      'type': 'admin_remove',
      'targetNode': macAddress,
      'adminId': _currentNode!.macAddress,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });

    // Remove from local list
    _removeNode(macAddress);

    // Add system message
    _addSystemMessage(
        '${nodeToRemove.displayName} was removed from the network');
  }

  /// Send admin command to rename a node
  Future<void> renameNode(String macAddress, String newName) async {
    if (_currentNode?.isAdmin != true) {
      throw UnauthorizedException('Only admin can rename nodes');
    }

    print('NodeManager: Admin renaming node $macAddress to $newName');

    await _sendNetworkMessage({
      'type': 'admin_rename',
      'targetNode': macAddress,
      'newName': newName,
      'adminId': _currentNode!.macAddress,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });

    // Update local node
    _updateNodeDisplayName(macAddress, newName);

    _addSystemMessage('Node renamed to $newName');
  }

  /// Handle incoming network messages
  void _handleIncomingMessage(String rawData) {
    print('NodeManager: Received raw message: $rawData');

    try {
      final data = jsonDecode(rawData) as Map<String, dynamic>;
      final type = data['type'] as String?;
      final fromNodeId = data['from'] as String?;

      print(
          'NodeManager: Processing message type: $type from node: $fromNodeId');

      // Skip messages from our own node ID (better than IP-based filtering)
      if (fromNodeId == _currentNode?.macAddress) {
        print('NodeManager: Ignoring message from own node ID');
        return;
      }

      switch (type) {
        case 'presence':
          _handlePresenceMessage(data);
          break;
        case 'chat':
          _handleChatMessage(data);
          break;
        case 'heartbeat':
          _handleHeartbeatMessage(data);
          break;
        case 'admin_remove':
          _handleAdminRemove(data);
          break;
        case 'admin_rename':
          _handleAdminRename(data);
          break;
        case 'disconnect':
          _handleDisconnectMessage(data);
          break;
        case 'discover':
          _handleDiscoverMessage(data);
          break;
        case 'announce':
          _handleAnnounceMessage(data);
          break;
        default:
          print('NodeManager: Unknown message type: $type');
      }
    } catch (e) {
      print('NodeManager ERROR: Failed to parse incoming message: $e');
    }
  }

  /// Handle presence announcements from other nodes
  void _handlePresenceMessage(Map<String, dynamic> data) {
    try {
      final nodeId = data['nodeId'] as String;
      final displayName = data['displayName'] as String;
      final isAdmin = data['isAdmin'] as bool? ?? false;
      final timestamp =
          data['timestamp'] as int? ?? DateTime.now().millisecondsSinceEpoch;

      print(
          'NodeManager: Presence from $displayName ($nodeId), admin: $isAdmin');

      // Don't add ourselves
      if (nodeId == _currentNode?.macAddress) {
        print('NodeManager: Ignoring own presence message');
        return;
      }

      final existingNodeIndex = _nodesNotifier.value.indexWhere(
        (node) => node.macAddress == nodeId,
      );

      final node = Node(
        macAddress: nodeId,
        displayName: displayName,
        isAdmin: isAdmin,
        isConnected: true,
        lastActive: DateTime.fromMillisecondsSinceEpoch(timestamp),
      );

      if (existingNodeIndex >= 0) {
        // Update existing node
        final updatedNodes = List<Node>.from(_nodesNotifier.value);
        updatedNodes[existingNodeIndex] = node;
        _nodesNotifier.value = updatedNodes;
        print('NodeManager: Updated existing node: $displayName');
      } else {
        // Add new node
        _nodesNotifier.value = [..._nodesNotifier.value, node];
        _addSystemMessage('$displayName joined the network');
        print('NodeManager: Added new node: $displayName');
      }
    } catch (e) {
      print('NodeManager ERROR: Failed to handle presence message: $e');
    }
  }

  /// Handle incoming chat messages
  void _handleChatMessage(Map<String, dynamic> data) {
    try {
      final content = data['content'] as String;
      final sender = data['sender'] as String;
      final isAdmin = data['isAdmin'] as bool? ?? false;
      final timestamp =
          data['timestamp'] as int? ?? DateTime.now().millisecondsSinceEpoch;
      final nodeId = data['nodeId'] as String?;

      print('NodeManager: Chat message from $sender ($nodeId): "$content"');

      // Don't show messages from ourselves
      if (nodeId == _currentNode?.macAddress) {
        print('NodeManager: Ignoring own chat message');
        return;
      }

      final message = ChatMessage(
        content: content,
        sender: isAdmin ? '[$sender]' : '< $sender',
        timestamp: DateTime.fromMillisecondsSinceEpoch(timestamp),
        isAdmin: isAdmin,
        isOwnMessage: false,
      );

      _addMessage(message);
      print('NodeManager: Added incoming chat message to UI');
    } catch (e) {
      print('NodeManager ERROR: Failed to handle chat message: $e');
    }
  }

  /// Handle node discovery requests
  void _handleDiscoverMessage(Map<String, dynamic> data) {
    print('NodeManager: Received discovery request, sending presence');
    _announcePresence();
  }

  /// Handle node announcements
  void _handleAnnounceMessage(Map<String, dynamic> data) {
    // Treat announce messages as presence messages for compatibility
    _handlePresenceMessage(data);
  }

  /// Handle heartbeat messages
  void _handleHeartbeatMessage(Map<String, dynamic> data) {
    try {
      final nodeId = data['nodeId'] as String;
      final timestamp =
          data['timestamp'] as int? ?? DateTime.now().millisecondsSinceEpoch;

      // Don't process our own heartbeat
      if (nodeId == _currentNode?.macAddress) return;

      // Update node's last active time
      _updateNodeLastActive(
          nodeId, DateTime.fromMillisecondsSinceEpoch(timestamp));

      print('NodeManager: Updated heartbeat for node: $nodeId');
    } catch (e) {
      print('NodeManager ERROR: Failed to handle heartbeat message: $e');
    }
  }

  /// Handle admin remove commands
  void _handleAdminRemove(Map<String, dynamic> data) {
    try {
      final targetNode = data['targetNode'] as String;
      final adminId = data['adminId'] as String;

      print(
          'NodeManager: Admin remove command - target: $targetNode, admin: $adminId');

      // Check if we're the target
      if (targetNode == _currentNode?.macAddress) {
        _addSystemMessage('You have been removed from the network by admin');
        disconnect();
        return;
      }

      // Remove the node from our list
      _removeNode(targetNode);
    } catch (e) {
      print('NodeManager ERROR: Failed to handle admin remove: $e');
    }
  }

  /// Handle admin rename commands
  void _handleAdminRename(Map<String, dynamic> data) {
    try {
      final targetNode = data['targetNode'] as String;
      final newName = data['newName'] as String;
      final adminId = data['adminId'] as String;

      print(
          'NodeManager: Admin rename command - target: $targetNode, newName: $newName');

      // Check if we're the target
      if (targetNode == _currentNode?.macAddress) {
        _currentNode = _currentNode?.copyWith(displayName: newName);
        _addSystemMessage(
            'Your display name was changed to "$newName" by admin');
      }

      // Update the node in our list
      _updateNodeDisplayName(targetNode, newName);
    } catch (e) {
      print('NodeManager ERROR: Failed to handle admin rename: $e');
    }
  }

  /// Handle disconnect messages
  void _handleDisconnectMessage(Map<String, dynamic> data) {
    try {
      final nodeId = data['nodeId'] as String;
      final displayName = data['displayName'] as String?;

      print('NodeManager: Node disconnect - $nodeId ($displayName)');

      _removeNode(nodeId);
      if (displayName != null) {
        _addSystemMessage('$displayName left the network');
      }
    } catch (e) {
      print('NodeManager ERROR: Failed to handle disconnect message: $e');
    }
  }

  /// Send network message
  Future<void> _sendNetworkMessage(Map<String, dynamic> data) async {
    try {
      // Add protocol info
      data['protocol'] = _protocolVersion;
      data['from'] = _currentNode?.macAddress;

      final jsonData = jsonEncode(data);
      print('NodeManager: Sending network message: $jsonData');

      if (_udpService.isInitialized) {
        await _udpService.sendBroadcast(jsonData);
      } else {
        // Buffer the message if not ready
        _messageBuffer.add(jsonData);
        print('NodeManager: Buffered message (service not ready)');
      }
    } catch (e) {
      print('NodeManager ERROR: Failed to send network message: $e');
    }
  }

  /// Announce our presence to the network
  Future<void> _announcePresence() async {
    if (_currentNode == null) return;

    print('NodeManager: Announcing presence');

    await _sendNetworkMessage({
      'type': 'presence',
      'nodeId': _currentNode!.macAddress,
      'displayName': _currentNode!.displayName,
      'isAdmin': _currentNode!.isAdmin,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
  }

  /// Start periodic heartbeat
  void _startHeartbeat() {
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (_) async {
      if (_currentNode != null && _isConnectedNotifier.value) {
        print('NodeManager: Sending heartbeat');
        await _sendNetworkMessage({
          'type': 'heartbeat',
          'nodeId': _currentNode!.macAddress,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        });
      }
    });

    print('NodeManager: Heartbeat timer started');
  }

  /// Start periodic node cleanup (remove stale nodes)
  void _startNodeCleanup() {
    _nodeCleanupTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _cleanupStaleNodes();
    });

    print('NodeManager: Node cleanup timer started');
  }

  /// Remove nodes that haven't been seen for a while
  void _cleanupStaleNodes() {
    final now = DateTime.now();
    final staleNodes = <Node>[];

    for (final node in _nodesNotifier.value) {
      if (now.difference(node.lastActive) > _nodeTimeoutDuration) {
        staleNodes.add(node);
      }
    }

    if (staleNodes.isNotEmpty) {
      final updatedNodes = _nodesNotifier.value
          .where(
            (node) => !staleNodes.contains(node),
          )
          .toList();

      _nodesNotifier.value = updatedNodes;

      for (final node in staleNodes) {
        _addSystemMessage('${node.displayName} disconnected (timeout)');
        print('NodeManager: Removed stale node: ${node.displayName}');
      }
    }
  }

  /// Flush buffered messages
  void _flushMessageBuffer() {
    if (_messageBuffer.isEmpty) return;

    print('NodeManager: Flushing ${_messageBuffer.length} buffered messages');

    for (final message in _messageBuffer) {
      _udpService.sendBroadcast(message).catchError((e) {
        print('NodeManager ERROR: Failed to send buffered message: $e');
      });
    }

    _messageBuffer.clear();
  }

  /// Add message to chat
  void _addMessage(ChatMessage message) {
    _messagesNotifier.value = [..._messagesNotifier.value, message];
    print('NodeManager: Added message to chat: ${message.content}');
  }

  /// Add system message
  void _addSystemMessage(String content) {
    final message = ChatMessage(
      content: content,
      sender: '< System',
      timestamp: DateTime.now(),
      isSystem: true,
    );
    _addMessage(message);
  }

  /// Update node's last active time
  void _updateNodeLastActive(String macAddress, DateTime timestamp) {
    final nodeIndex = _nodesNotifier.value.indexWhere(
      (node) => node.macAddress == macAddress,
    );

    if (nodeIndex >= 0) {
      final updatedNodes = List<Node>.from(_nodesNotifier.value);
      updatedNodes[nodeIndex] = updatedNodes[nodeIndex].copyWith(
        lastActive: timestamp,
        isConnected: true,
      );
      _nodesNotifier.value = updatedNodes;
    }
  }

  /// Update node display name
  void _updateNodeDisplayName(String macAddress, String newName) {
    final nodeIndex = _nodesNotifier.value.indexWhere(
      (node) => node.macAddress == macAddress,
    );

    if (nodeIndex >= 0) {
      final updatedNodes = List<Node>.from(_nodesNotifier.value);
      updatedNodes[nodeIndex] = updatedNodes[nodeIndex].copyWith(
        displayName: newName,
      );
      _nodesNotifier.value = updatedNodes;
      print('NodeManager: Updated node display name: $newName');
    }
  }

  /// Remove node from list
  void _removeNode(String macAddress) {
    _nodesNotifier.value = _nodesNotifier.value
        .where(
          (node) => node.macAddress != macAddress,
        )
        .toList();
  }

  /// Generate a unique MAC address for this device
  Future<String> _generateMacAddress() async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final random = timestamp % 10000;
    final macAddress = 'NODE-$timestamp-$random';
    print('NodeManager: Generated MAC address: $macAddress');
    return macAddress;
  }

  /// Disconnect from network
  Future<void> disconnect() async {
    if (!_isInitialized) return;

    print('NodeManager: Disconnecting from network...');

    try {
      // Send disconnect message
      if (_currentNode != null) {
        await _sendNetworkMessage({
          'type': 'disconnect',
          'nodeId': _currentNode!.macAddress,
          'displayName': _currentNode!.displayName,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        });
      }

      // Cleanup
      _heartbeatTimer?.cancel();
      _heartbeatTimer = null;

      _nodeCleanupTimer?.cancel();
      _nodeCleanupTimer = null;

      _messageSubscription?.cancel();
      _messageSubscription = null;

      _udpService.dispose();

      _isConnectedNotifier.value = false;
      _isInitialized = false;
      _currentNode = null;

      // Clear state
      _nodesNotifier.value = [];
      _messagesNotifier.value = [];

      print('NodeManager: Disconnected successfully');
    } catch (e) {
      print('NodeManager ERROR: Error during disconnect: $e');
    }
  }

  /// Dispose of the service
  void dispose() {
    print('NodeManager: Disposing service...');
    disconnect();
    _nodesNotifier.dispose();
    _messagesNotifier.dispose();
    _isConnectedNotifier.dispose();
    print('NodeManager: Service disposed');
  }
}

/// Exception thrown when unauthorized operation is attempted
class UnauthorizedException implements Exception {
  final String message;
  UnauthorizedException(this.message);

  @override
  String toString() => 'UnauthorizedException: $message';
}

/// Exception thrown when resource is not found
class NotFoundException implements Exception {
  final String message;
  NotFoundException(this.message);

  @override
  String toString() => 'NotFoundException: $message';
}

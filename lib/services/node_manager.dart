// services/node_manager.dart (COMPLETE FIXED VERSION - IP Extraction Fixed)
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/node.dart';
import '../widgets/message_bubble.dart';
import 'udp_service.dart';
import 'tcp_service.dart';

/// High-level network and chat management service with TCP support
class NodeManager {
  static NodeManager? _instance;
  static NodeManager get instance => _instance ??= NodeManager._();

  NodeManager._();

  final UdpService _udpService = UdpService();
  final TcpService _tcpService = TcpService(port: 5002);
  
  StreamSubscription<String>? _udpSubscription;
  StreamSubscription<TcpMessage>? _tcpSubscription;
  Timer? _heartbeatTimer;
  Timer? _nodeCleanupTimer;
  Timer? _tcpHealthCheckTimer;
  Timer? _ipAnnounceTimer;

  // Stream controllers
  final StreamController<Map<String, dynamic>> _directMessageController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<DirectMessageDisplay> _directMessageDisplayController =
      StreamController<DirectMessageDisplay>.broadcast();

  // NEW: Message persistence - stores all direct messages
  final Map<String, List<DirectMessageDisplay>> _messageHistory = {};
  
  // NEW: Unread message tracking for admin
  final Map<String, int> _unreadCounts = {};
  final StreamController<Map<String, int>> _unreadCountsController =
      StreamController<Map<String, int>>.broadcast();

  // State management
  final ValueNotifier<List<Node>> _nodesNotifier = ValueNotifier([]);
  final ValueNotifier<List<ChatMessage>> _messagesNotifier = ValueNotifier([]);
  final ValueNotifier<bool> _isConnectedNotifier = ValueNotifier(false);

  // Current node info
  Node? _currentNode;
  bool _isInitialized = false;
  String? _adminIp;
  String? _myLocalIp;
  final Map<String, String> _nodeIdToIpMap = {};
  bool _tcpConnected = false;
  int _tcpConnectionAttempts = 0;
  DateTime? _lastTcpAttempt;
  static const int _maxTcpRetries = 10;

  // Protocol constants
  static const String _protocolVersion = '3.0';
  static const Duration _heartbeatInterval = Duration(seconds: 15);
  static const Duration _nodeTimeoutDuration = Duration(seconds: 45);

  /// Expose state as read-only ValueListenables
  ValueListenable<List<Node>> get nodesListenable => _nodesNotifier;
  ValueListenable<List<ChatMessage>> get messagesListenable => _messagesNotifier;
  ValueListenable<bool> get isConnectedListenable => _isConnectedNotifier;

  /// Stream of direct messages for private conversations
  Stream<Map<String, dynamic>> get onDirectMessage => _directMessageController.stream;
  
  /// Stream for UI display (includes own messages)
  Stream<DirectMessageDisplay> get onDirectMessageDisplay => _directMessageDisplayController.stream;
  
  /// NEW: Stream of unread message counts
  Stream<Map<String, int>> get onUnreadCountsChanged => _unreadCountsController.stream;

  /// Current connected nodes
  List<Node> get nodes => List.unmodifiable(_nodesNotifier.value);

  /// Current chat messages
  List<ChatMessage> get messages => List.unmodifiable(_messagesNotifier.value);

  /// Current node information
  Node? get currentNode => _currentNode;

  /// Whether the service is connected and ready
  bool get isConnected => _isConnectedNotifier.value;
  
  /// Whether TCP is connected
  bool get isTcpConnected => _tcpConnected;

  /// Get current admin IP (for debugging)
  String? get adminIp => _adminIp;

  /// Get IP mappings (for debugging)
  Map<String, String> get ipMappings => Map.from(_nodeIdToIpMap);
  
  /// NEW: Get unread message counts
  Map<String, int> get unreadCounts => Map.from(_unreadCounts);
  
  /// NEW: Get message history for a specific conversation
  List<DirectMessageDisplay> getMessageHistory(String nodeId) {
    final key = _getConversationKey(nodeId);
    return List.unmodifiable(_messageHistory[key] ?? []);
  }
  
  /// NEW: Clear unread count for a specific client
  void clearUnreadCount(String nodeId) {
    final key = _getConversationKey(nodeId);
    if (_unreadCounts.containsKey(key)) {
      _unreadCounts.remove(key);
      _unreadCountsController.add(Map.from(_unreadCounts));
      print('✓ Cleared unread count for $nodeId');
    }
  }
  
  /// NEW: Get conversation key (consistent for both directions)
  String _getConversationKey(String nodeId) {
    if (_currentNode?.isAdmin == true) {
      return nodeId; // Admin uses client's nodeId as key
    } else {
      return 'ADMIN'; // Client always uses 'ADMIN' as key
    }
  }

  /// Initialize the NodeManager with user info
  Future<void> init(String displayName, bool isAdmin) async {
    if (_isInitialized) {
      print('NodeManager: Already initialized');
      return;
    }

    try {
      print('╔═══════════════════════════════════════════════════════════════');
      print('NodeManager: Initializing for $displayName (${isAdmin ? 'ADMIN' : 'CLIENT'})');
      print('╚═══════════════════════════════════════════════════════════════');

      // Initialize UDP service FIRST
      await _udpService.initialize();
      print('✓ UDP service initialized on port ${_udpService.port}');

      // Get local IP addresses IMMEDIATELY
      await _discoverAndStoreLocalIp();

      // Create current node
      _currentNode = Node(
        macAddress: await _generateMacAddress(),
        displayName: displayName,
        isAdmin: isAdmin,
        isConnected: true,
        lastActive: DateTime.now(),
      );

      print('✓ Node created - MAC: ${_currentNode!.macAddress}');

      // Initialize TCP based on role
      if (isAdmin) {
        await _initializeAdminTcp();
      } else {
        print('► Client mode - will connect to admin when discovered');
        _startTcpHealthCheck();
      }

      // Set up message listeners
      _udpSubscription = _udpService.onMessage.listen(_handleUdpMessage);
      _tcpSubscription = _tcpService.onMessage.listen(_handleTcpMessage);
      print('✓ Message listeners set up');

      // Start periodic tasks
      _startHeartbeat();
      _startNodeCleanup();
      _startPeriodicIpAnnounce();

      // Announce presence with IP immediately
      await Future.delayed(const Duration(milliseconds: 300));
      await _announcePresence();
      
      // Announce again after 1 second to ensure delivery
      Future.delayed(const Duration(seconds: 1), _announcePresence);

      _isConnectedNotifier.value = true;
      _isInitialized = true;

      // Add welcome message
      _addSystemMessage('Connected to NodeLink 3 network');

      print('╔═══════════════════════════════════════════════════════════════');
      print('✓ NodeManager initialization COMPLETE');
      print('  My IP: $_myLocalIp');
      print('  Admin IP: $_adminIp');
      print('  TCP Status: $_tcpConnected');
      print('╚═══════════════════════════════════════════════════════════════');
    } catch (e, stackTrace) {
      print('╔═══════════════════════════════════════════════════════════════');
      print('✗ NodeManager ERROR: Failed to initialize');
      print('Error: $e');
      print('Stack: $stackTrace');
      print('╚═══════════════════════════════════════════════════════════════');
      _isConnectedNotifier.value = false;
      rethrow;
    }
  }

  /// Discover and store local IP address
  Future<void> _discoverAndStoreLocalIp() async {
    try {
      print('► Discovering local IP address...');
      
      final localIps = await _udpService.getLocalIpAddresses();
      
      if (localIps.isNotEmpty) {
        _myLocalIp = localIps.first;
        print('✓ Local IP detected: $_myLocalIp');
        
        if (_currentNode != null) {
          _nodeIdToIpMap[_currentNode!.macAddress] = _myLocalIp!;
          print('✓ Stored own IP mapping');
        }
      } else {
        print('⚠ WARNING: No local IP addresses found, trying alternative...');
        _myLocalIp = await _getLocalIpAlternative();
        if (_myLocalIp != null) {
          print('✓ Alternative IP detection: $_myLocalIp');
        } else {
          print('✗ CRITICAL: Could not determine local IP address');
        }
      }
    } catch (e) {
      print('✗ ERROR discovering local IP: $e');
    }
  }

  /// Get local IP using alternative method
  Future<String?> _getLocalIpAlternative() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLinkLocal: false,
      );
      
      for (final interface in interfaces) {
        for (final addr in interface.addresses) {
          if (!addr.isLoopback && addr.address.startsWith('192.168.')) {
            return addr.address;
          }
        }
      }
      
      for (final interface in interfaces) {
        for (final addr in interface.addresses) {
          if (!addr.isLoopback) {
            return addr.address;
          }
        }
      }
    } catch (e) {
      print('Error getting IP alternative: $e');
    }
    return null;
  }

  /// Initialize TCP for admin
  Future<void> _initializeAdminTcp() async {
    try {
      print('► Starting TCP server...');
      await _tcpService.initializeAsServer();
      print('✓ TCP server initialized on port ${_tcpService.port}');
      
      await Future.delayed(const Duration(milliseconds: 1500));
      
      if (_myLocalIp != null && _currentNode != null) {
        _adminIp = _myLocalIp;
        _nodeIdToIpMap[_currentNode!.macAddress] = _myLocalIp!;
        print('✓ Admin IP stored: $_adminIp');
      }
      
      _tcpConnected = true;
      print('✓ TCP server ready for client connections');
    } catch (e) {
      print('✗ ERROR: Failed to initialize admin TCP: $e');
      rethrow;
    }
  }

  /// Start periodic IP announcement
  void _startPeriodicIpAnnounce() {
    _ipAnnounceTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      _announcePresence();
    });
    print('✓ Periodic IP announcement started');
  }

  /// Start TCP health check timer
  void _startTcpHealthCheck() {
    _tcpHealthCheckTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _checkAndReconnectTcp();
    });
    print('✓ TCP health check started');
  }

  /// Check TCP health and reconnect if needed
  Future<void> _checkAndReconnectTcp() async {
    if (_currentNode?.isAdmin == true) return;
    
    if (!_tcpConnected) {
      if (_adminIp != null) {
        final now = DateTime.now();
        if (_lastTcpAttempt == null || 
            now.difference(_lastTcpAttempt!) > const Duration(seconds: 5)) {
          if (_tcpConnectionAttempts < _maxTcpRetries) {
            print('► TCP health check - attempting reconnection');
            await _connectToAdminTcp(_adminIp!);
          }
        }
      } else {
        await ensureAdminIpKnown();
      }
    }
  }

  /// Ensure admin IP is known
  Future<bool> ensureAdminIpKnown() async {
    if (_adminIp != null) {
      print('✓ Admin IP already known: $_adminIp');
      return true;
    }

    print('► Searching for admin IP in node list...');
    
    final adminNodes = _nodesNotifier.value.where((n) => n.isAdmin).toList();
    
    if (adminNodes.isEmpty) {
      print('✗ No admin nodes found in network');
      return false;
    }

    final adminNode = adminNodes.first;
    final adminMac = adminNode.macAddress;
    
    print('  Found admin node: ${adminNode.displayName} ($adminMac)');
    print('  Current IP mappings: $_nodeIdToIpMap');
    
    final foundIp = _nodeIdToIpMap[adminMac];
    
    if (foundIp != null) {
      _adminIp = foundIp;
      print('✓ Admin IP found from mapping: $_adminIp');
      
      if (!_tcpConnected) {
        print('► Initiating TCP connection to admin...');
        await _connectToAdminTcp(_adminIp!);
      }
      
      return true;
    }
    
    print('✗ Admin IP not in mapping, waiting for presence broadcast...');
    return false;
  }

  /// Send a broadcast chat message via UDP
  Future<void> sendChatMessage(String text, {required bool isAdmin}) async {
    if (text.trim().isEmpty) return;

    final message = ChatMessage(
      content: text.trim(),
      sender: isAdmin
          ? '[${_currentNode?.displayName ?? 'Admin'}]'
          : '> ${_currentNode?.displayName ?? 'User'}',
      timestamp: DateTime.now(),
      isAdmin: isAdmin,
      isOwnMessage: true,
    );

    _addMessage(message);

    final messageData = {
      'type': 'chat',
      'content': text.trim(),
      'sender': _currentNode?.displayName ?? 'Unknown',
      'isAdmin': isAdmin,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
      'nodeId': _currentNode?.macAddress,
    };

    await _sendUdpMessage(messageData);
  }

  /// FIXED: Send direct message to specific client (Admin only)
  Future<void> sendDirectMessage({
    required String toNodeId,
    required String content,
  }) async {
    if (_currentNode?.isAdmin != true) {
      throw UnauthorizedException('Only admin can send direct messages to clients');
    }

    if (content.trim().isEmpty) return;

    if (!_tcpConnected || !_tcpService.isInitialized) {
      throw Exception('TCP not connected');
    }

    print('╔═══════════════════════════════════════════════════════════════');
    print('Admin sending direct message');
    print('  To Node ID: $toNodeId');
    print('  Content: "${content.trim()}"');
    print('  Current IP Mappings:');
    for (final entry in _nodeIdToIpMap.entries) {
      print('    ${entry.key} -> ${entry.value}');
    }

    final clientIp = _nodeIdToIpMap[toNodeId];
    
    if (clientIp == null) {
      print('✗ ERROR: No IP mapping for $toNodeId');
      print('  Available mappings: $_nodeIdToIpMap');
      print('  Connected TCP clients: ${_tcpService.getConnectedClientIds()}');
      print('╚═══════════════════════════════════════════════════════════════');
      throw Exception('Client not found. IP mapping missing for $toNodeId');
    }

    print('  ✓ Found client IP: $clientIp');
    
    // Verify TCP client is actually connected
    if (!_tcpService.isClientConnected(clientIp)) {
      print('✗ ERROR: TCP client not connected: $clientIp');
      print('  Connected clients: ${_tcpService.getConnectedClientIds()}');
      print('╚═══════════════════════════════════════════════════════════════');
      throw Exception('Client TCP connection not established');
    }

    print('  ✓ TCP connection verified');

    final messageData = {
      'type': 'tcp_direct',
      'content': content.trim(),
      'from': _currentNode!.macAddress,
      'to': toNodeId,
      'senderName': _currentNode!.displayName,
      'isAdmin': true,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };

    try {
      print('  ► Sending via TCP to $clientIp...');
      await _tcpService.sendToClient(clientIp, messageData);
      
      print('✓ Direct message sent successfully');
      print('╚═══════════════════════════════════════════════════════════════');
      
      // Store in message history
      final displayMessage = DirectMessageDisplay(
        content: content.trim(),
        senderName: _currentNode!.displayName,
        toNodeId: toNodeId,
        fromNodeId: _currentNode!.macAddress,
        timestamp: DateTime.now(),
        isOwn: true,
        isFromAdmin: true,
      );
      
      _storeDirectMessage(displayMessage);
      
      // Add to display stream
      _directMessageDisplayController.add(displayMessage);
      
      // Also add to raw stream
      _directMessageController.add(messageData);
      
    } catch (e) {
      print('✗ ERROR: Failed to send direct message: $e');
      print('╚═══════════════════════════════════════════════════════════════');
      rethrow;
    }
  }

  /// Send direct message to admin (Client only)
  Future<void> sendDirectToAdmin(String content) async {
    if (_currentNode?.isAdmin == true) {
      throw UnauthorizedException('Admin cannot send to admin');
    }

    if (content.trim().isEmpty) return;

    print('╔═══════════════════════════════════════════════════════════════');
    print('Client sending direct message to admin');
    print('  Content: "${content.trim()}"');
    print('  Admin IP: $_adminIp');
    print('  TCP Connected: $_tcpConnected');

    if (_adminIp == null) {
      print('► Admin IP unknown, attempting to discover...');
      final found = await ensureAdminIpKnown();
      if (!found) {
        print('✗ ERROR: Cannot find admin IP');
        throw Exception('Admin not discovered. Please wait for admin to come online.');
      }
    }

    if (!_tcpConnected || !_tcpService.isInitialized) {
      print('► TCP not connected, attempting connection...');
      await _connectToAdminTcp(_adminIp!);
      
      await Future.delayed(const Duration(seconds: 2));
      
      if (!_tcpConnected) {
        print('✗ ERROR: Failed to establish TCP connection');
        throw Exception('Cannot connect to admin. Connection failed.');
      }
    }

    final messageData = {
      'type': 'tcp_direct_to_admin',
      'content': content.trim(),
      'from': _currentNode!.macAddress,
      'senderName': _currentNode!.displayName,
      'isAdmin': false,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };

    try {
      print('► Sending via TCP to admin...');
      await _tcpService.sendToAdmin(messageData);
      
      print('✓ Direct message sent to admin successfully');
      print('╚═══════════════════════════════════════════════════════════════');
      
      // Store in message history
      final displayMessage = DirectMessageDisplay(
        content: content.trim(),
        senderName: _currentNode!.displayName,
        toNodeId: 'ADMIN',
        fromNodeId: _currentNode!.macAddress,
        timestamp: DateTime.now(),
        isOwn: true,
        isFromAdmin: false,
      );
      
      _storeDirectMessage(displayMessage);
      
      // Add to display stream
      _directMessageDisplayController.add(displayMessage);
      
      // Also add to raw stream
      _directMessageController.add(messageData);
      
    } catch (e) {
      print('✗ ERROR: Failed to send direct message to admin: $e');
      print('╚═══════════════════════════════════════════════════════════════');
      
      _tcpConnected = false;
      _addSystemMessage('Failed to send direct message. Connection lost.');
      
      rethrow;
    }
  }

  /// NEW: Store direct message in history
  void _storeDirectMessage(DirectMessageDisplay message) {
    final key = _getConversationKey(
      message.isOwn ? message.toNodeId : message.fromNodeId
    );
    
    if (!_messageHistory.containsKey(key)) {
      _messageHistory[key] = [];
    }
    
    _messageHistory[key]!.add(message);
    
    // Limit history to last 1000 messages per conversation
    if (_messageHistory[key]!.length > 1000) {
      _messageHistory[key] = _messageHistory[key]!.sublist(
        _messageHistory[key]!.length - 1000
      );
    }
    
    print('✓ Stored message in history for conversation: $key');
  }

  /// Connect to admin via TCP (client side)
  Future<void> _connectToAdminTcp(String adminIp) async {
    _lastTcpAttempt = DateTime.now();
    _tcpConnectionAttempts++;

    try {
      print('╔═══════════════════════════════════════════════════════════════');
      print('► Connecting to admin via TCP');
      print('  Admin IP: $adminIp');
      print('  Attempt: $_tcpConnectionAttempts/$_maxTcpRetries');
      
      _adminIp = adminIp;
      
      await _tcpService.initializeAsClient(adminIp);
      print('✓ TCP socket connected');
      
      await Future.delayed(const Duration(milliseconds: 1000));
      
      print('► Sending hello to admin...');
      await _tcpService.sendToAdmin({
        'type': 'tcp_hello',
        'from': _currentNode!.macAddress,
        'nodeId': _currentNode!.macAddress,
        'displayName': _currentNode!.displayName,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });
      
      print('✓ Hello sent');
      
      _tcpConnected = true;
      _tcpConnectionAttempts = 0;
      _addSystemMessage('TCP connection established with admin');
      
      print('✓ TCP connection fully established');
      print('╚═══════════════════════════════════════════════════════════════');
    } catch (e) {
      print('✗ ERROR: TCP connection failed: $e');
      print('╚═══════════════════════════════════════════════════════════════');
      _tcpConnected = false;
      
      if (_tcpConnectionAttempts >= _maxTcpRetries) {
        _addSystemMessage('Failed to connect after $_maxTcpRetries attempts');
        _tcpConnectionAttempts = 0;
      }
    }
  }

  /// Retry TCP connection manually
  Future<void> retryTcpConnection() async {
    if (_currentNode?.isAdmin == true) return;

    print('╔═══════════════════════════════════════════════════════════════');
    print('► Manual TCP retry requested');
    
    final hasIp = await ensureAdminIpKnown();
    
    if (!hasIp) {
      print('✗ Cannot retry - admin not discovered');
      print('  Nodes in network: ${_nodesNotifier.value.length}');
      print('  IP mappings: $_nodeIdToIpMap');
      print('╚═══════════════════════════════════════════════════════════════');
      _addSystemMessage('Cannot connect: Admin not discovered yet');
      return;
    }

    print('✓ Admin IP known: $_adminIp');
    _tcpConnectionAttempts = 0;
    await _connectToAdminTcp(_adminIp!);
  }

  /// Send UDP message
  Future<void> _sendUdpMessage(Map<String, dynamic> data) async {
    try {
      data['protocol'] = _protocolVersion;
      data['from'] = _currentNode?.macAddress;

      final jsonData = jsonEncode(data);
      await _udpService.sendBroadcast(jsonData);
    } catch (e) {
      print('ERROR sending UDP: $e');
    }
  }

  /// Handle incoming UDP messages
  void _handleUdpMessage(String rawData) {
    try {
      final data = jsonDecode(rawData) as Map<String, dynamic>;
      final type = data['type'] as String?;
      final fromNodeId = data['from'] as String?;

      if (fromNodeId == _currentNode?.macAddress) return;

      switch (type) {
        case 'presence':
          _handlePresenceMessage(data);
          break;
        case 'chat':
          _handleChatMessage(data, false);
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
      }
    } catch (e) {
      print('ERROR parsing UDP: $e');
    }
  }

  /// FIXED: Handle incoming TCP messages - IP extraction fixed
  void _handleTcpMessage(TcpMessage tcpMessage) {
    try {
      final data = tcpMessage.data;
      final type = data['type'] as String?;

      print('TCP Message received: $type from ${tcpMessage.senderId}');

      // FIX: Use senderId directly - it's already clean from TcpService
      final senderIp = tcpMessage.senderId;
      
      print('  Sender IP (clean): $senderIp');
      
      final nodeId = data['from'] as String?;
      if (nodeId != null && nodeId != _currentNode?.macAddress) {
        _nodeIdToIpMap[nodeId] = senderIp;
        print('✓ Stored IP mapping: $nodeId -> $senderIp');
      }

      switch (type) {
        case 'tcp_chat':
          _handleChatMessage(data, true);
          break;
        case 'tcp_direct':
          _handleDirectMessage(data);
          break;
        case 'tcp_direct_to_admin':
          _handleDirectToAdminMessage(data);
          break;
        case 'tcp_welcome':
          _handleTcpWelcome(data);
          break;
        case 'tcp_hello':
          _handleTcpHello(data, senderIp);
          break;
        case 'network_state':
          _handleNetworkState(data);
          break;
      }
    } catch (e) {
      print('ERROR handling TCP: $e');
    }
  }

  /// Handle presence announcements
  void _handlePresenceMessage(Map<String, dynamic> data) {
    try {
      final nodeId = data['nodeId'] as String;
      final displayName = data['displayName'] as String;
      final isAdmin = data['isAdmin'] as bool? ?? false;
      final timestamp = data['timestamp'] as int? ?? DateTime.now().millisecondsSinceEpoch;
      final ipAddress = data['ipAddress'] as String?;

      if (nodeId == _currentNode?.macAddress) return;

      print('╔═══════════════════════════════════════════════════════════════');
      print('Presence received:');
      print('  Node: $displayName ($nodeId)');
      print('  Admin: $isAdmin');
      print('  IP: $ipAddress');

      if (ipAddress != null && ipAddress.isNotEmpty) {
        _nodeIdToIpMap[nodeId] = ipAddress;
        print('✓ Stored IP mapping: $nodeId -> $ipAddress');
        
        if (_currentNode?.isAdmin == false && isAdmin) {
          _adminIp = ipAddress;
          print('✓ Stored admin IP: $_adminIp');
          
          if (!_tcpConnected) {
            print('► Scheduling TCP connection attempt...');
            Future.delayed(const Duration(milliseconds: 500), () {
              _connectToAdminTcp(ipAddress);
            });
          }
        }
      } else {
        print('⚠ WARNING: Presence without IP address!');
      }

      final existingIndex = _nodesNotifier.value.indexWhere((n) => n.macAddress == nodeId);
      final node = Node(
        macAddress: nodeId,
        displayName: displayName,
        isAdmin: isAdmin,
        isConnected: true,
        lastActive: DateTime.fromMillisecondsSinceEpoch(timestamp),
      );

      if (existingIndex >= 0) {
        final updated = List<Node>.from(_nodesNotifier.value);
        updated[existingIndex] = node;
        _nodesNotifier.value = updated;
      } else {
        _nodesNotifier.value = [..._nodesNotifier.value, node];
        _addSystemMessage('$displayName joined the network');
      }
      
      print('╚═══════════════════════════════════════════════════════════════');
    } catch (e) {
      print('ERROR handling presence: $e');
    }
  }

  /// FIXED: Handle TCP hello from client - IP extraction fixed
  void _handleTcpHello(Map<String, dynamic> data, String clientIp) {
    try {
      final nodeId = data['from'] as String?;
      final displayName = data['displayName'] as String?;
      
      // FIX: No need to split - clientIp from TcpService is already clean
      final cleanClientIp = clientIp;
      
      print('╔═══════════════════════════════════════════════════════════════');
      print('TCP Hello received');
      print('  From: $displayName');
      print('  Node ID: $nodeId');
      print('  Client IP (from TcpService): $clientIp');
      print('  Clean Client IP: $cleanClientIp');
      
      if (nodeId != null) {
        _nodeIdToIpMap[nodeId] = cleanClientIp;
        print('✓ Stored client IP mapping: $nodeId -> $cleanClientIp');
        print('  All mappings: $_nodeIdToIpMap');
        print('╚═══════════════════════════════════════════════════════════════');
        
        _tcpService.sendToClient(cleanClientIp, {
          'type': 'tcp_welcome',
          'message': 'Welcome to NodeLink 3 TCP',
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        });
        
        final networkState = {
          'type': 'network_state',
          'nodes': _nodesNotifier.value.map((n) => n.toJson()).toList(),
          'messages': _messagesNotifier.value.map((m) => _chatMessageToJson(m)).toList(),
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        };
        
        _tcpService.sendToClient(cleanClientIp, networkState);
      } else {
        print('✗ ERROR: No node ID in hello message');
        print('╚═══════════════════════════════════════════════════════════════');
      }
    } catch (e) {
      print('ERROR handling TCP hello: $e');
    }
  }

  /// Handle network state from admin
  void _handleNetworkState(Map<String, dynamic> data) {
    try {
      print('Received network state from admin');
      
      if (data['nodes'] != null) {
        final nodesList = data['nodes'] as List;
        final nodes = nodesList.map((n) => Node.fromJson(n as Map<String, dynamic>)).toList();
        
        for (final node in nodes) {
          if (node.macAddress != _currentNode?.macAddress) {
            final existingIndex = _nodesNotifier.value.indexWhere((n) => n.macAddress == node.macAddress);
            if (existingIndex < 0) {
              _nodesNotifier.value = [..._nodesNotifier.value, node];
            }
          }
        }
      }
    } catch (e) {
      print('ERROR handling network state: $e');
    }
  }

  /// Handle broadcast chat messages
  void _handleChatMessage(Map<String, dynamic> data, bool isTcp) {
    try {
      final content = data['content'] as String;
      final sender = data['sender'] as String;
      final isAdmin = data['isAdmin'] as bool? ?? false;
      final timestamp = data['timestamp'] as int? ?? DateTime.now().millisecondsSinceEpoch;
      final nodeId = data['nodeId'] as String?;

      if (nodeId == _currentNode?.macAddress) return;

      final message = ChatMessage(
        content: '${isTcp ? "[TCP] " : ""}$content',
        sender: isAdmin ? '[$sender]' : '< $sender',
        timestamp: DateTime.fromMillisecondsSinceEpoch(timestamp),
        isAdmin: isAdmin,
        isOwnMessage: false,
      );

      _addMessage(message);
    } catch (e) {
      print('ERROR handling chat: $e');
    }
  }

  /// FIXED: Handle direct TCP messages (client receiving from admin)
  void _handleDirectMessage(Map<String, dynamic> data) {
    try {
      final content = data['content'] as String?;
      final fromNodeId = data['from'] as String?;
      final toNodeId = data['to'] as String?;
      final senderName = data['senderName'] as String?;
      final isAdmin = data['isAdmin'] as bool? ?? false;
      final timestamp = data['timestamp'] as int? ?? DateTime.now().millisecondsSinceEpoch;
      
      print('╔═══════════════════════════════════════════════════════════════');
      print('Direct message received (client side)');
      print('  From: $senderName ($fromNodeId)');
      print('  To: $toNodeId');
      print('  Content: "$content"');
      print('  For me: ${toNodeId == _currentNode?.macAddress}');
      
      if (toNodeId != _currentNode?.macAddress) {
        print('✗ Message not for me, ignoring');
        print('╚═══════════════════════════════════════════════════════════════');
        return;
      }

      print('✓ Message is for me, processing...');
      
      if (content != null && senderName != null) {
        final displayMessage = DirectMessageDisplay(
          content: content,
          senderName: senderName,
          toNodeId: toNodeId!,
          fromNodeId: fromNodeId ?? 'UNKNOWN',
          timestamp: DateTime.fromMillisecondsSinceEpoch(timestamp),
          isOwn: false,
          isFromAdmin: isAdmin,
        );
        
        // Store in history
        _storeDirectMessage(displayMessage);
        
        // CRITICAL: Add to BOTH streams
        print('► Adding to raw stream...');
        if (!_directMessageController.isClosed) {
          _directMessageController.add(data);
          print('✓ Added to raw stream');
        }
        
        print('► Adding to display stream...');
        if (!_directMessageDisplayController.isClosed) {
          _directMessageDisplayController.add(displayMessage);
          print('✓ Added to display stream');
        }
        
        print('✓ Message added to streams and history');
      }
      print('╚═══════════════════════════════════════════════════════════════');
    } catch (e) {
      print('ERROR handling direct message: $e');
    }
  }

  /// FIXED: Handle direct messages to admin (admin receiving from client)
  void _handleDirectToAdminMessage(Map<String, dynamic> data) {
    try {
      final content = data['content'] as String?;
      final fromNodeId = data['from'] as String?;
      final senderName = data['senderName'] as String?;
      final timestamp = data['timestamp'] as int? ?? DateTime.now().millisecondsSinceEpoch;
      
      print('╔═══════════════════════════════════════════════════════════════');
      print('NodeManager: ADMIN RECEIVING direct message from CLIENT');
      print('  From: $senderName ($fromNodeId)');
      print('  Content: "$content"');
      print('  Current user: ${_currentNode?.displayName} (${_currentNode?.macAddress})');
      print('  Is admin: ${_currentNode?.isAdmin}');
      
      if (_currentNode?.isAdmin != true) {
        print('✗ ERROR: Not admin, rejecting message');
        print('╚═══════════════════════════════════════════════════════════════');
        return;
      }
      
      if (content == null || senderName == null || fromNodeId == null) {
        print('✗ ERROR: Missing required fields');
        print('  Content: $content, SenderName: $senderName, FromNodeId: $fromNodeId');
        print('╚═══════════════════════════════════════════════════════════════');
        return;
      }
      
      print('✓ Valid message, creating DirectMessageDisplay...');
      
      final displayMessage = DirectMessageDisplay(
        content: content,
        senderName: senderName,
        toNodeId: _currentNode!.macAddress,
        fromNodeId: fromNodeId,
        timestamp: DateTime.fromMillisecondsSinceEpoch(timestamp),
        isOwn: false,
        isFromAdmin: false,
      );
      
      print('  Message details:');
      print('    Content: ${displayMessage.content}');
      print('    Sender: ${displayMessage.senderName}');
      print('    From: ${displayMessage.fromNodeId}');
      print('    To: ${displayMessage.toNodeId}');
      
      // Store in message history
      _storeDirectMessage(displayMessage);
      print('✓ Stored in message history');
      
      // Update unread count for admin
      final key = fromNodeId;
      _unreadCounts[key] = (_unreadCounts[key] ?? 0) + 1;
      _unreadCountsController.add(Map.from(_unreadCounts));
      print('✓ Unread count updated: $key = ${_unreadCounts[key]}');
      
      // CRITICAL: Add to BOTH streams
      print('► Adding to raw message stream...');
      if (!_directMessageController.isClosed) {
        _directMessageController.add(data);
        print('✓ Added to raw stream');
      } else {
        print('✗ Raw stream is closed!');
      }
      
      print('► Adding to display stream...');
      if (!_directMessageDisplayController.isClosed) {
        _directMessageDisplayController.add(displayMessage);
        print('✓ Added to display stream');
      } else {
        print('✗ Display stream is closed!');
      }
      
      print('✓ Message fully processed and broadcasted to UI');
      print('╚═══════════════════════════════════════════════════════════════');
    } catch (e, stackTrace) {
      print('╔═══════════════════════════════════════════════════════════════');
      print('✗ EXCEPTION in _handleDirectToAdminMessage: $e');
      print('Stack trace:');
      print(stackTrace);
      print('╚═══════════════════════════════════════════════════════════════');
    }
  }

  /// Handle TCP welcome message
  void _handleTcpWelcome(Map<String, dynamic> data) {
    final message = data['message'] as String?;
    if (message != null) {
      _addSystemMessage(message);
      print('✓ Received TCP welcome from admin');
    }
  }

  /// Handle heartbeat messages
  void _handleHeartbeatMessage(Map<String, dynamic> data) {
    try {
      final nodeId = data['nodeId'] as String;
      final timestamp = data['timestamp'] as int? ?? DateTime.now().millisecondsSinceEpoch;

      if (nodeId == _currentNode?.macAddress) return;

      _updateNodeLastActive(nodeId, DateTime.fromMillisecondsSinceEpoch(timestamp));
    } catch (e) {
      print('ERROR handling heartbeat: $e');
    }
  }

  /// Handle admin remove commands
  void _handleAdminRemove(Map<String, dynamic> data) {
    try {
      final targetNode = data['targetNode'] as String;

      if (targetNode == _currentNode?.macAddress) {
        _addSystemMessage('You have been removed from the network by admin');
        disconnect();
        return;
      }

      _removeNode(targetNode);
    } catch (e) {
      print('ERROR handling admin remove: $e');
    }
  }

  /// Handle admin rename commands
  void _handleAdminRename(Map<String, dynamic> data) {
    try {
      final targetNode = data['targetNode'] as String;
      final newName = data['newName'] as String;

      if (targetNode == _currentNode?.macAddress) {
        _currentNode = _currentNode?.copyWith(displayName: newName);
        _addSystemMessage('Your display name was changed to "$newName" by admin');
      }

      _updateNodeDisplayName(targetNode, newName);
    } catch (e) {
      print('ERROR handling admin rename: $e');
    }
  }

  /// Handle disconnect messages
  void _handleDisconnectMessage(Map<String, dynamic> data) {
    try {
      final nodeId = data['nodeId'] as String;
      final displayName = data['displayName'] as String?;

      _removeNode(nodeId);
      if (displayName != null) {
        _addSystemMessage('$displayName left the network');
      }
    } catch (e) {
      print('ERROR handling disconnect: $e');
    }
  }

  /// Handle discover messages
  void _handleDiscoverMessage(Map<String, dynamic> data) {
    _announcePresence();
  }

  /// Send admin command to remove a node
  Future<void> removeNode(String macAddress) async {
    if (_currentNode?.isAdmin != true) {
      throw UnauthorizedException('Only admin can remove nodes');
    }

    final nodeToRemove = _nodesNotifier.value.firstWhere(
      (node) => node.macAddress == macAddress,
      orElse: () => throw NotFoundException('Node not found'),
    );

    await _sendUdpMessage({
      'type': 'admin_remove',
      'targetNode': macAddress,
      'adminId': _currentNode!.macAddress,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });

    _removeNode(macAddress);
    _addSystemMessage('${nodeToRemove.displayName} was removed from the network');
  }

  /// Send admin command to rename a node
  Future<void> renameNode(String macAddress, String newName) async {
    if (_currentNode?.isAdmin != true) {
      throw UnauthorizedException('Only admin can rename nodes');
    }

    await _sendUdpMessage({
      'type': 'admin_rename',
      'targetNode': macAddress,
      'newName': newName,
      'adminId': _currentNode!.macAddress,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });

    _updateNodeDisplayName(macAddress, newName);
    _addSystemMessage('Node renamed to $newName');
  }

  /// Announce presence to network
  Future<void> _announcePresence() async {
    if (_currentNode == null) return;

    String? ipAddress = _myLocalIp;
    
    if (ipAddress == null) {
      await _discoverAndStoreLocalIp();
      ipAddress = _myLocalIp;
    }
    
    if (_currentNode!.isAdmin && _adminIp != null) {
      ipAddress = _adminIp;
    }

    print('► Announcing presence');
    print('  Name: ${_currentNode!.displayName}');
    print('  MAC: ${_currentNode!.macAddress}');
    print('  IP: $ipAddress');
    print('  Admin: ${_currentNode!.isAdmin}');

    await _sendUdpMessage({
      'type': 'presence',
      'nodeId': _currentNode!.macAddress,
      'displayName': _currentNode!.displayName,
      'isAdmin': _currentNode!.isAdmin,
      'ipAddress': ipAddress,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
  }

  /// Start periodic heartbeat
  void _startHeartbeat() {
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (_) async {
      if (_currentNode != null && _isConnectedNotifier.value) {
        await _sendUdpMessage({
          'type': 'heartbeat',
          'nodeId': _currentNode!.macAddress,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        });
      }
    });
  }

  /// Start periodic node cleanup
  void _startNodeCleanup() {
    _nodeCleanupTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _cleanupStaleNodes();
    });
  }

  /// Remove stale nodes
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
          .where((node) => !staleNodes.contains(node))
          .toList();

      _nodesNotifier.value = updatedNodes;

      for (final node in staleNodes) {
        _addSystemMessage('${node.displayName} disconnected (timeout)');
        _nodeIdToIpMap.remove(node.macAddress);
      }
    }
  }

  /// Add message to chat
  void _addMessage(ChatMessage message) {
    _messagesNotifier.value = [..._messagesNotifier.value, message];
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
    }
  }

  /// Remove node from list
  void _removeNode(String macAddress) {
    _nodesNotifier.value = _nodesNotifier.value
        .where((node) => node.macAddress != macAddress)
        .toList();
    _nodeIdToIpMap.remove(macAddress);
  }

  /// Generate a unique MAC address for this device
  Future<String> _generateMacAddress() async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final random = timestamp % 10000;
    return 'NODE3-$timestamp-$random';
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

  /// Disconnect from network
  Future<void> disconnect() async {
    if (!_isInitialized) return;

    print('NodeManager: Disconnecting from network...');

    try {
      if (_currentNode != null) {
        await _sendUdpMessage({
          'type': 'disconnect',
          'nodeId': _currentNode!.macAddress,
          'displayName': _currentNode!.displayName,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        });
      }

      _heartbeatTimer?.cancel();
      _nodeCleanupTimer?.cancel();
      _tcpHealthCheckTimer?.cancel();
      _ipAnnounceTimer?.cancel();
      _udpSubscription?.cancel();
      _tcpSubscription?.cancel();

      _udpService.dispose();
      _tcpService.dispose();

      _isConnectedNotifier.value = false;
      _isInitialized = false;
      _currentNode = null;
      _adminIp = null;
      _myLocalIp = null;
      _tcpConnected = false;
      _tcpConnectionAttempts = 0;

      _nodesNotifier.value = [];
      _messagesNotifier.value = [];
      _nodeIdToIpMap.clear();
      _messageHistory.clear();
      _unreadCounts.clear();

      print('NodeManager: ✓ Disconnected successfully');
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
    _directMessageController.close();
    _directMessageDisplayController.close();
    _unreadCountsController.close();
    print('NodeManager: ✓ Service disposed');
  }
}

/// Display model for direct messages in UI
class DirectMessageDisplay {
  final String content;
  final String senderName;
  final String toNodeId;
  final String fromNodeId;
  final DateTime timestamp;
  final bool isOwn;
  final bool isFromAdmin;

  const DirectMessageDisplay({
    required this.content,
    required this.senderName,
    required this.toNodeId,
    required this.fromNodeId,
    required this.timestamp,
    required this.isOwn,
    required this.isFromAdmin,
  });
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
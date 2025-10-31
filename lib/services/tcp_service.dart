// services/tcp_service.dart (COMPLETE FIX - IP EXTRACTION)
import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// TCP Service for direct point-to-point communication
class TcpService {
  static const int _defaultTcpPort = 5002;
  
  ServerSocket? _serverSocket;
  Socket? _clientSocket;
  
  final Map<String, Socket> _connectedClients = {};
  final StreamController<TcpMessage> _messageController =
      StreamController<TcpMessage>.broadcast();
  
  bool _isInitialized = false;
  bool _isServer = false;
  bool _isDisposed = false;
  int _port;
  
  Stream<TcpMessage> get onMessage => _messageController.stream;
  bool get isInitialized => _isInitialized;
  bool get isServer => _isServer;
  int get connectedClientsCount => _connectedClients.length;
  
  TcpService({int port = _defaultTcpPort}) : _port = port;
  
  Future<void> initializeAsServer() async {
    if (_isDisposed) throw StateError('Service has been disposed');
    if (_isInitialized) {
      print('TCP: Already initialized as server');
      return;
    }
    
    try {
      print('TCP: Starting server on port $_port...');
      
      _serverSocket = await ServerSocket.bind(
        InternetAddress.anyIPv4,
        _port,
        shared: true,
      );
      
      _serverSocket!.listen(
        _handleNewConnection,
        onError: _handleServerError,
        onDone: () => print('TCP: Server closed'),
      );
      
      _isServer = true;
      _isInitialized = true;
      
      print('TCP: ✓ Server initialized on port $_port');
    } catch (e) {
      print('TCP ERROR: Failed to start server: $e');
      
      for (int altPort = _port + 1; altPort <= _port + 10; altPort++) {
        try {
          print('TCP: Trying alternative port $altPort...');
          
          _serverSocket = await ServerSocket.bind(
            InternetAddress.anyIPv4,
            altPort,
            shared: true,
          );
          
          _serverSocket!.listen(
            _handleNewConnection,
            onError: _handleServerError,
            onDone: () => print('TCP: Server closed'),
          );
          
          _port = altPort;
          _isServer = true;
          _isInitialized = true;
          
          print('TCP: ✓ Server initialized on alternative port $_port');
          return;
        } catch (altE) {
          print('TCP: Port $altPort failed: $altE');
          continue;
        }
      }
      
      throw Exception('Failed to bind to any available port: $e');
    }
  }
  
  Future<void> initializeAsClient(String adminIp) async {
    if (_isDisposed) throw StateError('Service has been disposed');
    if (_isInitialized && _clientSocket != null) {
      print('TCP: Already initialized as client');
      return;
    }
    
    try {
      print('TCP: Connecting to admin at $adminIp:$_port...');
      
      _clientSocket = await Socket.connect(
        adminIp,
        _port,
        timeout: const Duration(seconds: 10),
      );
      
      _clientSocket!.listen(
        _handleClientData,
        onError: (error) {
          print('TCP ERROR: Client error: $error');
          _handleClientError(error);
        },
        onDone: _handleClientDisconnected,
      );
      
      _isServer = false;
      _isInitialized = true;
      
      print('TCP: ✓ Client connected to admin');
    } catch (e) {
      print('TCP ERROR: Failed to connect: $e');
      rethrow;
    }
  }
  
  /// FIXED: Handle new client connection - extract ONLY IP address
  void _handleNewConnection(Socket socket) {
    // CRITICAL FIX: Use socket.remoteAddress.address to get clean IP
    // This returns just "192.168.1.100" instead of "192.168.1.100:12345"
    final clientIp = socket.remoteAddress.address;
    
    print('╔═══════════════════════════════════════════════════════════');
    print('TCP: NEW CLIENT CONNECTION');
    print('  Full Remote Address: ${socket.remoteAddress}');
    print('  Extracted Client IP: $clientIp');
    print('  Remote Port: ${socket.remotePort}');
    print('╚═══════════════════════════════════════════════════════════');
    
    _connectedClients[clientIp] = socket;
    print('TCP: ✓ Stored client: $clientIp');
    print('TCP: Connected clients: ${_connectedClients.keys.toList()}');
    
    socket.listen(
      (data) => _handleServerData(data, clientIp),
      onError: (error) {
        print('TCP ERROR: Client $clientIp error: $error');
        _removeClient(clientIp);
      },
      onDone: () {
        print('TCP: Client $clientIp disconnected');
        _removeClient(clientIp);
      },
    );
    
    // Send welcome
    _sendToClient(clientIp, {
      'type': 'tcp_welcome',
      'message': 'Connected to admin via TCP',
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
  }
  
  void _handleServerData(List<int> data, String clientIp) {
    try {
      final message = utf8.decode(data);
      final decoded = jsonDecode(message) as Map<String, dynamic>;
      
      print('TCP RECV (from $clientIp): ${decoded['type']}');
      
      // CRITICAL: Pass the clean clientIp as senderId
      _messageController.add(TcpMessage(
        data: decoded,
        senderId: clientIp, // This is already clean
        isFromAdmin: false,
      ));
    } catch (e) {
      print('TCP ERROR: Failed to parse server data: $e');
    }
  }
  
  void _handleClientData(List<int> data) {
    try {
      final message = utf8.decode(data);
      final decoded = jsonDecode(message) as Map<String, dynamic>;
      
      print('TCP RECV (from admin): ${decoded['type']}');
      
      _messageController.add(TcpMessage(
        data: decoded,
        senderId: 'admin',
        isFromAdmin: true,
      ));
    } catch (e) {
      print('TCP ERROR: Failed to parse client data: $e');
    }
  }
  
  Future<void> sendToClient(String clientIp, Map<String, dynamic> data) async {
    if (!_isServer) {
      throw StateError('Only admin can send to specific clients');
    }
    
    await _sendToClient(clientIp, data);
  }
  
  Future<void> _sendToClient(String clientIp, Map<String, dynamic> data) async {
    print('╔═══════════════════════════════════════════════════════════');
    print('TCP: SENDING TO CLIENT');
    print('  Target IP: $clientIp');
    print('  Message Type: ${data['type']}');
    print('  Available Clients: ${_connectedClients.keys.toList()}');
    
    final socket = _connectedClients[clientIp];
    if (socket == null) {
      print('✗ ERROR: Client $clientIp NOT FOUND');
      print('╚═══════════════════════════════════════════════════════════');
      throw Exception('Client $clientIp not found');
    }
    
    try {
      final message = jsonEncode(data);
      socket.add(utf8.encode(message));
      await socket.flush();
      
      print('✓ Message sent successfully');
      print('╚═══════════════════════════════════════════════════════════');
    } catch (e) {
      print('✗ ERROR: $e');
      print('╚═══════════════════════════════════════════════════════════');
      _removeClient(clientIp);
      rethrow;
    }
  }
  
  Future<void> sendToAdmin(Map<String, dynamic> data) async {
    if (_isServer) {
      throw StateError('Admin cannot send to admin');
    }
    
    if (_clientSocket == null) {
      throw StateError('Not connected to admin');
    }
    
    try {
      final message = jsonEncode(data);
      print('TCP SEND (to admin): ${data['type']}');
      
      _clientSocket!.add(utf8.encode(message));
      await _clientSocket!.flush();
    } catch (e) {
      print('TCP ERROR: Failed to send to admin: $e');
      rethrow;
    }
  }
  
  Future<void> broadcastToClients(Map<String, dynamic> data) async {
    if (!_isServer) {
      throw StateError('Only admin can broadcast');
    }
    
    print('TCP: Broadcasting to ${_connectedClients.length} clients');
    
    final message = jsonEncode(data);
    final deadClients = <String>[];
    
    for (final entry in _connectedClients.entries) {
      try {
        entry.value.add(utf8.encode(message));
        await entry.value.flush();
      } catch (e) {
        print('TCP ERROR: Failed to send to ${entry.key}: $e');
        deadClients.add(entry.key);
      }
    }
    
    for (final clientId in deadClients) {
      _removeClient(clientId);
    }
  }
  
  List<String> getConnectedClientIds() {
    if (!_isServer) return [];
    return _connectedClients.keys.toList();
  }
  
  bool isClientConnected(String clientIp) {
    return _connectedClients.containsKey(clientIp);
  }
  
  void _removeClient(String clientIp) {
    final socket = _connectedClients.remove(clientIp);
    socket?.close();
  }
  
  void _handleClientError(dynamic error) {
    print('TCP ERROR: Client error: $error');
    _messageController.addError(error);
  }
  
  void _handleServerError(dynamic error) {
    print('TCP ERROR: Server error: $error');
    _messageController.addError(error);
  }
  
  void _handleClientDisconnected() {
    print('TCP: Disconnected from admin');
    _clientSocket = null;
  }
  
  Future<void> disconnectClient(String clientIp) async {
    if (!_isServer) {
      throw StateError('Only admin can disconnect clients');
    }
    
    print('TCP: Disconnecting client $clientIp');
    _removeClient(clientIp);
  }
  
  int get port => _port;
  
  void _cleanup() {
    print('TCP: Cleaning up resources');
    
    for (final socket in _connectedClients.values) {
      socket.close();
    }
    _connectedClients.clear();
    
    _clientSocket?.close();
    _clientSocket = null;
    
    _serverSocket?.close();
    _serverSocket = null;
    
    _isInitialized = false;
    _isServer = false;
  }
  
  void dispose() {
    if (_isDisposed) return;
    
    print('TCP: Disposing service');
    _isDisposed = true;
    _cleanup();
    
    if (!_messageController.isClosed) {
      _messageController.close();
    }
    
    print('TCP: ✓ Service disposed');
  }
}

class TcpMessage {
  final Map<String, dynamic> data;
  final String senderId;
  final bool isFromAdmin;
  
  const TcpMessage({
    required this.data,
    required this.senderId,
    required this.isFromAdmin,
  });
  
  @override
  String toString() {
    return 'TcpMessage(senderId: $senderId, isFromAdmin: $isFromAdmin, type: ${data['type']})';
  }
}
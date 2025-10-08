// services/udp_service.dart
// ignore_for_file: unused_import, unused_element

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Low-level UDP service for broadcast communication
/// Handles socket management, broadcasting, and receiving messages
class UdpService {
  static const int _defaultPort = 5000;
  static const String _broadcastAddress = '255.255.255.255';

  RawDatagramSocket? _socket;
  StreamSubscription<RawSocketEvent>? _socketSubscription;
  final StreamController<String> _messageController =
      StreamController<String>.broadcast();

  bool _isInitialized = false;
  bool _isDisposed = false;
  int _port;

  /// Stream of incoming messages
  Stream<String> get onMessage => _messageController.stream;

  /// Whether the service is initialized and ready
  bool get isInitialized => _isInitialized;

  /// Current port being used
  int get port => _port;

  UdpService({int port = _defaultPort}) : _port = port;

  /// Initialize the UDP service
  /// Creates socket, binds to port, and starts listening
  Future<void> initialize() async {
    if (_isDisposed) {
      throw StateError('Service has been disposed');
    }

    if (_isInitialized) {
      print('UDP: Already initialized on port $_port');
      return;
    }

    try {
      print('UDP: Attempting to bind to port $_port...');

      // Create UDP socket with proper reuse options
      _socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        _port,
        reuseAddress: true,
        reusePort: true,
      );

      print('UDP: Successfully bound to port $_port');

      // Enable broadcast
      _socket!.broadcastEnabled = true;
      print('UDP: Broadcast enabled');

      // Set up socket event listener
      _socketSubscription = _socket!.listen(
        _handleSocketEvent,
        onError: _handleSocketError,
        onDone: _handleSocketDone,
      );

      _isInitialized = true;
      print('UDP Service initialized on port $_port');
    } catch (e) {
      print('UDP ERROR: Failed to initialize UDP service: $e');

      // If default port fails, try alternative ports
      if (_port == _defaultPort) {
        for (int altPort = _defaultPort + 1;
            altPort <= _defaultPort + 10;
            altPort++) {
          try {
            print('UDP: Trying alternative port $altPort...');
            _port = altPort;
            _socket = await RawDatagramSocket.bind(
              InternetAddress.anyIPv4,
              _port,
              reuseAddress: true,
              reusePort: true,
            );
            _socket!.broadcastEnabled = true;

            _socketSubscription = _socket!.listen(
              _handleSocketEvent,
              onError: _handleSocketError,
              onDone: _handleSocketDone,
            );

            _isInitialized = true;
            print('UDP Service initialized on alternative port $_port');
            return;
          } catch (altE) {
            print('UDP: Port $altPort failed: $altE');
            continue;
          }
        }
      }

      throw Exception('Failed to bind to any available port: $e');
    }
  }

  /// Send broadcast message to all devices on the network
  Future<void> sendBroadcast(String data) async {
    if (!_isInitialized || _socket == null) {
      print('UDP ERROR: Service not initialized, cannot send broadcast');
      throw StateError('Service not initialized');
    }

    if (_isDisposed) {
      throw StateError('Service has been disposed');
    }

    try {
      final bytes = utf8.encode(data);
      final address = InternetAddress(_broadcastAddress);

      print('UDP SEND: $data');

      final bytesSent = _socket!.send(bytes, address, _port);

      if (bytesSent == 0) {
        print('UDP WARNING: No bytes sent for broadcast message');
      } else {
        print('UDP: Successfully sent $bytesSent bytes to broadcast');
      }
    } catch (e) {
      print('UDP ERROR: Failed to send broadcast: $e');
      rethrow;
    }
  }

  /// Send message using simple interface (for backward compatibility)
  Future<void> send(String data) async {
    await sendBroadcast(data);
  }

  /// Send message to specific IP address
  Future<void> sendToAddress(String data, String ipAddress,
      {int? targetPort}) async {
    if (!_isInitialized || _socket == null) {
      throw StateError('Service not initialized');
    }

    if (_isDisposed) {
      throw StateError('Service has been disposed');
    }

    try {
      final bytes = utf8.encode(data);
      final address = InternetAddress(ipAddress);
      final port = targetPort ?? _port;

      print('UDP SEND (to $ipAddress:$port): $data');

      final bytesSent = _socket!.send(bytes, address, port);

      if (bytesSent == 0) {
        print('UDP WARNING: No bytes sent to $ipAddress:$port');
      } else {
        print('UDP: Successfully sent $bytesSent bytes to $ipAddress:$port');
      }
    } catch (e) {
      print('UDP ERROR: Failed to send message to $ipAddress: $e');
      rethrow;
    }
  }

  /// Handle incoming socket events
  void _handleSocketEvent(RawSocketEvent event) {
    if (_socket == null || _isDisposed) return;

    try {
      switch (event) {
        case RawSocketEvent.read:
          _handleIncomingData();
          break;
        case RawSocketEvent.write:
          // Socket is ready for writing - no action needed
          break;
        case RawSocketEvent.readClosed:
          print('UDP: Socket read closed');
          break;
        case RawSocketEvent.closed:
          print('UDP: Socket closed');
          break;
      }
    } catch (e) {
      print('UDP ERROR: Handling socket event: $e');
    }
  }

  /// Process incoming UDP data
  void _handleIncomingData() {
    if (_socket == null) return;

    try {
      Datagram? datagram = _socket!.receive();

      while (datagram != null) {
        final data = utf8.decode(datagram.data);
        final address = datagram.address.address;
        final port = datagram.port;

        print('UDP RECV: $data (from $address:$port)');

        // Always forward messages to NodeManager for proper filtering
        // NodeManager will handle duplicate filtering by node ID
        _messageController.add(data);
        print('UDP: Added message to stream controller');

        // Check for more datagrams
        datagram = _socket!.receive();
      }
    } catch (e) {
      print('UDP ERROR: Reading incoming data: $e');
    }
  }

  /// Check if message is from localhost to prevent self-receiving
  bool _isFromLocalhost(String address) {
    // Only block true localhost addresses, not LAN addresses
    // This allows testing multiple instances on the same machine via LAN IP
    return address == '127.0.0.1' ||
        address == '::1' ||
        address.startsWith('127.');
  }

  /// Basic check for local network addresses
  bool _isLocalNetworkAddress(String address) {
    // This is a simplified check - in production you'd want more robust detection
    try {
      final parts = address.split('.');
      if (parts.length != 4) return false;

      final first = int.parse(parts[0]);
      final second = int.parse(parts[1]);

      // Check common private IP ranges
      return (first == 10) ||
          (first == 172 && second >= 16 && second <= 31) ||
          (first == 192 && second == 168);
    } catch (e) {
      return false;
    }
  }

  /// Handle socket errors
  void _handleSocketError(dynamic error) {
    print('UDP ERROR: Socket error: $error');
    _messageController.addError(error);
  }

  /// Handle socket done event
  void _handleSocketDone() {
    print('UDP: Socket done event');
    _cleanup();
  }

  /// Get local IP addresses
  Future<List<String>> getLocalIpAddresses() async {
    try {
      final interfaces = await NetworkInterface.list();
      final addresses = <String>[];

      for (final interface in interfaces) {
        for (final addr in interface.addresses) {
          if (addr.type == InternetAddressType.IPv4 && !addr.isLoopback) {
            addresses.add(addr.address);
          }
        }
      }

      print('UDP: Found local IP addresses: $addresses');
      return addresses;
    } catch (e) {
      print('UDP ERROR: Failed to get local IP addresses: $e');
      return [];
    }
  }

  /// Get network broadcast address for the current network
  Future<String?> getBroadcastAddress() async {
    try {
      final localIps = await getLocalIpAddresses();
      if (localIps.isEmpty) return null;

      // Use the first local IP to determine broadcast address
      final ip = localIps.first;
      final parts = ip.split('.');

      if (parts.length == 4) {
        // Assume /24 subnet (255.255.255.0)
        final broadcastAddr = '${parts[0]}.${parts[1]}.${parts[2]}.255';
        print('UDP: Calculated broadcast address: $broadcastAddr');
        return broadcastAddr;
      }

      return _broadcastAddress; // Fallback to global broadcast
    } catch (e) {
      print('UDP ERROR: Failed to get broadcast address: $e');
      return _broadcastAddress;
    }
  }

  /// Test network connectivity
  Future<bool> testConnectivity() async {
    if (!_isInitialized) {
      print('UDP: Cannot test connectivity - service not initialized');
      return false;
    }

    try {
      // Send a test ping message
      final pingMessage = jsonEncode({
        'type': 'ping',
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });

      await sendBroadcast(pingMessage);
      print('UDP: Connectivity test message sent');

      return true;
    } catch (e) {
      print('UDP ERROR: Connectivity test failed: $e');
      return false;
    }
  }

  /// Cleanup resources
  void _cleanup() {
    print('UDP: Cleaning up resources');

    _socketSubscription?.cancel();
    _socketSubscription = null;

    _socket?.close();
    _socket = null;

    _isInitialized = false;
  }

  /// Dispose of the service and cleanup resources
  void dispose() {
    if (_isDisposed) return;

    print('UDP: Disposing service');
    _isDisposed = true;
    _cleanup();

    if (!_messageController.isClosed) {
      _messageController.close();
    }

    print('UDP Service disposed');
  }
}

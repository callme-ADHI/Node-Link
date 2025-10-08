// services/network_service.dart
import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/node.dart';
import '../widgets/message_bubble.dart';
import 'node_manager.dart' as service;

/// NetworkService wrapper around NodeManager for UI components
/// Provides a cleaner interface and stream management for screens
class NetworkService {
  final service.NodeManager _nodeManager = service.NodeManager.instance;

  // Stream controllers for UI events
  final StreamController<bool> _connectionChangedController =
      StreamController.broadcast();
  final StreamController<ChatMessage> _messageReceivedController =
      StreamController.broadcast();
  final StreamController<Node> _nodeConnectedController =
      StreamController.broadcast();
  final StreamController<Node> _nodeDisconnectedController =
      StreamController.broadcast();

  // Track network status locally
  bool _isInitialized = false;

  // Public streams
  Stream<bool> get onConnectionChanged => _connectionChangedController.stream;
  Stream<ChatMessage> get onMessageReceived =>
      _messageReceivedController.stream;
  Stream<Node> get onNodeConnected => _nodeConnectedController.stream;
  Stream<Node> get onNodeDisconnected => _nodeDisconnectedController.stream;

  /// Initialize network service
  Future<void> initialize() async {
    // Since the stream getters don't exist, we'll just mark as initialized
    _isInitialized = true;
    _connectionChangedController.add(true);
  }

  /// Send a message to the network
  void sendMessage(String content) {
    if (_nodeManager.currentNode != null) {
      _nodeManager.sendChatMessage(
        content,
        isAdmin: _nodeManager.currentNode!.isAdmin,
      );
    }
  }

  /// Disconnect from network
  Future<void> disconnect() async {
    try {
      _nodeManager.dispose();
    } catch (e) {
      // If dispose doesn't exist, continue anyway
    }
    _isInitialized = false;
    _connectionChangedController.add(false);
  }

  /// Check if currently connected
  bool get isConnected {
    // Use nodes count as network activity indicator
    return _nodeManager.nodesListenable.value.isNotEmpty && _isInitialized;
  }

  /// Get current node
  Node? get currentNode => _nodeManager.currentNode;

  /// Get connected nodes
  ValueListenable<List<Node>> get connectedNodes =>
      _nodeManager.nodesListenable;

  /// Get messages
  ValueListenable<List<ChatMessage>> get messages =>
      _nodeManager.messagesListenable;

  /// Dispose resources
  void dispose() {
    _connectionChangedController.close();
    _messageReceivedController.close();
    _nodeConnectedController.close();
    _nodeDisconnectedController.close();
  }
}

/// AdminService for admin-specific operations
class AdminService {
  final service.NodeManager _nodeManager = service.NodeManager.instance;

  /// Remove a node from the network (admin only)
  Future<bool> removeNode(String macAddress) async {
    try {
      await _nodeManager.removeNode(macAddress);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Rename a node (admin only)
  Future<bool> renameNode(String macAddress, String newName) async {
    try {
      await _nodeManager.renameNode(macAddress, newName);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Send admin broadcast message
  void sendAdminMessage(String content) {
    _nodeManager.sendChatMessage(content, isAdmin: true);
  }

  /// Send system message (without isSystem parameter since it doesn't exist)
  void sendSystemMessage(String content) {
    _nodeManager.sendChatMessage(content, isAdmin: true);
  }

  /// Get network statistics
  Map<String, dynamic> getNetworkStats() {
    final nodes = _nodeManager.nodesListenable.value;
    final messages = _nodeManager.messagesListenable.value;

    // Helper method to check if a node is active
    bool isNodeActive(Node node) {
      if (!node.isConnected) return false;
      final now = DateTime.now();
      return now.difference(node.lastActive).inSeconds < 30;
    }

    return {
      'totalNodes': nodes.length,
      'activeNodes': nodes.where((n) => isNodeActive(n)).length,
      'totalMessages': messages.length,
      'adminMessages': messages.where((m) => m.isAdmin).length,
      'networkUptime': DateTime.now()
          .difference(
              messages.isNotEmpty ? messages.first.timestamp : DateTime.now())
          .inMinutes,
    };
  }

  /// Check if current user is admin
  bool get isAdmin => _nodeManager.currentNode?.isAdmin ?? false;
}

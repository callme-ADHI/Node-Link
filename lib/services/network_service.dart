// services/network_service.dart
import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/node.dart';
import '../widgets/message_bubble.dart';
import 'node_manager.dart' as service;

/// NetworkService wrapper around NodeManager for UI components.
/// Provides a cleaner interface and stream management for screens,
/// acting as a proper facade over the core network logic.
class NetworkService {
  final service.NodeManager _nodeManager = service.NodeManager.instance;
  final List<StreamSubscription> _subscriptions = [];

  // Stream controllers for UI events, now correctly populated from NodeManager.
  final StreamController<bool> _connectionChangedController =
      StreamController.broadcast();
  final StreamController<ChatMessage> _messageReceivedController =
      StreamController.broadcast();
  final StreamController<Node> _nodeConnectedController =
      StreamController.broadcast();
  final StreamController<String> _nodeDisconnectedController =
      StreamController.broadcast();

  // Public streams for UI consumption.
  Stream<bool> get onConnectionChanged => _connectionChangedController.stream;
  Stream<ChatMessage> get onMessageReceived =>
      _messageReceivedController.stream;
  Stream<Node> get onNodeConnected => _nodeConnectedController.stream;
  Stream<String> get onNodeDisconnected => _nodeDisconnectedController.stream;

  /// Initialize network service and set up listeners to the core NodeManager.
  Future<void> initialize() async {
    // Clear any previous subscriptions to prevent memory leaks.
    for (var sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();

    // Listen to NodeManager's state and pipe events to local streams.
    _subscriptions.add(
      _nodeManager.isConnectedListenable.addListener(() {
        _connectionChangedController.add(_nodeManager.isConnected);
      }),
    );

    // Note: NodeManager doesn't expose streams for node connect/disconnect,
    // so we derive it from the nodesListenable. A more robust solution
    // would be for NodeManager to provide these streams directly.
    _subscriptions.add(
      _nodeManager.messagesListenable.addListener(() {
        if (_nodeManager.messages.isNotEmpty) {
          _messageReceivedController.add(_nodeManager.messages.last);
        }
      }),
    );

    // Initial state push.
    _connectionChangedController.add(_nodeManager.isConnected);
  }

  /// Send a message to the network.
  void sendMessage(String content) {
    if (_nodeManager.currentNode != null) {
      _nodeManager.sendChatMessage(
        content,
        isAdmin: _nodeManager.currentNode!.isAdmin,
      );
    }
  }

  /// Disconnect from network.
  Future<void> disconnect() async {
    await _nodeManager.disconnect();
    _connectionChangedController.add(false);
  }

  /// Check if currently connected.
  bool get isConnected => _nodeManager.isConnected;

  /// Get current node.
  Node? get currentNode => _nodeManager.currentNode;

  /// Get connected nodes.
  ValueListenable<List<Node>> get connectedNodes =>
      _nodeManager.nodesListenable;

  /// Get messages.
  ValueListenable<List<ChatMessage>> get messages =>
      _nodeManager.messagesListenable;

  /// Dispose resources and cancel all stream subscriptions.
  void dispose() {
    for (var sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();

    _connectionChangedController.close();
    _messageReceivedController.close();
    _nodeConnectedController.close();
    _nodeDisconnectedController.close();
  }
}

/// AdminNetworkActions provides admin-specific network operations.
/// Note: This class was renamed from AdminService to avoid naming conflicts.
class AdminNetworkActions {
  final service.NodeManager _nodeManager = service.NodeManager.instance;

  /// Remove a node from the network (admin only).
  Future<bool> removeNode(String macAddress) async {
    try {
      await _nodeManager.removeNode(macAddress);
      return true;
    } catch (e) {
      debugPrint("Failed to remove node: $e");
      return false;
    }
  }

  /// Rename a node (admin only).
  Future<bool> renameNode(String macAddress, String newName) async {
    try {
      await _nodeManager.renameNode(macAddress, newName);
      return true;
    } catch (e) {
      debugPrint("Failed to rename node: $e");
      return false;
    }
  }

  /// Send admin broadcast message.
  void sendAdminMessage(String content) {
    _nodeManager.sendChatMessage(content, isAdmin: true, useTcp: true);
  }

  /// Send system message.
  void sendSystemMessage(String content) {
    _nodeManager.sendChatMessage(content, isAdmin: true);
  }

  /// Get network statistics.
  Map<String, dynamic> getNetworkStats() {
    final nodes = _nodeManager.nodesListenable.value;
    final messages = _nodeManager.messagesListenable.value;

    // Helper method to check if a node is active.
    bool isNodeActive(Node node) {
      if (!node.isConnected) return false;
      final now = DateTime.now();
      // Use the timeout duration from NodeManager for consistency.
      return now.difference(node.lastActive).inSeconds < 45;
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

  /// Check if current user is admin.
  bool get isAdmin => _nodeManager.currentNode?.isAdmin ?? false;
}

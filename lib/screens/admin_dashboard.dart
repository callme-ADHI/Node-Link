// screens/admin_dashboard.dart (FIXED - With Real-time Notifications & UI Glitch)
import 'dart:async';
import 'package:flutter/material.dart';
import '../models/node.dart';
import '../widgets/message_bubble.dart';
import '../services/node_manager.dart' as service;
import 'admin_direct_chat.dart';

/// Admin dashboard with real-time direct message notifications
class AdminDashboard extends StatefulWidget {
  final Node currentNode;

  const AdminDashboard({super.key, required this.currentNode});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard>
    with TickerProviderStateMixin {
  final service.NodeManager _nodeManager = service.NodeManager.instance;
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _messagesScrollController = ScrollController();

  late TabController _tabController;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  bool _isNetworkActive = true;
  
  // NEW: Unread message tracking
  Map<String, int> _unreadCounts = {};
  StreamSubscription<Map<String, int>>? _unreadSubscription;
  StreamSubscription<service.DirectMessageDisplay>? _directMessageSubscription;

  @override
  void initState() {
    super.initState();

    _tabController = TabController(length: 3, vsync: this);

    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.7, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _nodeManager.messagesListenable.addListener(_scrollToBottom);
    _nodeManager.nodesListenable.addListener(_updateNetworkStatus);
    
    // NEW: Subscribe to unread counts
    _unreadSubscription = _nodeManager.onUnreadCountsChanged.listen((counts) {
      if (mounted) {
        setState(() {
          _unreadCounts = counts;
        });
      }
    });
    
    // NEW: Subscribe to direct messages for notifications
    _directMessageSubscription = _nodeManager.onDirectMessageDisplay.listen((message) {
      if (mounted && !message.isOwn) {
        _showNewMessageNotification(message);
      }
    });
    
    // Load initial unread counts
    _unreadCounts = _nodeManager.unreadCounts;
  }

  @override
  void dispose() {
    _tabController.dispose();
    _pulseController.dispose();
    _messageController.dispose();
    _messagesScrollController.dispose();
    _nodeManager.messagesListenable.removeListener(_scrollToBottom);
    _nodeManager.nodesListenable.removeListener(_updateNetworkStatus);
    _unreadSubscription?.cancel();
    _directMessageSubscription?.cancel();
    super.dispose();
  }

  void _updateNetworkStatus() {
    final hasNodes = _nodeManager.nodesListenable.value.isNotEmpty;
    if (hasNodes != _isNetworkActive) {
      setState(() {
        _isNetworkActive = hasNodes;
      });
    }
  }

  // NEW: Show notification when new message arrives
  void _showNewMessageNotification(service.DirectMessageDisplay message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.message, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'New message from ${message.senderName}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    message.content.length > 50 
                        ? '${message.content.substring(0, 50)}...' 
                        : message.content,
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'View',
          textColor: Colors.white,
          onPressed: () {
            // Find the client node
            final clientNode = _nodeManager.nodesListenable.value.firstWhere(
              (n) => n.macAddress == message.fromNodeId,
              orElse: () => Node(
                macAddress: message.fromNodeId,
                displayName: message.senderName,
                isAdmin: false,
                isConnected: true,
                lastActive: DateTime.now(),
              ),
            );
            _openDirectChat(clientNode);
          },
        ),
      ),
    );
  }

  // NEW: Get total unread count
  int get _totalUnreadCount {
    return _unreadCounts.values.fold(0, (sum, count) => sum + count);
  }

  // NEW: Get unread count for specific client
  int _getUnreadCount(String nodeId) {
    return _unreadCounts[nodeId] ?? 0;
  }

  void _sendBroadcastMessage() {
    final content = _messageController.text.trim();
    if (content.isEmpty) return;

    _messageController.clear();
    _nodeManager.sendChatMessage(content, isAdmin: true);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_messagesScrollController.hasClients) {
        _messagesScrollController.animateTo(
          _messagesScrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _openDirectChat(Node client) {
    // Clear unread count when opening chat
    _nodeManager.clearUnreadCount(client.macAddress);
    
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AdminDirectChat(
          adminNode: widget.currentNode,
          clientNode: client,
        ),
      ),
    );
  }

  void _renameNode(Node node) async {
    final newName = await _showRenameDialog(node.displayName);
    if (newName != null && newName.isNotEmpty) {
      try {
        await _nodeManager.renameNode(node.macAddress, newName);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to rename node')),
          );
        }
      }
    }
  }

  void _removeNode(Node node) async {
    final confirmed = await _showConfirmationDialog(
      'Remove ${node.displayName}',
      'Are you sure you want to remove this device from the network?',
    );

    if (confirmed) {
      try {
        await _nodeManager.removeNode(node.macAddress);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to remove node')),
          );
        }
      }
    }
  }

  bool _isNodeActive(Node node) {
    if (!node.isConnected) return false;
    final now = DateTime.now();
    return now.difference(node.lastActive).inSeconds < 30;
  }

  String _getNodeStatusText(Node node) {
    if (!node.isConnected) return 'Disconnected';
    if (_isNodeActive(node)) return 'Online';

    final timeDiff = DateTime.now().difference(node.lastActive);
    if (timeDiff.inMinutes < 1) return 'Recently active';
    if (timeDiff.inHours < 1) return '${timeDiff.inMinutes}m ago';
    if (timeDiff.inDays < 1) return '${timeDiff.inHours}h ago';
    return '${timeDiff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: _buildAppBar(theme),
      body: Column(
        children: [
          _buildStatusBar(theme),
          _buildTabBar(theme),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildBroadcastTab(theme),
                _buildDirectMessagesTab(theme),
                _buildDevicesTab(theme),
              ],
            ),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(ThemeData theme) {
    return AppBar(
      title: Row(
        children: [
          AnimatedBuilder(
            animation: _pulseAnimation,
            builder: (context, child) {
              return Transform.scale(
                scale: _isNetworkActive ? _pulseAnimation.value : 1.0,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: _isNetworkActive ? Colors.green : Colors.red,
                    shape: BoxShape.circle,
                    boxShadow: _isNetworkActive
                        ? [
                            BoxShadow(
                              color: Colors.green.withOpacity(0.5),
                              blurRadius: 8,
                            ),
                          ]
                        : null,
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 12),
          const Text('Admin Control Center'),
        ],
      ),
      actions: [
        // NEW: Notification badge for unread messages
        if (_totalUnreadCount > 0)
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.message),
                onPressed: () {
                  _tabController.animateTo(1); // Switch to Direct Messages tab
                },
              ),
              Positioned(
                right: 8,
                top: 8,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 18,
                    minHeight: 18,
                  ),
                  child: Text(
                    _totalUnreadCount > 99 ? '99+' : '$_totalUnreadCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        IconButton(
          icon: const Icon(Icons.settings),
          onPressed: _showSettingsDialog,
        ),
        IconButton(
          icon: const Icon(Icons.logout),
          onPressed: _showLogoutConfirmation,
        ),
      ],
    );
  }

  Widget _buildStatusBar(ThemeData theme) {
    return ValueListenableBuilder<List<Node>>(
      valueListenable: _nodeManager.nodesListenable,
      builder: (context, nodes, child) {
        final clientCount = nodes.where((n) => !n.isAdmin).length;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(
              bottom: BorderSide(
                color: theme.colorScheme.primary.withOpacity(0.2),
              ),
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.hub, color: theme.colorScheme.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'Network: ${_isNetworkActive ? 'Active' : 'Inactive'}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$clientCount Clients',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              // NEW: Show unread message count
              if (_totalUnreadCount > 0) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.message, color: Colors.red, size: 14),
                      const SizedBox(width: 4),
                      Text(
                        '$_totalUnreadCount',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildTabBar(ThemeData theme) {
    return TabBar(
      controller: _tabController,
      tabs: [
        const Tab(text: 'Broadcast', icon: Icon(Icons.broadcast_on_home)),
        // NEW: Badge on Direct Messages tab
        Tab(
          child: Stack(
            clipBehavior: Clip.none, // Allow badge to overflow slightly if needed
            children: [
              const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.message),
                  SizedBox(height: 2),
                  Text('Direct'),
                ],
              ),
              if (_totalUnreadCount > 0)
                Positioned(
                  // FIX: Adjust position to prevent layout errors
                  right: -4,
                  top: -2,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                      border: Border.all(color: theme.scaffoldBackgroundColor, width: 1.5),
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 18,
                      minHeight: 18,
                    ),
                    child: Text(
                      _totalUnreadCount > 9 ? '9+' : '$_totalUnreadCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const Tab(text: 'Devices', icon: Icon(Icons.devices)),
      ],
      indicatorColor: theme.colorScheme.primary,
      labelColor: theme.colorScheme.primary,
      unselectedLabelColor: theme.textTheme.bodyMedium?.color,
    );
  }

  Widget _buildBroadcastTab(ThemeData theme) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withOpacity(0.1),
            border: Border(
              bottom: BorderSide(
                color: theme.colorScheme.primary.withOpacity(0.2),
              ),
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.info_outline, 
                color: theme.colorScheme.primary, 
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Broadcast messages are sent to all connected clients via UDP',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ValueListenableBuilder<List<ChatMessage>>(
            valueListenable: _nodeManager.messagesListenable,
            builder: (context, messages, child) {
              if (messages.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.chat_bubble_outline,
                        size: 64,
                        color: theme.colorScheme.primary.withOpacity(0.5),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No broadcast messages yet',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: theme.textTheme.bodyMedium?.color
                              ?.withOpacity(0.7),
                        ),
                      ),
                    ],
                  ),
                );
              }

              return ListView.builder(
                controller: _messagesScrollController,
                padding: const EdgeInsets.all(16),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final message = messages[index];
                  final adminMessage = message.copyWith(
                    isOwnMessage: message.sender.contains(widget.currentNode.displayName),
                  );
                  return MessageBubble(message: adminMessage);
                },
              );
            },
          ),
        ),
        _buildBroadcastInput(theme),
      ],
    );
  }

  Widget _buildDirectMessagesTab(ThemeData theme) {
    return ValueListenableBuilder<List<Node>>(
      valueListenable: _nodeManager.nodesListenable,
      builder: (context, nodes, child) {
        final clientNodes = nodes.where((n) => !n.isAdmin).toList();

        if (clientNodes.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.message_outlined,
                  size: 64,
                  color: theme.colorScheme.primary.withOpacity(0.5),
                ),
                const SizedBox(height: 16),
                Text(
                  'No clients connected',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Direct messages will appear when clients connect',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.textTheme.bodyMedium?.color?.withOpacity(0.5),
                  ),
                ),
              ],
            ),
          );
        }

        return Column(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                border: Border(
                  bottom: BorderSide(
                    color: Colors.green.withOpacity(0.2),
                  ),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.lock, color: Colors.green, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Select a client to start a private TCP conversation',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: clientNodes.length,
                itemBuilder: (context, index) {
                  return _buildClientCard(clientNodes[index], theme);
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDevicesTab(ThemeData theme) {
    return ValueListenableBuilder<List<Node>>(
      valueListenable: _nodeManager.nodesListenable,
      builder: (context, nodes, child) {
        final clientNodes = nodes.where((n) => !n.isAdmin).toList();

        if (clientNodes.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.devices_other,
                  size: 64,
                  color: theme.colorScheme.primary.withOpacity(0.5),
                ),
                const SizedBox(height: 16),
                Text(
                  'No clients connected',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: clientNodes.length,
          itemBuilder: (context, index) {
            return _buildDeviceCard(clientNodes[index], theme);
          },
        );
      },
    );
  }

  Widget _buildClientCard(Node node, ThemeData theme) {
    final isActive = _isNodeActive(node);
    final statusText = _getNodeStatusText(node);
    final unreadCount = _getUnreadCount(node.macAddress);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => _openDirectChat(node),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: theme.colorScheme.primary,
                    child: Icon(
                      Icons.person,
                      color: theme.colorScheme.onPrimary,
                      size: 28,
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: isActive ? Colors.green : Colors.orange,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: theme.colorScheme.surface,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                  // NEW: Unread badge on avatar
                  if (unreadCount > 0)
                    Positioned(
                      left: -4,
                      top: -4,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: theme.colorScheme.surface,
                            width: 2,
                          ),
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 22,
                          minHeight: 22,
                        ),
                        child: Text(
                          unreadCount > 9 ? '9+' : '$unreadCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            node.displayName,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        // NEW: Unread badge
                        if (unreadCount > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.red,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$unreadCount new',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      statusText,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: isActive ? Colors.green : Colors.orange,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                size: 16,
                color: theme.colorScheme.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDeviceCard(Node node, ThemeData theme) {
    final isActive = _isNodeActive(node);
    final statusText = _getNodeStatusText(node);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.primary,
          child: Icon(Icons.person, color: theme.colorScheme.onPrimary),
        ),
        title: Text(
          node.displayName,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('MAC: ${node.macAddress}'),
            const SizedBox(height: 4),
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: isActive ? Colors.green : Colors.orange,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  statusText,
                  style: TextStyle(
                    color: isActive ? Colors.green : Colors.orange,
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (action) {
            switch (action) {
              case 'message':
                _openDirectChat(node);
                break;
              case 'rename':
                _renameNode(node);
                break;
              case 'remove':
                _removeNode(node);
                break;
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'message',
              child: ListTile(
                leading: Icon(Icons.message, color: Colors.green),
                title: Text('Direct Message'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const PopupMenuItem(
              value: 'rename',
              child: ListTile(
                leading: Icon(Icons.edit),
                title: Text('Rename'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const PopupMenuItem(
              value: 'remove',
              child: ListTile(
                leading: Icon(Icons.remove_circle, color: Colors.red),
                title: Text('Remove', style: TextStyle(color: Colors.red)),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBroadcastInput(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.primary.withOpacity(0.2),
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: theme.colorScheme.primary.withOpacity(0.2),
                ),
              ),
              child: TextField(
                controller: _messageController,
                decoration: const InputDecoration(
                  hintText: 'Broadcast message to all...',
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  prefixIcon: Icon(Icons.broadcast_on_home),
                ),
                onSubmitted: (_) => _sendBroadcastMessage(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  theme.colorScheme.primary,
                  theme.colorScheme.primary.withOpacity(0.8),
                ],
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: theme.colorScheme.primary.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: IconButton(
              onPressed: _sendBroadcastMessage,
              icon: Icon(Icons.send, color: theme.colorScheme.onPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Future<String?> _showRenameDialog(String currentName) async {
    final controller = TextEditingController(text: currentName);

    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename Device'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'New Name',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Rename'),
          ),
        ],
      ),
    );
  }

  Future<bool> _showConfirmationDialog(String title, String message) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    return result ?? false;
  }

  void _showSettingsDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Network Settings'),
        content: ValueListenableBuilder<List<Node>>(
          valueListenable: _nodeManager.nodesListenable,
          builder: (context, nodes, child) {
            final clientCount = nodes.where((n) => !n.isAdmin).length;
            final activeCount = nodes.where((n) => _isNodeActive(n) && !n.isAdmin).length;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  leading: const Icon(Icons.hub),
                  title: const Text('Network Status'),
                  subtitle: Text(_isNetworkActive ? 'Active (TCP + UDP)' : 'Inactive'),
                  contentPadding: EdgeInsets.zero,
                ),
                ListTile(
                  leading: const Icon(Icons.devices),
                  title: const Text('Connected Clients'),
                  subtitle: Text('$activeCount active, $clientCount total'),
                  contentPadding: EdgeInsets.zero,
                ),
                ListTile(
                  leading: const Icon(Icons.admin_panel_settings),
                  title: const Text('Admin Node'),
                  subtitle: Text(widget.currentNode.displayName),
                  contentPadding: EdgeInsets.zero,
                ),
                if (_totalUnreadCount > 0)
                  ListTile(
                    leading: const Icon(Icons.message, color: Colors.red),
                    title: const Text('Unread Messages'),
                    subtitle: Text('$_totalUnreadCount unread'),
                    contentPadding: EdgeInsets.zero,
                  ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showLogoutConfirmation() async {
    final confirmed = await _showConfirmationDialog(
      'Logout',
      'Are you sure you want to shutdown the network and logout?',
    );

    if (confirmed && mounted) {
      try {
        _nodeManager.dispose();
      } catch (e) {
        // Continue anyway
      }

      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/login');
      }
    }
  }
}


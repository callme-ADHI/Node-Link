// screens/admin_dashboard.dart
import 'package:flutter/material.dart';
import '../models/node.dart';
import '../widgets/message_bubble.dart';
import '../services/node_manager.dart' as service;

/// Admin dashboard with luxury control center UI
/// Features device management, chat, and network monitoring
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

  // Animation controllers
  late TabController _tabController;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  // Track network status manually since NodeManager doesn't expose it
  bool _isNetworkActive = true;

  @override
  void initState() {
    super.initState();

    _tabController = TabController(length: 2, vsync: this);

    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.7, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Listen for new messages to trigger scroll
    _nodeManager.messagesListenable.addListener(_scrollToBottom);

    // Check if we have nodes to determine network status
    _nodeManager.nodesListenable.addListener(_updateNetworkStatus);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _pulseController.dispose();
    _messageController.dispose();
    _messagesScrollController.dispose();
    _nodeManager.messagesListenable.removeListener(_scrollToBottom);
    _nodeManager.nodesListenable.removeListener(_updateNetworkStatus);
    super.dispose();
  }

  void _updateNetworkStatus() {
    // Simple network status based on whether we have nodes
    final hasNodes = _nodeManager.nodesListenable.value.isNotEmpty;
    if (hasNodes != _isNetworkActive) {
      setState(() {
        _isNetworkActive = hasNodes;
      });
    }
  }

  void _sendMessage() {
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

  // Helper method to check if a node is active (based on lastActive and isConnected)
  bool _isNodeActive(Node node) {
    // Check if the node is connected and has been active recently (within last 30 seconds)
    if (!node.isConnected) return false;

    final now = DateTime.now();
    return now.difference(node.lastActive).inSeconds < 30;
  }

  // Helper method to get status text for a node
  String _getNodeStatusText(Node node) {
    if (!node.isConnected) {
      return 'Disconnected';
    }

    if (_isNodeActive(node)) {
      return 'Online';
    }

    final timeDiff = DateTime.now().difference(node.lastActive);
    if (timeDiff.inMinutes < 1) {
      return 'Recently active';
    } else if (timeDiff.inHours < 1) {
      return '${timeDiff.inMinutes}m ago';
    } else if (timeDiff.inDays < 1) {
      return '${timeDiff.inHours}h ago';
    } else {
      return '${timeDiff.inDays}d ago';
    }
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
              children: [_buildChatTab(theme), _buildDevicesTab(theme)],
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
          // Network status indicator with animation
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
                              color: Colors.green.withValues(alpha: 0.5),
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
                color: theme.colorScheme.primary.withValues(alpha: 0.2),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.1),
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
            ],
          ),
        );
      },
    );
  }

  Widget _buildTabBar(ThemeData theme) {
    return TabBar(
      controller: _tabController,
      tabs: const [
        Tab(text: 'Chat', icon: Icon(Icons.chat_bubble_outline)),
        Tab(text: 'Devices', icon: Icon(Icons.devices)),
      ],
      indicatorColor: theme.colorScheme.primary,
      labelColor: theme.colorScheme.primary,
      unselectedLabelColor: theme.textTheme.bodyMedium?.color,
    );
  }

  Widget _buildChatTab(ThemeData theme) {
    return Column(
      children: [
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
                        color: theme.colorScheme.primary.withValues(alpha: 0.5),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No messages yet',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: theme.textTheme.bodyMedium?.color
                              ?.withValues(alpha: 0.7),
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
                  // For admin view, mark own messages properly
                  final adminMessage = message.copyWith(
                    isOwnMessage: message.sender == '[Admin]',
                  );

                  return MessageBubble(message: adminMessage);
                },
              );
            },
          ),
        ),
        _buildMessageInput(theme),
      ],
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
                  color: theme.colorScheme.primary.withValues(alpha: 0.5),
                ),
                const SizedBox(height: 16),
                Text(
                  'No clients connected',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.textTheme.bodyMedium?.color
                        ?.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Waiting for devices to join the network',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.textTheme.bodyMedium?.color
                        ?.withValues(alpha: 0.5),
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

  Widget _buildMessageInput(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.primary.withValues(alpha: 0.2),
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
                  color: theme.colorScheme.primary.withValues(alpha: 0.2),
                ),
              ),
              child: TextField(
                controller: _messageController,
                decoration: const InputDecoration(
                  hintText: 'Type admin message...',
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  theme.colorScheme.primary,
                  theme.colorScheme.primary.withValues(alpha: 0.8),
                ],
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: theme.colorScheme.primary.withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: IconButton(
              onPressed: _sendMessage,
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
            final activeCount =
                nodes.where((n) => _isNodeActive(n) && !n.isAdmin).length;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  leading: const Icon(Icons.hub),
                  title: const Text('Network Status'),
                  subtitle: Text(_isNetworkActive ? 'Active' : 'Inactive'),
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
      // Dispose NodeManager resources if available
      try {
        _nodeManager.dispose();
      } catch (e) {
        // If dispose doesn't exist, continue anyway
      }

      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/login');
      }
    }
  }
}

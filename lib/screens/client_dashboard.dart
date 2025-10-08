// screens/client_dashboard.dart
import 'package:flutter/material.dart';
import '../models/node.dart';
import '../widgets/message_bubble.dart';
import '../services/node_manager.dart' as service;

/// Client dashboard with minimal, elegant UI
/// Features simple chat interface without admin controls
class ClientDashboard extends StatefulWidget {
  final Node currentNode;

  const ClientDashboard({super.key, required this.currentNode});

  @override
  State<ClientDashboard> createState() => _ClientDashboardState();
}

class _ClientDashboardState extends State<ClientDashboard>
    with TickerProviderStateMixin {
  final service.NodeManager _nodeManager = service.NodeManager.instance;
  final TextEditingController _messageTextController = TextEditingController();
  final ScrollController _messagesScrollController = ScrollController();

  // Animation controllers
  late AnimationController _statusController;
  late Animation<double> _statusPulse;
  late AnimationController _messageAnimationController;
  late Animation<Offset> _messageSlide;

  // Track connection status locally
  bool _isConnected = true;

  @override
  void initState() {
    super.initState();

    _statusController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);

    _statusPulse = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _statusController, curve: Curves.easeInOut),
    );

    _messageAnimationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _messageSlide =
        Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero).animate(
      CurvedAnimation(
        parent: _messageAnimationController,
        curve: Curves.easeOut,
      ),
    );

    // Listen for new messages to trigger scroll
    _nodeManager.messagesListenable.addListener(_onMessagesChanged);
    // Listen for node changes to update connection status
    _nodeManager.nodesListenable.addListener(_updateConnectionStatus);
  }

  @override
  void dispose() {
    _statusController.dispose();
    _messageAnimationController.dispose();
    _messageTextController.dispose();
    _messagesScrollController.dispose();
    _nodeManager.messagesListenable.removeListener(_onMessagesChanged);
    _nodeManager.nodesListenable.removeListener(_updateConnectionStatus);
    super.dispose();
  }

  void _updateConnectionStatus() {
    // Simple connection status based on whether we have nodes
    final hasNodes = _nodeManager.nodesListenable.value.isNotEmpty;
    if (hasNodes != _isConnected) {
      setState(() {
        _isConnected = hasNodes;
      });
    }
  }

  void _onMessagesChanged() {
    _scrollToBottom();
    // Animate new message
    _messageAnimationController.forward().then((_) {
      _messageAnimationController.reset();
    });
  }

  void _sendMessage() {
    final content = _messageTextController.text.trim();
    if (content.isEmpty || !_isConnected) return;

    _messageTextController.clear();
    _nodeManager.sendChatMessage(content, isAdmin: false);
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: _buildAppBar(theme),
      body: Column(
        children: [
          _buildStatusBar(theme),
          Expanded(child: _buildChatArea(theme)),
          _buildMessageInput(theme),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(ThemeData theme) {
    return AppBar(
      title: Row(
        children: [
          AnimatedBuilder(
            animation: _statusPulse,
            builder: (context, child) {
              return Transform.scale(
                scale: _isConnected ? _statusPulse.value : 1.0,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: _isConnected ? Colors.green : Colors.orange,
                    shape: BoxShape.circle,
                    boxShadow: _isConnected
                        ? [
                            BoxShadow(
                              color: Colors.green.withValues(alpha: 0.5),
                              blurRadius: 6,
                            ),
                          ]
                        : null,
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'NodeLink 2',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              Text(
                widget.currentNode.displayName,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        PopupMenuButton<String>(
          onSelected: _handleMenuAction,
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'settings',
              child: ListTile(
                leading: Icon(Icons.settings),
                title: Text('Settings'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const PopupMenuItem(
              value: 'about',
              child: ListTile(
                leading: Icon(Icons.info),
                title: Text('About'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const PopupMenuItem(
              value: 'logout',
              child: ListTile(
                leading: Icon(Icons.logout, color: Colors.red),
                title: Text('Logout', style: TextStyle(color: Colors.red)),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatusBar(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.primary.withValues(alpha: 0.1),
          ),
        ),
      ),
      child: Row(
        children: [
          Icon(
            _isConnected ? Icons.wifi : Icons.wifi_off,
            color: _isConnected
                ? theme.colorScheme.primary
                : theme.colorScheme.error,
            size: 16,
          ),
          const SizedBox(width: 8),
          Text(
            _isConnected ? 'Connected to NodeLink Network' : 'Disconnected',
            style: theme.textTheme.bodySmall?.copyWith(
              color: _isConnected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.error,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatArea(ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            theme.colorScheme.surface,
            theme.colorScheme.surface.withValues(alpha: 0.95),
          ],
        ),
      ),
      child: ValueListenableBuilder<List<ChatMessage>>(
        valueListenable: _nodeManager.messagesListenable,
        builder: (context, messages, child) {
          if (messages.isEmpty) {
            return _buildEmptyState(theme);
          }

          return ListView.builder(
            controller: _messagesScrollController,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: messages.length,
            itemBuilder: (context, index) {
              final message = messages[index];
              // For client view, mark own messages properly
              final clientMessage = message.copyWith(
                isOwnMessage:
                    message.sender.contains(widget.currentNode.displayName),
              );

              return SlideTransition(
                position: index == messages.length - 1
                    ? _messageSlide
                    : const AlwaysStoppedAnimation(Offset.zero),
                child: MessageBubble(
                  message: clientMessage,
                  isClientView: true,
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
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
              color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Start a conversation with the network',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.5),
            ),
          ),
        ],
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
            color: theme.colorScheme.primary.withValues(alpha: 0.1),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.primary.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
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
                controller: _messageTextController,
                enabled: _isConnected,
                decoration: InputDecoration(
                  hintText:
                      _isConnected ? 'Type your message...' : 'Connecting...',
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                ),
                onSubmitted: (_) => _sendMessage(),
                textCapitalization: TextCapitalization.sentences,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: _isConnected
                    ? [
                        theme.colorScheme.primary,
                        theme.colorScheme.primary.withValues(alpha: 0.8),
                      ]
                    : [Colors.grey, Colors.grey.withValues(alpha: 0.8)],
              ),
              shape: BoxShape.circle,
              boxShadow: _isConnected
                  ? [
                      BoxShadow(
                        color: theme.colorScheme.primary.withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: IconButton(
              onPressed: _isConnected ? _sendMessage : null,
              icon: Icon(Icons.send, color: theme.colorScheme.onPrimary),
            ),
          ),
        ],
      ),
    );
  }

  void _handleMenuAction(String action) {
    switch (action) {
      case 'settings':
        _showSettingsDialog();
        break;
      case 'about':
        _showAboutDialog();
        break;
      case 'logout':
        _showLogoutConfirmation();
        break;
    }
  }

  void _showSettingsDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Client Settings'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.person),
              title: const Text('Display Name'),
              subtitle: Text(widget.currentNode.displayName),
              contentPadding: EdgeInsets.zero,
            ),
            ListTile(
              leading: const Icon(Icons.devices),
              title: const Text('Device ID'),
              subtitle: Text(widget.currentNode.macAddress),
              contentPadding: EdgeInsets.zero,
            ),
          ],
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

  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('About NodeLink 2'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Premium LAN Communication Platform'),
            SizedBox(height: 8),
            Text('Version: 2.0.0'),
            SizedBox(height: 8),
            Text('Client Mode - Connected to local network'),
          ],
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text(
          'Are you sure you want to disconnect from the network?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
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

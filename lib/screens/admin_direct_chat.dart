// screens/admin_direct_chat.dart (COMPLETE FIX - MESSAGE DISPLAY)
import 'dart:async';
import 'package:flutter/material.dart';
import '../models/node.dart';
import '../services/node_manager.dart' as service;

/// Direct chat screen for admin to communicate with specific client via TCP
class AdminDirectChat extends StatefulWidget {
  final Node adminNode;
  final Node clientNode;

  const AdminDirectChat({
    super.key,
    required this.adminNode,
    required this.clientNode,
  });

  @override
  State<AdminDirectChat> createState() => _AdminDirectChatState();
}

class _AdminDirectChatState extends State<AdminDirectChat> {
  final service.NodeManager _nodeManager = service.NodeManager.instance;
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  
  final List<DirectMessage> _directMessages = [];
  bool _isSending = false;

  StreamSubscription<service.DirectMessageDisplay>? _displaySubscription;
  StreamSubscription<Map<String, dynamic>>? _rawSubscription;

  @override
  void initState() {
    super.initState();
    
    print('╔═══════════════════════════════════════════════════════════════');
    print('AdminDirectChat INITIALIZING');
    print('  Admin: ${widget.adminNode.displayName} (${widget.adminNode.macAddress})');
    print('  Client: ${widget.clientNode.displayName} (${widget.clientNode.macAddress})');
    print('╚═══════════════════════════════════════════════════════════════');
    
    // Clear unread count when opening chat
    _nodeManager.clearUnreadCount(widget.clientNode.macAddress);
    
    // Load message history
    _loadMessageHistory();
    
    // Subscribe to BOTH streams with error handling
    print('► Setting up display stream subscription...');
    _displaySubscription = _nodeManager.onDirectMessageDisplay.listen(
      _handleDirectMessageDisplay,
      onError: (error) {
        print('✗ ERROR in display stream: $error');
      },
    );
    print('✓ Display stream subscription active');
    
    print('► Setting up raw stream subscription...');
    _rawSubscription = _nodeManager.onDirectMessage.listen(
      _handleRawMessage,
      onError: (error) {
        print('✗ ERROR in raw stream: $error');
      },
    );
    print('✓ Raw stream subscription active');
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _displaySubscription?.cancel();
    _rawSubscription?.cancel();
    super.dispose();
  }

  /// Load existing message history from NodeManager
  void _loadMessageHistory() {
    final history = _nodeManager.getMessageHistory(widget.clientNode.macAddress);
    
    if (history.isNotEmpty) {
      setState(() {
        _directMessages.clear();
        for (final msg in history) {
          _directMessages.add(DirectMessage(
            content: msg.content,
            sender: msg.senderName,
            timestamp: msg.timestamp,
            isFromAdmin: msg.isFromAdmin,
            isOwn: msg.isOwn,
          ));
        }
      });
      
      print('✓ Loaded ${_directMessages.length} messages from history');
      _scrollToBottom();
    }
  }

  /// Handle direct message display stream
  void _handleDirectMessageDisplay(service.DirectMessageDisplay message) {
    print('╔═══════════════════════════════════════════════════════════════');
    print('AdminDirectChat: DISPLAY STREAM message received');
    print('  From: ${message.senderName} (${message.fromNodeId})');
    print('  To: ${message.toNodeId}');
    print('  Content: "${message.content}"');
    print('  IsOwn: ${message.isOwn}');
    print('  IsFromAdmin: ${message.isFromAdmin}');
    
    // Check if this message is part of THIS conversation
    final isClientSending = (
      message.fromNodeId == widget.clientNode.macAddress && 
      message.toNodeId == widget.adminNode.macAddress
    );
    
    final isAdminSending = (
      message.fromNodeId == widget.adminNode.macAddress && 
      message.toNodeId == widget.clientNode.macAddress
    );
    
    final isForThisChat = isClientSending || isAdminSending;
    
    print('  Client→Admin: $isClientSending, Admin→Client: $isAdminSending');
    print('  Is for this chat: $isForThisChat');
    print('╚═══════════════════════════════════════════════════════════════');
    
    if (!isForThisChat) {
      return;
    }
    
    // Check for duplicates
    final isDuplicate = _directMessages.any((msg) => 
      msg.content == message.content && 
      msg.sender == message.senderName &&
      msg.timestamp.millisecondsSinceEpoch == message.timestamp.millisecondsSinceEpoch
    );
    
    if (isDuplicate) {
      print('⚠ Duplicate message, skipping');
      return;
    }
    
    if (mounted) {
      setState(() {
        _directMessages.add(DirectMessage(
          content: message.content,
          sender: message.senderName,
          timestamp: message.timestamp,
          isFromAdmin: message.isFromAdmin,
          isOwn: message.isOwn,
        ));
      });
      
      print('✓ Message added to UI (total: ${_directMessages.length})');
      _scrollToBottom();
    }
  }

  /// Handle raw message stream (fallback)
  void _handleRawMessage(Map<String, dynamic> data) {
    try {
      final type = data['type'] as String?;
      
      // Only handle relevant message types
      if (type != 'tcp_direct' && type != 'tcp_direct_to_admin') {
        return;
      }
      
      final content = data['content'] as String?;
      final fromNodeId = data['from'] as String?;
      final toNodeId = data['to'] as String?;
      final senderName = data['senderName'] as String?;
      final isAdmin = data['isAdmin'] as bool? ?? false;
      final timestamp = data['timestamp'] as int?;
      
      print('╔═══════════════════════════════════════════════════════════════');
      print('AdminDirectChat: RAW STREAM message');
      print('  Type: $type');
      print('  From: $senderName ($fromNodeId)');
      print('  To: $toNodeId');
      print('  Content: "$content"');
      
      if (content == null || senderName == null) {
        print('✗ Invalid message');
        print('╚═══════════════════════════════════════════════════════════════');
        return;
      }
      
      // Check if this message is for our chat
      final isForThisChat = 
          (fromNodeId == widget.clientNode.macAddress && type == 'tcp_direct_to_admin') ||
          (toNodeId == widget.clientNode.macAddress && type == 'tcp_direct');
      
      print('  Is for this chat: $isForThisChat');
      print('╚═══════════════════════════════════════════════════════════════');
      
      if (isForThisChat) {
        // Check if we already have this message
        final isDuplicate = _directMessages.any((msg) => 
          msg.content == content && 
          msg.sender == senderName &&
          (timestamp == null || msg.timestamp.millisecondsSinceEpoch == timestamp)
        );
        
        if (!isDuplicate && mounted) {
          setState(() {
            _directMessages.add(DirectMessage(
              content: content,
              sender: senderName,
              timestamp: timestamp != null 
                  ? DateTime.fromMillisecondsSinceEpoch(timestamp)
                  : DateTime.now(),
              isFromAdmin: isAdmin,
              isOwn: fromNodeId == widget.adminNode.macAddress,
            ));
          });
          
          _scrollToBottom();
        }
      }
    } catch (e) {
      print('ERROR handling raw message: $e');
    }
  }

  void _sendMessage() async {
    final content = _messageController.text.trim();
    if (content.isEmpty || _isSending) return;

    setState(() {
      _isSending = true;
    });

    _messageController.clear();

    print('╔═══════════════════════════════════════════════════════════════');
    print('Sending direct message from admin');
    print('  To: ${widget.clientNode.displayName} (${widget.clientNode.macAddress})');
    print('  Content: "$content"');

    try {
      await _nodeManager.sendDirectMessage(
        toNodeId: widget.clientNode.macAddress,
        content: content,
      );

      print('✓ Message sent successfully');
      print('╚═══════════════════════════════════════════════════════════════');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Message sent'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 1),
          ),
        );
      }

      _scrollToBottom();
    } catch (e) {
      print('✗ ERROR sending message: $e');
      print('╚═══════════════════════════════════════════════════════════════');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send: ${e.toString()}'),
            backgroundColor: Colors.red,
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: () {
                _messageController.text = content;
              },
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tcpConnected = _nodeManager.isTcpConnected;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: theme.colorScheme.primary,
              child: Icon(
                Icons.person,
                size: 18,
                color: theme.colorScheme.onPrimary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.clientNode.displayName,
                    style: const TextStyle(fontSize: 16),
                  ),
                  Row(
                    children: [
                      Icon(
                        tcpConnected ? Icons.lock : Icons.lock_open,
                        size: 12,
                        color: tcpConnected ? Colors.green : Colors.orange,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        tcpConnected ? 'TCP Connected' : 'TCP Offline',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: tcpConnected ? Colors.green : Colors.orange,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: _showChatInfo,
          ),
        ],
      ),
      body: Column(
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
                    'Private TCP conversation with ${widget.clientNode.displayName}',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                Text(
                  '${_directMessages.length} messages',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.green,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _directMessages.isEmpty
                ? _buildEmptyState(theme)
                : _buildMessageList(theme),
          ),
          _buildMessageInput(theme, tcpConnected),
        ],
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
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
            'No messages yet',
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Start a private conversation with ${widget.clientNode.displayName}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.textTheme.bodyMedium?.color?.withOpacity(0.5),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildMessageList(ThemeData theme) {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: _directMessages.length,
      itemBuilder: (context, index) {
        final message = _directMessages[index];
        return _buildMessageBubble(message, theme);
      },
    );
  }

  Widget _buildMessageBubble(DirectMessage message, ThemeData theme) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: message.isOwn
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          if (!message.isOwn) ...[
            CircleAvatar(
              radius: 16,
              backgroundColor: theme.colorScheme.secondary,
              child: Icon(
                Icons.person,
                size: 16,
                color: theme.colorScheme.onSecondary,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment: message.isOwn
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                if (!message.isOwn)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      message.sender,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.secondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: message.isOwn
                          ? [
                              theme.colorScheme.primary,
                              theme.colorScheme.primary.withOpacity(0.8),
                            ]
                          : [
                              theme.colorScheme.surface,
                              theme.colorScheme.surface.withOpacity(0.9),
                            ],
                    ),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(18),
                      topRight: const Radius.circular(18),
                      bottomLeft: message.isOwn
                          ? const Radius.circular(18)
                          : const Radius.circular(4),
                      bottomRight: message.isOwn
                          ? const Radius.circular(4)
                          : const Radius.circular(18),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: message.isOwn
                            ? theme.colorScheme.primary.withOpacity(0.3)
                            : theme.colorScheme.shadow.withOpacity(0.1),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    message.content,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: message.isOwn
                          ? theme.colorScheme.onPrimary
                          : theme.textTheme.bodyMedium?.color,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _formatTime(message.timestamp),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.textTheme.bodyMedium?.color
                        ?.withOpacity(0.5),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          if (message.isOwn) ...[
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 16,
              backgroundColor: theme.colorScheme.primary,
              child: Icon(
                Icons.admin_panel_settings,
                size: 16,
                color: theme.colorScheme.onPrimary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMessageInput(ThemeData theme, bool tcpConnected) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.primary.withOpacity(0.2),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.primary.withOpacity(0.1),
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
                  color: tcpConnected 
                      ? theme.colorScheme.primary.withOpacity(0.2)
                      : Colors.grey.withOpacity(0.2),
                ),
              ),
              child: TextField(
                controller: _messageController,
                enabled: tcpConnected && !_isSending,
                decoration: InputDecoration(
                  hintText: tcpConnected 
                      ? 'Type private message...' 
                      : 'TCP connection required...',
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  prefixIcon: Icon(
                    Icons.lock,
                    color: tcpConnected ? Colors.green : Colors.grey,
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
                colors: (tcpConnected && !_isSending)
                    ? [
                        theme.colorScheme.primary,
                        theme.colorScheme.primary.withOpacity(0.8),
                      ]
                    : [Colors.grey, Colors.grey.withOpacity(0.8)],
              ),
              shape: BoxShape.circle,
              boxShadow: (tcpConnected && !_isSending)
                  ? [
                      BoxShadow(
                        color: theme.colorScheme.primary.withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: IconButton(
              onPressed: (tcpConnected && !_isSending) ? _sendMessage : null,
              icon: _isSending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : Icon(Icons.send, color: theme.colorScheme.onPrimary),
            ),
          ),
        ],
      ),
    );
  }

  void _showChatInfo() {
    final theme = Theme.of(context);
    final adminIp = _nodeManager.adminIp;
    final ipMappings = _nodeManager.ipMappings;
    final clientIp = ipMappings[widget.clientNode.macAddress];
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Chat Information'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              leading: const Icon(Icons.person),
              title: const Text('Client'),
              subtitle: Text(widget.clientNode.displayName),
              contentPadding: EdgeInsets.zero,
            ),
            ListTile(
              leading: const Icon(Icons.fingerprint),
              title: const Text('Client MAC'),
              subtitle: Text(widget.clientNode.macAddress),
              contentPadding: EdgeInsets.zero,
            ),
            if (clientIp != null)
              ListTile(
                leading: const Icon(Icons.language),
                title: const Text('Client IP'),
                subtitle: Text(clientIp),
                contentPadding: EdgeInsets.zero,
              ),
            ListTile(
              leading: Icon(
                _nodeManager.isTcpConnected ? Icons.check_circle : Icons.error,
                color: _nodeManager.isTcpConnected ? Colors.green : Colors.red,
              ),
              title: const Text('TCP Status'),
              subtitle: Text(_nodeManager.isTcpConnected ? 'Connected' : 'Disconnected'),
              contentPadding: EdgeInsets.zero,
            ),
            ListTile(
              leading: const Icon(Icons.message),
              title: const Text('Messages'),
              subtitle: Text('${_directMessages.length} total'),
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

  String _formatTime(DateTime timestamp) {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inHours < 1) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inDays < 1) {
      return '${timestamp.hour}:${timestamp.minute.toString().padLeft(2, '0')}';
    } else {
      return '${timestamp.day}/${timestamp.month} ${timestamp.hour}:${timestamp.minute.toString().padLeft(2, '0')}';
    }
  }
}

/// Represents a direct message in private chat
class DirectMessage {
  final String content;
  final String sender;
  final DateTime timestamp;
  final bool isFromAdmin;
  final bool isOwn;

  const DirectMessage({
    required this.content,
    required this.sender,
    required this.timestamp,
    required this.isFromAdmin,
    required this.isOwn,
  });
}

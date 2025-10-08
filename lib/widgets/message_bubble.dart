// widgets/message_bubble.dart
import 'package:flutter/material.dart';

/// Reusable widget for displaying chat messages
/// Handles different styles for Admin/Client views and message types
class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isClientView;

  const MessageBubble({
    super.key,
    required this.message,
    this.isClientView = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: message.isOwnMessage
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!message.isOwnMessage && !isClientView) _buildAvatar(theme),
          const SizedBox(width: 8),
          Flexible(
            flex: 7,
            child: Column(
              crossAxisAlignment: message.isOwnMessage
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                if (!isClientView || message.isSystem) _buildSenderLabel(theme),
                _buildMessageBubble(theme, context),
                const SizedBox(height: 2),
                _buildTimestamp(theme),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (message.isOwnMessage && !isClientView) _buildAvatar(theme),
        ],
      ),
    );
  }

  Widget _buildAvatar(ThemeData theme) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: message.isSystem
              ? [Colors.grey, Colors.grey.shade600]
              : message.isAdmin || message.isOwnMessage
                  ? [
                      theme.colorScheme.primary,
                      theme.colorScheme.primary.withOpacity(0.8),
                    ]
                  : [
                      theme.colorScheme.secondary,
                      theme.colorScheme.secondary.withOpacity(0.8),
                    ],
        ),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: (message.isAdmin || message.isOwnMessage)
                ? theme.colorScheme.primary.withOpacity(0.3)
                : Colors.grey.withOpacity(0.3),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Icon(
        message.isSystem
            ? Icons.info
            : message.isAdmin
                ? Icons.admin_panel_settings
                : Icons.person,
        color: theme.colorScheme.onPrimary,
        size: 16,
      ),
    );
  }

  Widget _buildSenderLabel(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        message.sender,
        style: theme.textTheme.bodySmall?.copyWith(
          color: message.isSystem
              ? theme.colorScheme.outline
              : message.isAdmin || message.sender.startsWith('[')
                  ? theme.colorScheme.primary
                  : theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildMessageBubble(ThemeData theme, BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.7,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        gradient: _getMessageGradient(theme),
        borderRadius: _getMessageBorderRadius(),
        border: _getMessageBorder(theme),
        boxShadow: [
          BoxShadow(
            color: _getMessageShadowColor(theme),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        message.content,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: _getTextColor(theme),
          fontWeight: message.isSystem ? FontWeight.w500 : FontWeight.normal,
        ),
      ),
    );
  }

  LinearGradient _getMessageGradient(ThemeData theme) {
    if (message.isSystem) {
      return LinearGradient(
        colors: [
          theme.colorScheme.surface,
          theme.colorScheme.surface.withOpacity(0.8),
        ],
      );
    }

    if (message.isOwnMessage) {
      return LinearGradient(
        colors: [
          theme.colorScheme.primary,
          theme.colorScheme.primary.withOpacity(0.8),
        ],
      );
    }

    if (message.isAdmin || message.sender.startsWith('[')) {
      return LinearGradient(
        colors: [
          theme.colorScheme.primary.withOpacity(0.1),
          theme.colorScheme.primary.withOpacity(0.05),
        ],
      );
    }

    // Regular client message
    return LinearGradient(
      colors: [
        theme.colorScheme.surface,
        theme.colorScheme.surface.withOpacity(0.9),
      ],
    );
  }

  BorderRadiusGeometry _getMessageBorderRadius() {
    if (message.isOwnMessage) {
      return const BorderRadius.only(
        topLeft: Radius.circular(18),
        topRight: Radius.circular(18),
        bottomLeft: Radius.circular(18),
        bottomRight: Radius.circular(4),
      );
    } else {
      return const BorderRadius.only(
        topLeft: Radius.circular(4),
        topRight: Radius.circular(18),
        bottomLeft: Radius.circular(18),
        bottomRight: Radius.circular(18),
      );
    }
  }

  Border? _getMessageBorder(ThemeData theme) {
    if (message.isAdmin || message.sender.startsWith('[')) {
      return Border.all(
        color: theme.colorScheme.primary.withOpacity(0.3),
        width: 1,
      );
    }
    return null;
  }

  Color _getMessageShadowColor(ThemeData theme) {
    if (message.isOwnMessage) {
      return theme.colorScheme.primary.withOpacity(0.3);
    }
    if (message.isAdmin || message.sender.startsWith('[')) {
      return theme.colorScheme.primary.withOpacity(0.2);
    }
    return theme.colorScheme.shadow.withOpacity(0.1);
  }

  Color _getTextColor(ThemeData theme) {
    if (message.isOwnMessage) {
      return theme.colorScheme.onPrimary;
    }
    if (message.isSystem) {
      return theme.textTheme.bodyMedium?.color?.withOpacity(0.8) ?? Colors.grey;
    }
    return theme.textTheme.bodyMedium?.color ?? Colors.black;
  }

  Widget _buildTimestamp(ThemeData theme) {
    return Text(
      _formatTime(message.timestamp),
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.textTheme.bodyMedium?.color?.withOpacity(0.5),
        fontSize: 11,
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

/// Represents a chat message with all necessary properties
class ChatMessage {
  final String content;
  final String sender;
  final DateTime timestamp;
  final bool isAdmin;
  final bool isSystem;
  final bool isOwnMessage;

  const ChatMessage({
    required this.content,
    required this.sender,
    required this.timestamp,
    this.isAdmin = false,
    this.isSystem = false,
    this.isOwnMessage = false,
  });

  /// Creates a copy with updated properties
  ChatMessage copyWith({
    String? content,
    String? sender,
    DateTime? timestamp,
    bool? isAdmin,
    bool? isSystem,
    bool? isOwnMessage,
  }) {
    return ChatMessage(
      content: content ?? this.content,
      sender: sender ?? this.sender,
      timestamp: timestamp ?? this.timestamp,
      isAdmin: isAdmin ?? this.isAdmin,
      isSystem: isSystem ?? this.isSystem,
      isOwnMessage: isOwnMessage ?? this.isOwnMessage,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ChatMessage &&
        other.content == content &&
        other.sender == sender &&
        other.timestamp == timestamp;
  }

  @override
  int get hashCode {
    return content.hashCode ^ sender.hashCode ^ timestamp.hashCode;
  }

  @override
  String toString() {
    return 'ChatMessage(content: $content, sender: $sender, '
        'timestamp: $timestamp, isAdmin: $isAdmin, isSystem: $isSystem, '
        'isOwnMessage: $isOwnMessage)';
  }
}

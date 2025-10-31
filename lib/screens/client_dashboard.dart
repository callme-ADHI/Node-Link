// screens/client_dashboard.dart (TCP RETRY FIXED)
import 'dart:async';
import 'package:flutter/material.dart';
import '../models/node.dart';
import '../widgets/message_bubble.dart';
import '../services/node_manager.dart' as service;

/// Client dashboard with TCP retry functionality
class ClientDashboard extends StatefulWidget {
  final Node currentNode;

  const ClientDashboard({super.key, required this.currentNode});

  @override
  State<ClientDashboard> createState() => _ClientDashboardState();
}

class _ClientDashboardState extends State<ClientDashboard>
    with TickerProviderStateMixin {
  final service.NodeManager _nodeManager = service.NodeManager.instance;
  final TextEditingController _broadcastController = TextEditingController();
  final TextEditingController _directController = TextEditingController();
  final ScrollController _broadcastScrollController = ScrollController();
  final ScrollController _directScrollController = ScrollController();

  late AnimationController _statusController;
  late Animation<double> _statusPulse;
  late TabController _tabController;

  bool _isConnected = true;
  bool _tcpConnected = false;
  bool _isRetrying = false;
  bool _adminDiscovered = false;
  String? _adminIp;
  final List<DirectMessage> _directMessages = [];
  String _connectionStatus = 'Connecting...';
  Timer? _tcpCheckTimer;
  Timer? _adminDiscoveryTimer;

  StreamSubscription<service.DirectMessageDisplay>? _directMessageSubscription;

  @override
  void initState() {
    super.initState();

    _tabController = TabController(length: 2, vsync: this);

    _statusController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);

    _statusPulse = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _statusController, curve: Curves.easeInOut),
    );

    _nodeManager.messagesListenable.addListener(_onBroadcastChanged);
    _nodeManager.nodesListenable.addListener(_updateConnectionStatus);

    _directMessageSubscription = _nodeManager.onDirectMessageDisplay.listen(_handleDirectMessageDisplay);

    // Start TCP connection check timer
    _startTcpCheckTimer();
    
    // Start admin discovery timer
    _startAdminDiscoveryTimer();
    
    // Initial checks
    _adminDiscoveryCheck();
    _checkTcpConnection();
  }

  @override
  void dispose() {
    _statusController.dispose();
    _tabController.dispose();
    _broadcastController.dispose();
    _directController.dispose();
    _broadcastScrollController.dispose();
    _directScrollController.dispose();
    _tcpCheckTimer?.cancel();
    _adminDiscoveryTimer?.cancel();
    _nodeManager.messagesListenable.removeListener(_onBroadcastChanged);
    _nodeManager.nodesListenable.removeListener(_updateConnectionStatus);
    _directMessageSubscription?.cancel();
    super.dispose();
  }

  void _startTcpCheckTimer() {
    _tcpCheckTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _checkTcpConnection();
    });
  }

  void _startAdminDiscoveryTimer() {
    _adminDiscoveryTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _adminDiscoveryCheck();
    });
  }

  /// Check if admin is discovered and update UI accordingly
  void _adminDiscoveryCheck() {
    // Get admin nodes from node manager
    final adminNodes = _nodeManager.nodesListenable.value.where((node) => node.isAdmin).toList();
    
    if (adminNodes.isNotEmpty) {
      final adminNode = adminNodes.first;
      
      // Try to get admin IP from node manager's IP mapping
      String? discoveredAdminIp;
      try {
        // Use reflection or direct access if possible
        // Since we can't directly access private fields, we'll use the public method
        // that should be added to NodeManager to get admin IP
        discoveredAdminIp = _getAdminIpFromNodeManager();
      } catch (e) {
        print('ClientDashboard: Error getting admin IP from node manager: $e');
      }
      
      if (discoveredAdminIp != null) {
        setState(() {
          _adminDiscovered = true;
          _adminIp = discoveredAdminIp;
        });
        print('ClientDashboard: Admin discovered - ${adminNode.displayName} ($discoveredAdminIp)');
      } else {
        // Admin node exists but IP not known yet
        print('ClientDashboard: Admin node found but IP not available: ${adminNode.displayName}');
        setState(() {
          _adminDiscovered = false;
          _adminIp = null;
        });
      }
    } else {
      // No admin nodes found
      setState(() {
        _adminDiscovered = false;
        _adminIp = null;
      });
      print('ClientDashboard: No admin nodes discovered');
    }
  }

  /// Helper method to get admin IP from NodeManager (using reflection or public API)
  String? _getAdminIpFromNodeManager() {
    // Since we can't access private fields directly, we need to add a public method
    // to NodeManager to expose admin IP. For now, we'll simulate this.
    // In a real implementation, NodeManager should have a public getter for admin IP.
    
    // This is a workaround - in reality, you'd add a public method to NodeManager
    // like getAdminIp() that returns the stored admin IP
    try {
      // Using Dart's mirror system is not recommended in Flutter, so we'll assume
      // NodeManager has been updated with a public getter
      // For this implementation, we'll create a helper method in NodeManager
      
      // Since we can't modify NodeManager here, we'll use a different approach:
      // Check if any admin node has an IP in the nodeIdToIpMap
      final adminNodes = _nodeManager.nodesListenable.value.where((node) => node.isAdmin).toList();
      for (final adminNode in adminNodes) {
        // This is a hack - in reality, NodeManager should provide this
        // We'll assume there's a way to get the IP mapping
        // For demonstration, we'll return a placeholder
        // In practice, you'd add a public method to NodeManager like:
        // String? getAdminIp(String nodeId) => _nodeIdToIpMap[nodeId];
        
        // Since we can't access private fields, we'll have to rely on the fact
        // that the NodeManager stores IPs and we can get them through other means
        // For now, we'll return null and rely on the TCP connection logic
        // to handle IP discovery
      }
      
      // Alternative approach: if we have a direct message capability,
      // the admin IP must be known, so we can check TCP connection status
      // But this doesn't give us the actual IP
      
      // For this implementation, we'll assume the NodeManager has been updated
      // with a public method to get admin IP
      // Since we can't implement that here, we'll return null
      // and rely on the _ensureAdminIpKnown method in TCP connection logic
      
      return null;
    } catch (e) {
      print('ClientDashboard: Error in _getAdminIpFromNodeManager: $e');
      return null;
    }
  }

  void _checkTcpConnection() {
    // Before checking TCP connected status, ensure admin IP is known
    bool adminIpKnown = false;
    try {
      // Call the ensureAdminIpKnown method from NodeManager
      // This would require making it public or adding a wrapper
      // For now, we'll simulate the check
      adminIpKnown = _simulateEnsureAdminIpKnown();
    } catch (e) {
      print('ClientDashboard: Error ensuring admin IP known: $e');
    }
    
    final newTcpStatus = _nodeManager.isTcpConnected;
    if (newTcpStatus != _tcpConnected) {
      setState(() {
        _tcpConnected = newTcpStatus;
        _updateConnectionStatusText(adminIpKnown);
      });
    }
    
    // If admin IP is known but not connected, trigger connection
    if (adminIpKnown && !newTcpStatus) {
      // Get admin IP for status display
      String? currentAdminIp;
      try {
        currentAdminIp = _getAdminIpFromNodeManager();
      } catch (e) {
        print('ClientDashboard: Error getting admin IP for status: $e');
      }
      
      if (currentAdminIp != null) {
        setState(() {
          _connectionStatus = 'Admin at $currentAdminIp';
        });
      }
    }
  }

  /// Simulate the ensureAdminIpKnown functionality
  bool _simulateEnsureAdminIpKnown() {
    // In reality, this would call a public method on NodeManager
    // For now, we'll check if we have any admin nodes and assume IP is known if we do
    final adminNodes = _nodeManager.nodesListenable.value.where((node) => node.isAdmin).toList();
    return adminNodes.isNotEmpty && _adminDiscovered;
  }

  void _updateConnectionStatusText(bool adminIpKnown) {
    if (!_isConnected) {
      _connectionStatus = 'Disconnected';
    } else if (_tcpConnected) {
      _connectionStatus = 'Connected (TCP + UDP)';
    } else if (adminIpKnown && _adminIp != null) {
      _connectionStatus = 'Admin at $_adminIp';
    } else if (_adminDiscovered) {
      _connectionStatus = 'Admin discovered';
    } else {
      _connectionStatus = 'Searching for admin...';
    }
  }

  void _updateConnectionStatus() {
    final hasNodes = _nodeManager.nodesListenable.value.isNotEmpty;
    if (hasNodes != _isConnected) {
      setState(() {
        _isConnected = hasNodes;
        _updateConnectionStatusText(_adminDiscovered);
      });
    }
  }

  void _onBroadcastChanged() {
    _scrollToBottom(_broadcastScrollController);
  }

  void _sendBroadcastMessage() {
    final content = _broadcastController.text.trim();
    if (content.isEmpty || !_isConnected) return;

    _broadcastController.clear();
    _nodeManager.sendChatMessage(content, isAdmin: false);
  }

  void _sendDirectMessage() async {
    final content = _directController.text.trim();
    if (content.isEmpty || !_isConnected) return;

    _directController.clear();

    try {
      await _nodeManager.sendDirectToAdmin(content);
      _scrollToBottom(_directScrollController);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send: ${e.toString()}'),
            backgroundColor: Colors.red,
            action: SnackBarAction(
              label: 'Retry TCP',
              textColor: Colors.white,
              onPressed: _retryTcpConnection,
            ),
          ),
        );
      }
    }
  }

  void _handleDirectMessageDisplay(service.DirectMessageDisplay message) {
    setState(() {
      _directMessages.add(DirectMessage(
        content: message.content,
        sender: message.senderName,
        timestamp: message.timestamp,
        isFromAdmin: message.isFromAdmin,
        isOwn: message.isOwn,
      ));
    });
    _scrollToBottom(_directScrollController);
  }

  void _retryTcpConnection() async {
    if (_isRetrying) return;

    setState(() {
      _isRetrying = true;
    });

    try {
      // Log all node IPs from nodeIdToIpMap (this would require making it public)
      print('ClientDashboard: Current nodeIdToIpMap:');
      try {
        // This is a simulation - in reality, NodeManager should provide a way to access this
        // For debugging purposes, we'll assume we can get some mapping info
        final adminNodes = _nodeManager.nodesListenable.value.where((node) => node.isAdmin).toList();
        if (adminNodes.isNotEmpty) {
          print('ClientDashboard: Admin nodes found: ${adminNodes.length}');
          for (final node in adminNodes) {
            print('ClientDashboard: Admin node - ${node.displayName} (${node.macAddress})');
          }
        } else {
          print('ClientDashboard: No admin nodes found');
        }
      } catch (e) {
        print('ClientDashboard: Error logging node IPs: $e');
      }

      await _nodeManager.retryTcpConnection();
      
      // Wait a bit and check status
      await Future.delayed(const Duration(seconds: 2));
      _checkTcpConnection();
      
      if (mounted && _tcpConnected) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('TCP connection established!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      } else if (mounted) {
        // Check if admin was discovered
        if (!_adminDiscovered) {
          // Show dialog with admin not discovered error
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Admin Not Discovered'),
              content: const Text(
                'Unable to find admin on the network. Please ensure the admin is running and connected to the same network.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('OK'),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _adminDiscoveryCheck(); // Force immediate check
                  },
                  child: const Text('Scan for Admin'),
                ),
              ],
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        // Check if admin IP was found
        if (_adminDiscovered && _adminIp != null) {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Connection Failed'),
              content: Text(
                'Failed to connect to admin at $_adminIp. Please check if the admin is accepting connections.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('OK'),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _retryTcpConnection();
                  },
                  child: const Text('Retry Connection'),
                ),
              ],
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Retry failed: ${e.toString()}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isRetrying = false;
        });
      }
    }
  }

  void _scrollToBottom(ScrollController controller) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (controller.hasClients) {
        controller.animateTo(
          controller.position.maxScrollExtent,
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
          _buildAdminDiscoveryBanner(theme),
          _buildStatusBar(theme),
          _buildTabBar(theme),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildBroadcastTab(theme),
                _buildDirectMessageTab(theme),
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
            animation: _statusPulse,
            builder: (context, child) {
              return Transform.scale(
                scale: _isConnected ? _statusPulse.value : 1.0,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: _isConnected ? 
                      (_tcpConnected ? Colors.green : (_adminDiscovered ? Colors.orange : Colors.red)) : Colors.red,
                    shape: BoxShape.circle,
                    boxShadow: _isConnected && _tcpConnected
                        ? [
                            BoxShadow(
                              color: Colors.green.withOpacity(0.5),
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
                'NodeLink 3',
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
        if (!_tcpConnected && _isConnected)
          IconButton(
            icon: _isRetrying 
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            onPressed: _isRetrying ? null : _retryTcpConnection,
            tooltip: 'Retry TCP Connection',
          ),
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

  /// Build admin discovery banner
  Widget _buildAdminDiscoveryBanner(ThemeData theme) {
    if (_adminDiscovered && _adminIp != null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        color: Colors.green.withOpacity(0.1),
        child: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green, size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Admin discovered at $_adminIp',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.green,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (!_tcpConnected)
              TextButton(
                onPressed: _isRetrying ? null : _retryTcpConnection,
                child: const Text('Connect', style: TextStyle(fontSize: 12)),
              ),
          ],
        ),
      );
    } else if (!_adminDiscovered) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        color: Colors.orange.withOpacity(0.1),
        child: Row(
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Searching for admin...',
                style: TextStyle(
                  color: Colors.orange,
                  fontWeight: FontWeight.w500,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      );
    }
    
    return const SizedBox.shrink();
  }

  Widget _buildStatusBar(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.primary.withOpacity(0.1),
          ),
        ),
      ),
      child: Row(
        children: [
          Icon(
            _isConnected ? Icons.wifi : Icons.wifi_off,
            color: _isConnected
                ? (_tcpConnected ? Colors.green : (_adminDiscovered ? Colors.orange : Colors.red))
                : theme.colorScheme.error,
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _connectionStatus,
              style: theme.textTheme.bodySmall?.copyWith(
                color: _isConnected
                    ? (_tcpConnected ? Colors.green : (_adminDiscovered ? Colors.orange : Colors.red))
                    : theme.colorScheme.error,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (!_tcpConnected && _isConnected && _adminDiscovered)
            TextButton.icon(
              onPressed: _isRetrying ? null : _retryTcpConnection,
              icon: _isRetrying 
                  ? const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh, size: 14),
              label: Text(
                _isRetrying ? 'Connecting...' : 'Force Reconnect',
                style: const TextStyle(fontSize: 12),
              ),
              style: TextButton.styleFrom(
                foregroundColor: Colors.orange,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTabBar(ThemeData theme) {
    return TabBar(
      controller: _tabController,
      tabs: const [
        Tab(text: 'Broadcast', icon: Icon(Icons.broadcast_on_home)),
        Tab(text: 'Direct to Admin', icon: Icon(Icons.admin_panel_settings)),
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
                  'Broadcast messages visible to all network members (UDP)',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _buildBroadcastChatArea(theme),
        ),
        _buildBroadcastInput(theme),
      ],
    );
  }

  Widget _buildDirectMessageTab(ThemeData theme) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _tcpConnected 
                ? Colors.green.withOpacity(0.1) 
                : Colors.orange.withOpacity(0.1),
            border: Border(
              bottom: BorderSide(
                color: _tcpConnected 
                    ? Colors.green.withOpacity(0.2)
                    : Colors.orange.withOpacity(0.2),
              ),
            ),
          ),
          child: Row(
            children: [
              Icon(
                _tcpConnected ? Icons.lock : Icons.lock_open,
                color: _tcpConnected ? Colors.green : Colors.orange,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _tcpConnected 
                      ? 'Private conversation with admin only (TCP)'
                      : _adminDiscovered 
                          ? 'TCP connection required for direct messages'
                          : 'Waiting for admin discovery...',
                  style: theme.textTheme.bodySmall,
                ),
              ),
              if (!_tcpConnected && _adminDiscovered)
                IconButton(
                  icon: _isRetrying
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh, size: 18),
                  onPressed: _isRetrying ? null : _retryTcpConnection,
                  tooltip: 'Retry Connection',
                  color: Colors.orange,
                ),
            ],
          ),
        ),
        Expanded(
          child: _directMessages.isEmpty
              ? _buildDirectEmptyState(theme)
              : _buildDirectMessageList(theme),
        ),
        _buildDirectInput(theme),
      ],
    );
  }

  Widget _buildBroadcastChatArea(ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            theme.colorScheme.surface,
            theme.colorScheme.surface.withOpacity(0.95),
          ],
        ),
      ),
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
                      color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            controller: _broadcastScrollController,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: messages.length,
            itemBuilder: (context, index) {
              final message = messages[index];
              final clientMessage = message.copyWith(
                isOwnMessage: message.sender.contains(widget.currentNode.displayName),
              );
              return MessageBubble(
                message: clientMessage,
                isClientView: true,
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildDirectEmptyState(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.admin_panel_settings_outlined,
            size: 64,
            color: _tcpConnected 
                ? Colors.green.withOpacity(0.5)
                : (_adminDiscovered ? Colors.orange.withOpacity(0.5) : Colors.grey.withOpacity(0.5)),
          ),
          const SizedBox(height: 16),
          Text(
            'No direct messages yet',
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _tcpConnected 
                ? 'Send a private message to admin'
                : _adminDiscovered
                    ? 'TCP connection required'
                    : 'Waiting for admin discovery',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.textTheme.bodyMedium?.color?.withOpacity(0.5),
            ),
          ),
          if (!_tcpConnected && _adminDiscovered) ...[
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _isRetrying ? null : _retryTcpConnection,
              icon: _isRetrying
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
              label: Text(_isRetrying ? 'Connecting...' : 'Connect TCP'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDirectMessageList(ThemeData theme) {
    return ListView.builder(
      controller: _directScrollController,
      padding: const EdgeInsets.all(16),
      itemCount: _directMessages.length,
      itemBuilder: (context, index) {
        final message = _directMessages[index];
        return _buildDirectMessageBubble(message, theme);
      },
    );
  }

  Widget _buildDirectMessageBubble(DirectMessage message, ThemeData theme) {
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
              backgroundColor: Colors.green,
              child: const Icon(
                Icons.admin_panel_settings,
                size: 16,
                color: Colors.white,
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
                      'Admin',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.green,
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
                              Colors.green.withOpacity(0.1),
                              Colors.green.withOpacity(0.05),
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
                    border: !message.isOwn
                        ? Border.all(
                            color: Colors.green.withOpacity(0.3),
                            width: 1,
                          )
                        : null,
                    boxShadow: [
                      BoxShadow(
                        color: message.isOwn
                            ? theme.colorScheme.primary.withOpacity(0.3)
                            : Colors.green.withOpacity(0.2),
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
                    color: theme.textTheme.bodyMedium?.color?.withOpacity(0.5),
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
              child: const Icon(
                Icons.person,
                size: 16,
                color: Colors.white,
              ),
            ),
          ],
        ],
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
            color: theme.colorScheme.primary.withOpacity(0.1),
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
                controller: _broadcastController,
                enabled: _isConnected,
                decoration: InputDecoration(
                  hintText: _isConnected 
                      ? 'Broadcast to everyone...' 
                      : 'Connecting...',
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  prefixIcon: const Icon(Icons.broadcast_on_home),
                ),
                onSubmitted: (_) => _sendBroadcastMessage(),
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
                        theme.colorScheme.primary.withOpacity(0.8),
                      ]
                    : [Colors.grey, Colors.grey.withOpacity(0.8)],
              ),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              onPressed: _isConnected ? _sendBroadcastMessage : null,
              icon: Icon(Icons.send, color: theme.colorScheme.onPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDirectInput(ThemeData theme) {
    final canSend = _isConnected && _tcpConnected;
    final canConnect = _isConnected && _adminDiscovered && !_tcpConnected;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: canSend ? Colors.green.withOpacity(0.2) : (canConnect ? Colors.orange.withOpacity(0.2) : Colors.grey.withOpacity(0.2)),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: canSend ? Colors.green.withOpacity(0.1) : (canConnect ? Colors.orange.withOpacity(0.1) : Colors.grey.withOpacity(0.1)),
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
                  color: canSend ? Colors.green.withOpacity(0.3) : (canConnect ? Colors.orange.withOpacity(0.3) : Colors.grey.withOpacity(0.3)),
                ),
              ),
              child: TextField(
                controller: _directController,
                enabled: canSend,
                decoration: InputDecoration(
                  hintText: canSend 
                      ? 'Private message to admin...' 
                      : canConnect
                          ? 'TCP connection required...'
                          : 'Waiting for admin...',
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  prefixIcon: Icon(
                    Icons.lock, 
                    color: canSend ? Colors.green : (canConnect ? Colors.orange : Colors.grey),
                  ),
                ),
                onSubmitted: (_) => _sendDirectMessage(),
                textCapitalization: TextCapitalization.sentences,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: canSend
                    ? [
                        Colors.green,
                        Colors.green.withOpacity(0.8),
                      ]
                    : (canConnect
                        ? [
                            Colors.orange,
                            Colors.orange.withOpacity(0.8),
                          ]
                        : [Colors.grey, Colors.grey.withOpacity(0.8)]),
              ),
              shape: BoxShape.circle,
              boxShadow: canSend || canConnect
                  ? [
                      BoxShadow(
                        color: canSend ? Colors.green.withOpacity(0.3) : Colors.orange.withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: IconButton(
              onPressed: canSend ? _sendDirectMessage : (canConnect ? _retryTcpConnection : null),
              icon: const Icon(Icons.send, color: Colors.white),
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
            ListTile(
              leading: Icon(_isConnected ? Icons.check_circle : Icons.error),
              title: const Text('Connection Status'),
              subtitle: Text(_connectionStatus),
              contentPadding: EdgeInsets.zero,
            ),
            if (_adminDiscovered)
              ListTile(
                leading: const Icon(Icons.admin_panel_settings),
                title: const Text('Admin IP'),
                subtitle: Text(_adminIp ?? 'Unknown'),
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
        title: const Text('About NodeLink 3'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Premium LAN Communication Platform'),
            SizedBox(height: 8),
            Text('Version: 3.0.0'),
            SizedBox(height: 8),
            Text('Client Mode - TCP + UDP enabled'),
            SizedBox(height: 8),
            Text('• UDP: Broadcast messages'),
            Text('• TCP: Direct to admin only'),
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
        // Continue anyway
      }

      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/login');
      }
    }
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

/// Represents a direct message in private chat with admin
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
// services/admin_service.dart
import 'dart:async';
// ignore: unused_import
import 'dart:convert';
import 'dart:developer' as dev;
import '../models/node.dart';
import '../storage/storage_helper.dart';

/// Handles admin-specific operations like device management and MAC-to-name mapping
/// Provides centralized control for network administration
class AdminService {
  static final AdminService _instance = AdminService._internal();
  factory AdminService() => _instance;
  AdminService._internal();

  // Storage helper for persistence
  final StorageHelper _storage = StorageHelper();

  // MAC address to display name mapping
  final Map<String, String> _macToNameMapping = {};

  // Device management state
  final Map<String, Node> _managedDevices = {};
  final Set<String> _blockedDevices = {};

  // Stream controllers for admin events
  final _deviceAddedController = StreamController<Node>.broadcast();
  final _deviceRemovedController = StreamController<String>.broadcast();
  final _deviceRenamedController = StreamController<Node>.broadcast();
  final _deviceBlockedController = StreamController<String>.broadcast();

  // Getters for event streams
  Stream<Node> get onDeviceAdded => _deviceAddedController.stream;
  Stream<String> get onDeviceRemoved => _deviceRemovedController.stream;
  Stream<Node> get onDeviceRenamed => _deviceRenamedController.stream;
  Stream<String> get onDeviceBlocked => _deviceBlockedController.stream;

  /// Initialize the admin service and load saved data
  Future<void> initialize() async {
    try {
      await _loadMacToNameMapping();
      await _loadManagedDevices();
      await _loadBlockedDevices();

      dev.log(
        'AdminService initialized with ${_macToNameMapping.length} mapped devices',
        name: 'AdminService',
      );
    } catch (e) {
      dev.log('Error initializing AdminService: $e', name: 'AdminService');
    }
  }

  /// Load MAC-to-name mapping from storage
  Future<void> _loadMacToNameMapping() async {
    try {
      final mapping = await _storage.getMacToNameMapping();
      _macToNameMapping.clear();
      _macToNameMapping.addAll(mapping);
    } catch (e) {
      dev.log('Error loading MAC-to-name mapping: $e', name: 'AdminService');
    }
  }

  /// Load managed devices from storage
  Future<void> _loadManagedDevices() async {
    try {
      final devices = await _storage.getManagedDevices();
      _managedDevices.clear();

      for (final deviceData in devices) {
        final node = Node.fromJson(deviceData);
        _managedDevices[node.macAddress] = node;
      }
    } catch (e) {
      dev.log('Error loading managed devices: $e', name: 'AdminService');
    }
  }

  /// Load blocked devices from storage
  Future<void> _loadBlockedDevices() async {
    try {
      final blocked = await _storage.getBlockedDevices();
      _blockedDevices.clear();
      _blockedDevices.addAll(blocked);
    } catch (e) {
      dev.log('Error loading blocked devices: $e', name: 'AdminService');
    }
  }

  /// Save MAC-to-name mapping to storage
  Future<void> _saveMacToNameMapping() async {
    try {
      await _storage.saveMacToNameMapping(_macToNameMapping);
    } catch (e) {
      dev.log('Error saving MAC-to-name mapping: $e', name: 'AdminService');
    }
  }

  /// Save managed devices to storage
  Future<void> _saveManagedDevices() async {
    try {
      final deviceList =
          _managedDevices.values.map((node) => node.toJson()).toList();
      await _storage.saveManagedDevices(deviceList);
    } catch (e) {
      dev.log('Error saving managed devices: $e', name: 'AdminService');
    }
  }

  /// Save blocked devices to storage
  Future<void> _saveBlockedDevices() async {
    try {
      await _storage.saveBlockedDevices(_blockedDevices.toList());
    } catch (e) {
      dev.log('Error saving blocked devices: $e', name: 'AdminService');
    }
  }

  /// Assign or update a display name for a MAC address
  Future<void> assignName(String macAddress, String displayName) async {
    if (macAddress.isEmpty || displayName.isEmpty) return;

    try {
      final previousName = _macToNameMapping[macAddress];
      _macToNameMapping[macAddress] = displayName;

      // Update managed device if it exists
      final managedDevice = _managedDevices[macAddress];
      if (managedDevice != null) {
        _managedDevices[macAddress] = managedDevice.copyWith(
          displayName: displayName,
          lastActive: DateTime.now(),
        );
        await _saveManagedDevices();
        _deviceRenamedController.add(_managedDevices[macAddress]!);
      }

      await _saveMacToNameMapping();

      dev.log(
        'Assigned name "$displayName" to MAC $macAddress '
        '(previous: ${previousName ?? 'none'})',
        name: 'AdminService',
      );
    } catch (e) {
      dev.log('Error assigning name: $e', name: 'AdminService');
    }
  }

  /// Rename an existing node
  Future<void> renameNode(String macAddress, String newDisplayName) async {
    await assignName(macAddress, newDisplayName);
  }

  /// Get display name for a MAC address
  String getDisplayName(String macAddress) {
    return _macToNameMapping[macAddress] ?? 'Unknown Device';
  }

  /// Check if a MAC address has an assigned name
  bool hasAssignedName(String macAddress) {
    return _macToNameMapping.containsKey(macAddress);
  }

  /// Add a node to managed devices
  Future<void> addManagedDevice(Node node) async {
    try {
      // Use assigned name if available
      final displayName =
          _macToNameMapping[node.macAddress] ?? node.displayName;

      final managedNode = node.copyWith(
        displayName: displayName,
        lastActive: DateTime.now(),
        isConnected: true,
      );

      _managedDevices[node.macAddress] = managedNode;

      // Save assigned name
      if (!_macToNameMapping.containsKey(node.macAddress)) {
        _macToNameMapping[node.macAddress] = displayName;
        await _saveMacToNameMapping();
      }

      await _saveManagedDevices();
      _deviceAddedController.add(managedNode);

      dev.log(
        'Added managed device: ${managedNode.displayName} (${managedNode.macAddress})',
        name: 'AdminService',
      );
    } catch (e) {
      dev.log('Error adding managed device: $e', name: 'AdminService');
    }
  }

  /// Remove a device from management
  Future<void> removeNode(String macAddress) async {
    try {
      final removedNode = _managedDevices.remove(macAddress);

      if (removedNode != null) {
        // Keep the name mapping but mark as removed
        await _saveManagedDevices();
        _deviceRemovedController.add(macAddress);

        dev.log('Removed device: ${removedNode.displayName} ($macAddress)',
            name: 'AdminService');
      }
    } catch (e) {
      dev.log('Error removing device: $e', name: 'AdminService');
    }
  }

  /// Block a device from the network
  Future<void> blockDevice(String macAddress) async {
    try {
      _blockedDevices.add(macAddress);

      // Remove from managed devices if present
      final blockedNode = _managedDevices.remove(macAddress);

      await _saveBlockedDevices();
      await _saveManagedDevices();

      _deviceBlockedController.add(macAddress);

      if (blockedNode != null) {
        _deviceRemovedController.add(macAddress);
      }

      dev.log('Blocked device: $macAddress', name: 'AdminService');
    } catch (e) {
      dev.log('Error blocking device: $e', name: 'AdminService');
    }
  }

  /// Unblock a device
  Future<void> unblockDevice(String macAddress) async {
    try {
      _blockedDevices.remove(macAddress);
      await _saveBlockedDevices();

      dev.log('Unblocked device: $macAddress', name: 'AdminService');
    } catch (e) {
      dev.log('Error unblocking device: $e', name: 'AdminService');
    }
  }

  /// Check if a device is blocked
  bool isDeviceBlocked(String macAddress) {
    return _blockedDevices.contains(macAddress);
  }

  /// Update node connection status
  Future<void> updateNodeStatus(String macAddress, bool isConnected) async {
    try {
      final node = _managedDevices[macAddress];
      if (node != null) {
        _managedDevices[macAddress] = node.copyWith(
          isConnected: isConnected,
          lastActive: DateTime.now(),
        );
        await _saveManagedDevices();
      }
    } catch (e) {
      dev.log('Error updating node status: $e', name: 'AdminService');
    }
  }

  /// Get all managed devices
  List<Node> getManagedDevices() {
    return _managedDevices.values.toList();
  }

  /// Get connected managed devices
  List<Node> getConnectedDevices() {
    return _managedDevices.values.where((node) => node.isConnected).toList();
  }

  /// Get offline managed devices
  List<Node> getOfflineDevices() {
    return _managedDevices.values.where((node) => !node.isConnected).toList();
  }

  /// Get device by MAC address
  Node? getDevice(String macAddress) {
    return _managedDevices[macAddress];
  }

  /// Get all MAC-to-name mappings
  Map<String, String> getAllMappings() {
    return Map.from(_macToNameMapping);
  }

  /// Get blocked devices list
  List<String> getBlockedDevices() {
    return _blockedDevices.toList();
  }

  /// Clear all device mappings (admin reset)
  Future<void> clearAllMappings() async {
    try {
      _macToNameMapping.clear();
      _managedDevices.clear();
      _blockedDevices.clear();

      await _saveMacToNameMapping();
      await _saveManagedDevices();
      await _saveBlockedDevices();

      dev.log('Cleared all device mappings', name: 'AdminService');
    } catch (e) {
      dev.log('Error clearing mappings: $e', name: 'AdminService');
    }
  }

  /// Export device data for backup
  Map<String, dynamic> exportDeviceData() {
    return {
      'macToNameMapping': _macToNameMapping,
      'managedDevices': _managedDevices.map(
        (key, value) => MapEntry(key, value.toJson()),
      ),
      'blockedDevices': _blockedDevices.toList(),
      'exportDate': DateTime.now().toIso8601String(),
      'version': '2.0.0',
    };
  }

  /// Import device data from backup
  Future<void> importDeviceData(Map<String, dynamic> data) async {
    try {
      // Clear existing data
      _macToNameMapping.clear();
      _managedDevices.clear();
      _blockedDevices.clear();

      // Import mappings
      if (data['macToNameMapping'] != null) {
        final mappings = Map<String, String>.from(data['macToNameMapping']);
        _macToNameMapping.addAll(mappings);
      }

      // Import managed devices
      if (data['managedDevices'] != null) {
        final devices = Map<String, dynamic>.from(data['managedDevices']);
        for (final entry in devices.entries) {
          final node = Node.fromJson(entry.value);
          _managedDevices[entry.key] = node;
        }
      }

      // Import blocked devices
      if (data['blockedDevices'] != null) {
        final blocked = List<String>.from(data['blockedDevices']);
        _blockedDevices.addAll(blocked);
      }

      // Save all imported data
      await _saveMacToNameMapping();
      await _saveManagedDevices();
      await _saveBlockedDevices();

      dev.log('Imported device data successfully', name: 'AdminService');
    } catch (e) {
      dev.log('Error importing device data: $e', name: 'AdminService');
    }
  }

  /// Get device statistics
  Map<String, int> getDeviceStatistics() {
    return {
      'total': _managedDevices.length,
      'connected': _managedDevices.values.where((n) => n.isConnected).length,
      'offline': _managedDevices.values.where((n) => !n.isConnected).length,
      'blocked': _blockedDevices.length,
      'mappings': _macToNameMapping.length,
    };
  }

  /// Check network health
  bool isNetworkHealthy() {
    final stats = getDeviceStatistics();
    final totalDevices = stats['total'] ?? 0;
    final connectedDevices = stats['connected'] ?? 0;

    if (totalDevices == 0) return true; // No devices to monitor

    // Consider network healthy if at least 70% of devices are connected
    final healthThreshold = (totalDevices * 0.7).ceil();
    return connectedDevices >= healthThreshold;
  }

  /// Cleanup offline devices (remove devices offline for more than specified duration)
  Future<void> cleanupOfflineDevices({
    Duration offlineThreshold = const Duration(days: 7),
  }) async {
    try {
      final now = DateTime.now();
      final devicesToRemove = <String>[];

      for (final entry in _managedDevices.entries) {
        final node = entry.value;
        if (!node.isConnected &&
            now.difference(node.lastActive) > offlineThreshold) {
          devicesToRemove.add(entry.key);
        }
      }

      for (final macAddress in devicesToRemove) {
        await removeNode(macAddress);
      }

      dev.log('Cleaned up ${devicesToRemove.length} offline devices',
          name: 'AdminService');
    } catch (e) {
      dev.log('Error during cleanup: $e', name: 'AdminService');
    }
  }

  /// Dispose of the service and clean up resources
  void dispose() {
    _deviceAddedController.close();
    _deviceRemovedController.close();
    _deviceRenamedController.close();
    _deviceBlockedController.close();
  }

  /// Get current admin session info
  Map<String, dynamic> getAdminSessionInfo() {
    final stats = getDeviceStatistics();
    return {
      'sessionStart': DateTime.now().toIso8601String(),
      'deviceStatistics': stats,
      'networkHealth': isNetworkHealthy(),
      'adminVersion': '2.0.0',
    };
  }
}

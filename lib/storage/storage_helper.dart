// storage/storage_helper.dart
import 'dart:convert';
import 'dart:io';
import 'dart:developer' as developer;

/// Handles local data persistence for NodeLink 2
/// Manages storage of device mappings, session data, and user preferences
class StorageHelper {
  static final StorageHelper _instance = StorageHelper._internal();
  factory StorageHelper() => _instance;
  StorageHelper._internal();

  // Storage file names
  static const String _macToNameFile = 'mac_to_name_mapping.json';
  static const String _managedDevicesFile = 'managed_devices.json';
  static const String _blockedDevicesFile = 'blocked_devices.json';
  static const String _sessionDataFile = 'session_data.json';
  static const String _userPreferencesFile = 'user_preferences.json';
  static const String _messageHistoryFile = 'message_history.json';

  // Cache for frequently accessed data
  final Map<String, dynamic> _cache = {};

  // Directory for app data
  Directory? _appDirectory;

  /// Initialize the storage helper
  Future<void> initialize() async {
    try {
      // Use current directory for now (fallback approach)
      final currentDir = Directory.current;

      // Ensure the NodeLink directory exists
      final nodeinkDir = Directory('${currentDir.path}/NodeLink2_data');
      if (!await nodeinkDir.exists()) {
        await nodeinkDir.create(recursive: true);
      }
      _appDirectory = nodeinkDir;

      developer.log('StorageHelper initialized at: ${_appDirectory!.path}');
    } catch (e) {
      developer.log('Error initializing StorageHelper: $e');
      // Final fallback to temp directory
      _appDirectory = Directory.systemTemp;
    }
  }

  /// Get app directory, initialize if needed
  Future<Directory> get _directory async {
    _appDirectory ??= await _initializeDirectory();
    return _appDirectory!;
  }

  Future<Directory> _initializeDirectory() async {
    try {
      final currentDir = Directory.current;
      final nodeinkDir = Directory('${currentDir.path}/NodeLink2_data');
      if (!await nodeinkDir.exists()) {
        await nodeinkDir.create(recursive: true);
      }
      return nodeinkDir;
    } catch (e) {
      developer.log('Error getting app directory: $e');
      return Directory.systemTemp;
    }
  }

  /// Save MAC-to-name mapping
  Future<void> saveMacToNameMapping(Map<String, String> mapping) async {
    try {
      final dir = await _directory;
      final file = File('${dir.path}/$_macToNameFile');

      final data = {
        'mapping': mapping,
        'lastUpdated': DateTime.now().toIso8601String(),
        'version': '2.0.0',
      };

      await file.writeAsString(json.encode(data));
      _cache['macToNameMapping'] = mapping;

      developer.log('Saved ${mapping.length} MAC-to-name mappings');
    } catch (e) {
      developer.log('Error saving MAC-to-name mapping: $e');
    }
  }

  /// Load MAC-to-name mapping
  Future<Map<String, String>> getMacToNameMapping() async {
    try {
      // Check cache first
      if (_cache.containsKey('macToNameMapping')) {
        return Map<String, String>.from(_cache['macToNameMapping']);
      }

      final dir = await _directory;
      final file = File('${dir.path}/$_macToNameFile');

      if (!await file.exists()) {
        return {};
      }

      final content = await file.readAsString();
      final data = json.decode(content);

      final mapping = Map<String, String>.from(data['mapping'] ?? {});
      _cache['macToNameMapping'] = mapping;

      return mapping;
    } catch (e) {
      developer.log('Error loading MAC-to-name mapping: $e');
      return {};
    }
  }

  /// Save managed devices
  Future<void> saveManagedDevices(List<Map<String, dynamic>> devices) async {
    try {
      final dir = await _directory;
      final file = File('${dir.path}/$_managedDevicesFile');

      final data = {
        'devices': devices,
        'lastUpdated': DateTime.now().toIso8601String(),
        'count': devices.length,
        'version': '2.0.0',
      };

      await file.writeAsString(json.encode(data));
      _cache['managedDevices'] = devices;

      developer.log('Saved ${devices.length} managed devices');
    } catch (e) {
      developer.log('Error saving managed devices: $e');
    }
  }

  /// Load managed devices
  Future<List<Map<String, dynamic>>> getManagedDevices() async {
    try {
      // Check cache first
      if (_cache.containsKey('managedDevices')) {
        return List<Map<String, dynamic>>.from(_cache['managedDevices']);
      }

      final dir = await _directory;
      final file = File('${dir.path}/$_managedDevicesFile');

      if (!await file.exists()) {
        return [];
      }

      final content = await file.readAsString();
      final data = json.decode(content);

      final devices = List<Map<String, dynamic>>.from(data['devices'] ?? []);
      _cache['managedDevices'] = devices;

      return devices;
    } catch (e) {
      developer.log('Error loading managed devices: $e');
      return [];
    }
  }

  /// Save blocked devices
  Future<void> saveBlockedDevices(List<String> blockedDevices) async {
    try {
      final dir = await _directory;
      final file = File('${dir.path}/$_blockedDevicesFile');

      final data = {
        'blockedDevices': blockedDevices,
        'lastUpdated': DateTime.now().toIso8601String(),
        'count': blockedDevices.length,
        'version': '2.0.0',
      };

      await file.writeAsString(json.encode(data));
      _cache['blockedDevices'] = blockedDevices;

      developer.log('Saved ${blockedDevices.length} blocked devices');
    } catch (e) {
      developer.log('Error saving blocked devices: $e');
    }
  }

  /// Load blocked devices
  Future<List<String>> getBlockedDevices() async {
    try {
      // Check cache first
      if (_cache.containsKey('blockedDevices')) {
        return List<String>.from(_cache['blockedDevices']);
      }

      final dir = await _directory;
      final file = File('${dir.path}/$_blockedDevicesFile');

      if (!await file.exists()) {
        return [];
      }

      final content = await file.readAsString();
      final data = json.decode(content);

      final blocked = List<String>.from(data['blockedDevices'] ?? []);
      _cache['blockedDevices'] = blocked;

      return blocked;
    } catch (e) {
      developer.log('Error loading blocked devices: $e');
      return [];
    }
  }

  /// Save session data (login info, preferences, etc.)
  Future<void> saveSessionData(Map<String, dynamic> sessionData) async {
    try {
      final dir = await _directory;
      final file = File('${dir.path}/$_sessionDataFile');

      final data = {
        'sessionData': sessionData,
        'lastUpdated': DateTime.now().toIso8601String(),
        'version': '2.0.0',
      };

      await file.writeAsString(json.encode(data));
      _cache['sessionData'] = sessionData;

      developer.log('Saved session data');
    } catch (e) {
      developer.log('Error saving session data: $e');
    }
  }

  /// Load session data
  Future<Map<String, dynamic>> getSessionData() async {
    try {
      // Check cache first
      if (_cache.containsKey('sessionData')) {
        return Map<String, dynamic>.from(_cache['sessionData']);
      }

      final dir = await _directory;
      final file = File('${dir.path}/$_sessionDataFile');

      if (!await file.exists()) {
        return {};
      }

      final content = await file.readAsString();
      final data = json.decode(content);

      final sessionData = Map<String, dynamic>.from(data['sessionData'] ?? {});
      _cache['sessionData'] = sessionData;

      return sessionData;
    } catch (e) {
      developer.log('Error loading session data: $e');
      return {};
    }
  }

  /// Save user preferences (theme, settings, etc.)
  Future<void> saveUserPreferences(Map<String, dynamic> preferences) async {
    try {
      final dir = await _directory;
      final file = File('${dir.path}/$_userPreferencesFile');

      final data = {
        'preferences': preferences,
        'lastUpdated': DateTime.now().toIso8601String(),
        'version': '2.0.0',
      };

      await file.writeAsString(json.encode(data));
      _cache['userPreferences'] = preferences;

      developer.log('Saved user preferences');
    } catch (e) {
      developer.log('Error saving user preferences: $e');
    }
  }

  /// Load user preferences
  Future<Map<String, dynamic>> getUserPreferences() async {
    try {
      // Check cache first
      if (_cache.containsKey('userPreferences')) {
        return Map<String, dynamic>.from(_cache['userPreferences']);
      }

      final dir = await _directory;
      final file = File('${dir.path}/$_userPreferencesFile');

      if (!await file.exists()) {
        // Return default preferences
        return {
          'theme': 'dark',
          'notifications': true,
          'autoReconnect': true,
          'soundEnabled': true,
          'language': 'en',
        };
      }

      final content = await file.readAsString();
      final data = json.decode(content);

      final preferences = Map<String, dynamic>.from(data['preferences'] ?? {});
      _cache['userPreferences'] = preferences;

      return preferences;
    } catch (e) {
      developer.log('Error loading user preferences: $e');
      return {
        'theme': 'dark',
        'notifications': true,
        'autoReconnect': true,
        'soundEnabled': true,
        'language': 'en',
      };
    }
  }

  /// Save message history for offline viewing
  Future<void> saveMessageHistory(List<Map<String, dynamic>> messages) async {
    try {
      final dir = await _directory;
      final file = File('${dir.path}/$_messageHistoryFile');

      // Only keep last 1000 messages to manage file size
      final limitedMessages = messages.length > 1000
          ? messages.sublist(messages.length - 1000)
          : messages;

      final data = {
        'messages': limitedMessages,
        'lastUpdated': DateTime.now().toIso8601String(),
        'count': limitedMessages.length,
        'version': '2.0.0',
      };

      await file.writeAsString(json.encode(data));
      _cache['messageHistory'] = limitedMessages;

      developer.log('Saved ${limitedMessages.length} messages to history');
    } catch (e) {
      developer.log('Error saving message history: $e');
    }
  }

  /// Load message history
  Future<List<Map<String, dynamic>>> getMessageHistory() async {
    try {
      // Check cache first
      if (_cache.containsKey('messageHistory')) {
        return List<Map<String, dynamic>>.from(_cache['messageHistory']);
      }

      final dir = await _directory;
      final file = File('${dir.path}/$_messageHistoryFile');

      if (!await file.exists()) {
        return [];
      }

      final content = await file.readAsString();
      final data = json.decode(content);

      final messages = List<Map<String, dynamic>>.from(data['messages'] ?? []);
      _cache['messageHistory'] = messages;

      return messages;
    } catch (e) {
      developer.log('Error loading message history: $e');
      return [];
    }
  }

  /// Clear all stored data (factory reset)
  Future<void> clearAllData() async {
    try {
      final dir = await _directory;

      // Delete all storage files
      final files = [
        _macToNameFile,
        _managedDevicesFile,
        _blockedDevicesFile,
        _sessionDataFile,
        _userPreferencesFile,
        _messageHistoryFile,
      ];

      for (final filename in files) {
        final file = File('${dir.path}/$filename');
        if (await file.exists()) {
          await file.delete();
        }
      }

      // Clear cache
      _cache.clear();

      developer.log('Cleared all stored data');
    } catch (e) {
      developer.log('Error clearing data: $e');
    }
  }

  /// Get storage statistics
  Future<Map<String, dynamic>> getStorageStatistics() async {
    try {
      final dir = await _directory;
      final files = [
        _macToNameFile,
        _managedDevicesFile,
        _blockedDevicesFile,
        _sessionDataFile,
        _userPreferencesFile,
        _messageHistoryFile,
      ];

      int totalSize = 0;
      final fileSizes = <String, int>{};

      for (final filename in files) {
        final file = File('${dir.path}/$filename');
        if (await file.exists()) {
          final size = await file.length();
          fileSizes[filename] = size;
          totalSize += size;
        } else {
          fileSizes[filename] = 0;
        }
      }

      return {
        'totalSize': totalSize,
        'totalSizeFormatted': _formatFileSize(totalSize),
        'fileSizes': fileSizes,
        'directory': dir.path,
        'cacheCount': _cache.length,
      };
    } catch (e) {
      developer.log('Error getting storage statistics: $e');
      return {
        'totalSize': 0,
        'totalSizeFormatted': '0 B',
        'fileSizes': {},
        'directory': 'Unknown',
        'cacheCount': 0,
      };
    }
  }

  /// Format file size in human readable format
  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  /// Export all data for backup
  Future<Map<String, dynamic>> exportAllData() async {
    try {
      final exportData = {
        'macToNameMapping': await getMacToNameMapping(),
        'managedDevices': await getManagedDevices(),
        'blockedDevices': await getBlockedDevices(),
        'sessionData': await getSessionData(),
        'userPreferences': await getUserPreferences(),
        'messageHistory': await getMessageHistory(),
        'exportDate': DateTime.now().toIso8601String(),
        'version': '2.0.0',
        'appName': 'NodeLink 2',
      };

      developer.log('Exported all data successfully');
      return exportData;
    } catch (e) {
      developer.log('Error exporting data: $e');
      return {};
    }
  }

  /// Import all data from backup
  Future<void> importAllData(Map<String, dynamic> importData) async {
    try {
      // Validate import data
      if (importData['version'] == null ||
          importData['appName'] != 'NodeLink 2') {
        throw Exception('Invalid import data format');
      }

      // Import each data type
      if (importData['macToNameMapping'] != null) {
        await saveMacToNameMapping(
          Map<String, String>.from(importData['macToNameMapping']),
        );
      }

      if (importData['managedDevices'] != null) {
        await saveManagedDevices(
          List<Map<String, dynamic>>.from(importData['managedDevices']),
        );
      }

      if (importData['blockedDevices'] != null) {
        await saveBlockedDevices(
          List<String>.from(importData['blockedDevices']),
        );
      }

      if (importData['sessionData'] != null) {
        await saveSessionData(
          Map<String, dynamic>.from(importData['sessionData']),
        );
      }

      if (importData['userPreferences'] != null) {
        await saveUserPreferences(
          Map<String, dynamic>.from(importData['userPreferences']),
        );
      }

      if (importData['messageHistory'] != null) {
        await saveMessageHistory(
          List<Map<String, dynamic>>.from(importData['messageHistory']),
        );
      }

      developer.log('Imported all data successfully');
    } catch (e) {
      developer.log('Error importing data: $e');
      rethrow;
    }
  }

  /// Clear cache
  void clearCache() {
    _cache.clear();
    developer.log('Cleared storage cache');
  }

  /// Check if storage is healthy
  Future<bool> isStorageHealthy() async {
    try {
      final dir = await _directory;

      // Check if directory is accessible
      if (!await dir.exists()) {
        return false;
      }

      // Try to create a test file
      final testFile = File('${dir.path}/test_write.tmp');
      await testFile.writeAsString('test');

      if (await testFile.exists()) {
        await testFile.delete();
        return true;
      }

      return false;
    } catch (e) {
      developer.log('Storage health check failed: $e');
      return false;
    }
  }

  /// Get cache statistics
  Map<String, dynamic> getCacheStatistics() {
    return {
      'cacheSize': _cache.length,
      'cachedKeys': _cache.keys.toList(),
      'memoryUsage': _estimateCacheSize(),
    };
  }

  /// Estimate cache memory usage (rough estimation)
  String _estimateCacheSize() {
    try {
      final jsonString = json.encode(_cache);
      final bytes = utf8.encode(jsonString).length;
      return _formatFileSize(bytes);
    } catch (e) {
      return 'Unknown';
    }
  }

  /// Dispose and cleanup
  void dispose() {
    _cache.clear();
    developer.log('StorageHelper disposed');
  }
}

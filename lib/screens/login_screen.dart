// screens/login_screen.dart
import 'package:flutter/material.dart';
import '../services/node_manager.dart';
import 'admin_dashboard.dart';
import 'client_dashboard.dart';

/// Login screen for NodeLink 2 with role selection and premium UI
/// Allows users to login as Admin (with password) or Client (with display name)
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  // Hardcoded admin credentials (in production, use secure storage)
  static const String _adminPassword = 'nodelink2024';

  // Controllers for input fields
  final _adminPasswordController = TextEditingController();
  final _clientNameController = TextEditingController();

  // UI State
  bool _isAdminLogin = false;
  bool _isLoading = false;
  String? _errorMessage;
  bool _obscurePassword = true;

  // Animation controller for smooth transitions
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeInOut,
      ),
    );

    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _adminPasswordController.dispose();
    _clientNameController.dispose();
    super.dispose();
  }

  /// Handles admin login with password verification
  Future<void> _handleAdminLogin() async {
    final password = _adminPasswordController.text.trim();

    if (password.isEmpty) {
      _setError('Please enter admin password');
      return;
    }

    if (password != _adminPassword) {
      _setError('Invalid admin password');
      return;
    }

    _setLoading(true);

    try {
      // Initialize NodeManager as admin
      await NodeManager.instance.init('Administrator', true);

      // Simulate network delay for premium feel
      await Future.delayed(const Duration(milliseconds: 1500));

      if (!mounted) return;

      // Navigate to admin dashboard
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              AdminDashboard(currentNode: NodeManager.instance.currentNode!),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 600),
        ),
      );
    } catch (e) {
      _setError('Network initialization failed: ${e.toString()}');
    }
  }

  /// Handles client login with display name
  Future<void> _handleClientLogin() async {
    final displayName = _clientNameController.text.trim();

    if (displayName.isEmpty) {
      _setError('Please enter your display name');
      return;
    }

    if (displayName.length < 2) {
      _setError('Display name must be at least 2 characters');
      return;
    }

    _setLoading(true);

    try {
      // Initialize NodeManager as client
      await NodeManager.instance.init(displayName, false);

      // Simulate network connection delay
      await Future.delayed(const Duration(milliseconds: 1500));

      if (!mounted) return;

      // Navigate to client dashboard
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              ClientDashboard(currentNode: NodeManager.instance.currentNode!),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 600),
        ),
      );
    } catch (e) {
      _setError('Network connection failed: ${e.toString()}');
    }
  }

  void _setLoading(bool loading) {
    if (mounted) {
      setState(() {
        _isLoading = loading;
        if (loading) _errorMessage = null;
      });
    }
  }

  void _setError(String error) {
    if (mounted) {
      setState(() {
        _errorMessage = error;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [theme.colorScheme.surface, theme.colorScheme.surface],
          ),
        ),
        child: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: SlideTransition(
              position: _slideAnimation,
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Logo and title
                      _buildHeader(theme),
                      const SizedBox(height: 48),

                      // Role selection cards
                      _buildRoleSelection(theme),
                      const SizedBox(height: 32),

                      // Input form
                      _buildInputForm(theme),
                      const SizedBox(height: 24),

                      // Error message
                      if (_errorMessage != null) _buildErrorMessage(theme),
                      const SizedBox(height: 24),

                      // Login button
                      _buildLoginButton(theme),
                      const SizedBox(height: 32),

                      // Footer
                      _buildFooter(theme),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(ThemeData theme) {
    return Column(
      children: [
        Container(
          width: 120,
          height: 120,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                theme.colorScheme.primary,
                theme.colorScheme.primary.withValues(alpha: 0.8),
              ],
            ),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: theme.colorScheme.primary.withValues(alpha: 0.3),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Icon(
            Icons.hub_outlined,
            size: 60,
            color: theme.colorScheme.onPrimary,
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'NodeLink 2',
          style: theme.textTheme.displayMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Premium LAN Communication',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.textTheme.bodyMedium?.color,
          ),
        ),
      ],
    );
  }

  Widget _buildRoleSelection(ThemeData theme) {
    return Row(
      children: [
        Expanded(
          child: _buildRoleCard(
            theme: theme,
            title: 'Admin',
            subtitle: 'Full control & management',
            icon: Icons.admin_panel_settings,
            isSelected: _isAdminLogin,
            onTap: () => setState(() => _isAdminLogin = true),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _buildRoleCard(
            theme: theme,
            title: 'Client',
            subtitle: 'Join the network',
            icon: Icons.person,
            isSelected: !_isAdminLogin,
            onTap: () => setState(() => _isAdminLogin = false),
          ),
        ),
      ],
    );
  }

  Widget _buildRoleCard({
    required ThemeData theme,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.primary.withValues(alpha: 0.1)
              : theme.colorScheme.surface,
          border: Border.all(
            color: isSelected
                ? theme.colorScheme.primary
                : theme.colorScheme.primary.withValues(alpha: 0.3),
            width: isSelected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 32,
              color: isSelected
                  ? theme.colorScheme.primary
                  : theme.textTheme.bodyMedium?.color,
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: isSelected
                    ? theme.colorScheme.primary
                    : theme.textTheme.bodyLarge?.color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.textTheme.bodyMedium?.color,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputForm(ThemeData theme) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: _isAdminLogin ? _buildAdminForm(theme) : _buildClientForm(theme),
    );
  }

  Widget _buildAdminForm(ThemeData theme) {
    return Column(
      key: const ValueKey('admin'),
      children: [
        TextFormField(
          controller: _adminPasswordController,
          obscureText: _obscurePassword,
          decoration: InputDecoration(
            labelText: 'Admin Password',
            hintText: 'Enter admin password',
            prefixIcon: const Icon(Icons.lock),
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword ? Icons.visibility : Icons.visibility_off,
              ),
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
          onFieldSubmitted: (_) => _handleAdminLogin(),
        ),
      ],
    );
  }

  Widget _buildClientForm(ThemeData theme) {
    return Column(
      key: const ValueKey('client'),
      children: [
        TextFormField(
          controller: _clientNameController,
          decoration: const InputDecoration(
            labelText: 'Display Name',
            hintText: 'Enter your display name',
            prefixIcon: Icon(Icons.person),
          ),
          onFieldSubmitted: (_) => _handleClientLogin(),
        ),
      ],
    );
  }

  Widget _buildErrorMessage(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.error.withValues(alpha: 0.1),
        border: Border.all(
          color: theme.colorScheme.error.withValues(alpha: 0.3),
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: theme.colorScheme.error, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _errorMessage!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginButton(ThemeData theme) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _isLoading
            ? null
            : (_isAdminLogin ? _handleAdminLogin : _handleClientLogin),
        child: _isLoading
            ? SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    theme.colorScheme.onPrimary,
                  ),
                ),
              )
            : Text(
                _isAdminLogin ? 'Login as Admin' : 'Join as Client',
                style: const TextStyle(fontSize: 18),
              ),
      ),
    );
  }

  Widget _buildFooter(ThemeData theme) {
    return Column(
      children: [
        Text(
          'Secure LAN Communication',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'NodeLink 2 • Premium Edition',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.primary.withValues(alpha: 0.8),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

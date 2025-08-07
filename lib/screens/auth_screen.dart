import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../providers/app_provider.dart';

class AuthScreen extends StatefulWidget {
  final AppProvider appProvider;
  final VoidCallback onAuthComplete;

  const AuthScreen({
    super.key,
    required this.appProvider,
    required this.onAuthComplete,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isAuthenticatingGmail = false;
  bool _isAuthenticatingSlack = false;
  String? _errorMessage;
  final TextEditingController _codeController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initializeStoredTokens();
  }

  Future<void> _initializeStoredTokens() async {
    try {
      await widget.appProvider.mcpManager.initializeWithStoredTokens();
      setState(() {});
    } catch (e) {
      debugPrint('Error initializing stored tokens: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const SizedBox(height: 40),
              
              // Header
              Text(
                'Connect Your Accounts',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade800,
                ),
              )
                  .animate()
                  .fadeIn(duration: 600.ms)
                  .slideY(begin: -0.3, end: 0),
              
              const SizedBox(height: 16),
              
              Text(
                'Connect Gmail and Slack to enable voice commands for your emails and messages.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Colors.grey.shade600,
                  height: 1.5,
                ),
              )
                  .animate()
                  .fadeIn(duration: 600.ms, delay: 200.ms)
                  .slideY(begin: 0.3, end: 0),
              
              const SizedBox(height: 60),
              
              // Gmail Authentication
              _buildAuthCard(
                title: 'Gmail',
                subtitle: _getGmailSubtitle(),
                icon: Icons.email,
                color: Colors.red,
                isAuthenticated: widget.appProvider.mcpManager.isServerAuthenticated('Gmail'),
                isLoading: _isAuthenticatingGmail,
                onTap: _authenticateGmail,
                onDisconnect: () => _disconnectService('Gmail'),
              )
                  .animate()
                  .fadeIn(duration: 600.ms, delay: 400.ms)
                  .slideX(begin: -0.3, end: 0),
              
              const SizedBox(height: 20),
              
              // Slack Authentication
              _buildAuthCard(
                title: 'Slack',
                subtitle: _getSlackSubtitle(),
                icon: Icons.chat,
                color: Colors.purple,
                isAuthenticated: widget.appProvider.mcpManager.isServerAuthenticated('Slack'),
                isLoading: _isAuthenticatingSlack,
                onTap: _authenticateSlack,
                onDisconnect: () => _disconnectService('Slack'),
              )
                  .animate()
                  .fadeIn(duration: 600.ms, delay: 600.ms)
                  .slideX(begin: 0.3, end: 0),
              
              const Spacer(),
              
              // Error message
              if (_errorMessage != null)
                Container(
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error, color: Colors.red.shade600),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: TextStyle(color: Colors.red.shade700),
                        ),
                      ),
                      IconButton(
                        onPressed: () => setState(() => _errorMessage = null),
                        icon: Icon(Icons.close, color: Colors.red.shade600),
                      ),
                    ],
                  ),
                )
                    .animate()
                    .fadeIn(duration: 300.ms)
                    .shake(hz: 4, duration: 500.ms),
              
              // Continue button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _canContinue() ? widget.onAuthComplete : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    _canContinue() ? 'Continue to Voice Assistant' : 'Connect at least one service',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              )
                  .animate()
                  .fadeIn(duration: 600.ms, delay: 800.ms)
                  .slideY(begin: 0.3, end: 0),
              
              const SizedBox(height: 20),
              
              TextButton(
                onPressed: widget.onAuthComplete,
                child: Text(
                  'Skip for now (limited functionality)',
                  style: TextStyle(color: Colors.grey.shade600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAuthCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required bool isAuthenticated,
    required bool isLoading,
    required VoidCallback onTap,
    required VoidCallback onDisconnect,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isAuthenticated ? null : onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    color: color,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isLoading)
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else if (isAuthenticated)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle,
                              color: Colors.green.shade600,
                              size: 16,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Connected',
                              style: TextStyle(
                                color: Colors.green.shade700,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: onDisconnect,
                        icon: Icon(
                          Icons.logout,
                          color: Colors.grey.shade600,
                          size: 20,
                        ),
                        tooltip: 'Disconnect',
                      ),
                    ],
                  )
                else
                  Icon(
                    Icons.arrow_forward_ios,
                    color: Colors.grey.shade400,
                    size: 16,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _getGmailSubtitle() {
    if (widget.appProvider.mcpManager.isServerAuthenticated('Gmail')) {
      return 'Connected to Gmail';
    }
    return 'Access your emails with voice commands';
  }

  String _getSlackSubtitle() {
    if (widget.appProvider.mcpManager.isServerAuthenticated('Slack')) {
      return 'Connected to Slack';
    }
    return 'Manage your team messages with voice';
  }

  bool _canContinue() {
    return widget.appProvider.mcpManager.isServerAuthenticated('Gmail') ||
           widget.appProvider.mcpManager.isServerAuthenticated('Slack');
  }

  Future<void> _authenticateGmail() async {
    setState(() {
      _isAuthenticatingGmail = true;
      _errorMessage = null;
    });

    try {
      await widget.appProvider.mcpManager.authenticateGmail();
      
      setState(() {
        _isAuthenticatingGmail = false;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gmail connected successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isAuthenticatingGmail = false;
        _errorMessage = 'Failed to connect Gmail: ${e.toString()}';
      });
    }
  }

  Future<void> _authenticateSlack() async {
    setState(() {
      _isAuthenticatingSlack = true;
      _errorMessage = null;
    });

    try {
      await widget.appProvider.mcpManager.authenticateSlack();
      
      setState(() {
        _isAuthenticatingSlack = false;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Slack connected successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isAuthenticatingSlack = false;
      });
      
      // Only show manual code dialog for web
      if (kIsWeb && e.toString().contains('copy the authorization code')) {
        _showSlackCodeDialog();
      } else {
        setState(() {
          if (e.toString().contains('Slack app is not installed')) {
            _errorMessage = 'Please install the Slack mobile app to authenticate with Slack.';
          } else if (e.toString().contains('credentials not configured')) {
            _errorMessage = 'Slack OAuth requires app configuration. Please set up your Slack app credentials in the .env file.';
          } else {
            _errorMessage = 'Failed to connect Slack: ${e.toString()}';
          }
        });
      }
    }
  }

  void _showSlackCodeDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Complete Slack Authentication'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'After completing authentication in your browser:',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            const Text(
              '1. Look at the URL in your browser\n'
              '2. Find the "code=" parameter\n'
              '3. Copy everything after "code=" and before "&"\n'
              '4. Paste it below',
              style: TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _codeController,
              decoration: const InputDecoration(
                labelText: 'Authorization Code',
                hintText: 'Paste the code from the URL here',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              setState(() {
                _isAuthenticatingSlack = false;
              });
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final code = _codeController.text.trim();
              
              if (code.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please enter the authorization code'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }
              
              Navigator.of(context).pop();
              await _completeSlackAuth(code);
            },
            child: const Text('Complete Authentication'),
          ),
        ],
      ),
    );
  }

  Future<void> _completeSlackAuth(String code) async {
    setState(() {
      _isAuthenticatingSlack = true;
      _errorMessage = null;
    });

    try {
      await widget.appProvider.mcpManager.completeSlackAuth(code);
      
      setState(() {
        _isAuthenticatingSlack = false;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Slack connected successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isAuthenticatingSlack = false;
        _errorMessage = 'Failed to complete Slack authentication: ${e.toString()}';
      });
    }
  }

  Future<void> _disconnectService(String serviceName) async {
    try {
      await widget.appProvider.mcpManager.disconnectServer(serviceName);
      setState(() {});
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$serviceName disconnected successfully'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to disconnect $serviceName: ${e.toString()}';
      });
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }
}

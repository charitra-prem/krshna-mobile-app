import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/oauth_models.dart';

class SlackMobileAuth {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const MethodChannel _channel = MethodChannel('slack_auth');
  
  // Slack OAuth configuration
  static String get _slackClientId => dotenv.env['SLACK_CLIENT_ID'] ?? '';
  static String get _slackClientSecret => dotenv.env['SLACK_CLIENT_SECRET'] ?? '';
  
  // Custom URL scheme for mobile deep linking
  static const String _customScheme = 'krishnavoice';
  static const String _redirectUri = '$_customScheme://slack/callback';
  
  // Slack scopes
  static const List<String> _slackUserScopes = [
    'channels:read',
    'channels:history',
    'users:read',
    'users:read.email',
  ];

  /// Authenticate with Slack using mobile-optimized flow
  static Future<SlackTokens> authenticate() async {
    if (kIsWeb) {
      throw Exception('Mobile Slack auth not supported on web. Use web auth flow instead.');
    }

    if (_slackClientId.isEmpty || _slackClientSecret.isEmpty) {
      throw Exception('Slack OAuth credentials not configured. Please set SLACK_CLIENT_ID and SLACK_CLIENT_SECRET in your .env file.');
    }

    try {
      // Generate state for security
      final state = _generateRandomString(32);
      await _storage.write(key: 'slack_state', value: state);

      // Create OAuth URL that will open in Slack mobile app
      final authUrl = Uri.https('slack.com', '/oauth/v2/authorize', {
        'client_id': _slackClientId,
        'scope': _slackUserScopes.join(' '),
        'redirect_uri': _redirectUri,
        'state': state,
        'response_type': 'code',
        'user_scope': _slackUserScopes.join(' '),
      });

      debugPrint('Opening Slack OAuth URL: $authUrl');

      // Launch OAuth URL - this will open Slack app on mobile
      final launched = await launchUrl(
        authUrl,
        mode: LaunchMode.externalApplication,
      );

      if (!launched) {
        throw Exception('Could not launch Slack authentication. Make sure Slack app is installed.');
      }

      // Wait for the callback via deep link
      return await _waitForCallback();
    } catch (e) {
      debugPrint('Slack mobile authentication error: $e');
      rethrow;
    }
  }

  /// Wait for OAuth callback via deep link
  static Future<SlackTokens> _waitForCallback() async {
    final completer = Completer<SlackTokens>();
    
    // Set up method channel listener for deep link callbacks
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onSlackCallback') {
        final String url = call.arguments['url'];
        debugPrint('Received Slack callback: $url');
        
        try {
          final tokens = await _handleCallback(url);
          completer.complete(tokens);
        } catch (e) {
          completer.completeError(e);
        }
      }
    });

    // Set timeout for OAuth flow
    Timer(const Duration(minutes: 5), () {
      if (!completer.isCompleted) {
        completer.completeError(Exception('Slack authentication timeout. Please try again.'));
      }
    });

    return completer.future;
  }

  /// Handle OAuth callback from deep link
  static Future<SlackTokens> _handleCallback(String callbackUrl) async {
    try {
      final uri = Uri.parse(callbackUrl);
      final code = uri.queryParameters['code'];
      final state = uri.queryParameters['state'];
      final error = uri.queryParameters['error'];

      if (error != null) {
        throw Exception('Slack OAuth error: $error');
      }

      if (code == null) {
        throw Exception('No authorization code received from Slack');
      }

      // Verify state parameter
      final storedState = await _storage.read(key: 'slack_state');
      if (state != storedState) {
        throw Exception('Invalid state parameter - possible CSRF attack');
      }

      // Exchange code for tokens
      return await _exchangeCodeForTokens(code);
    } catch (e) {
      debugPrint('Error handling Slack callback: $e');
      rethrow;
    }
  }

  /// Exchange authorization code for access tokens
  static Future<SlackTokens> _exchangeCodeForTokens(String code) async {
    try {
      final response = await http.post(
        Uri.parse('https://slack.com/api/oauth.v2.access'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'client_id': _slackClientId,
          'client_secret': _slackClientSecret,
          'code': code,
          'redirect_uri': _redirectUri,
        },
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to exchange Slack code: ${response.statusCode} ${response.body}');
      }

      final data = jsonDecode(response.body);
      
      if (!data['ok']) {
        throw Exception('Slack OAuth error: ${data['error']}');
      }

      final tokens = SlackTokens(
        accessToken: data['authed_user']['access_token'],
        tokenType: data['token_type'] ?? 'bearer',
        scope: data['authed_user']['scope'] ?? '',
        userId: data['authed_user']['id'],
        teamId: data['team']['id'],
        teamName: data['team']['name'],
      );

      // Store tokens securely
      await _storeTokens(tokens);
      
      // Clean up temporary storage
      await _storage.delete(key: 'slack_state');

      debugPrint('Slack mobile authentication successful for team: ${tokens.teamName}');
      return tokens;
    } catch (e) {
      debugPrint('Error exchanging Slack code: $e');
      rethrow;
    }
  }

  /// Store Slack tokens securely
  static Future<void> _storeTokens(SlackTokens tokens) async {
    try {
      final tokensJson = jsonEncode({
        'access_token': tokens.accessToken,
        'token_type': tokens.tokenType,
        'scope': tokens.scope,
        'user_id': tokens.userId,
        'team_id': tokens.teamId,
        'team_name': tokens.teamName,
        'stored_at': DateTime.now().toIso8601String(),
      });
      
      await _storage.write(key: 'slack_tokens', value: tokensJson);
      debugPrint('Slack tokens stored securely');
    } catch (e) {
      debugPrint('Error storing Slack tokens: $e');
      rethrow;
    }
  }

  /// Get stored Slack tokens
  static Future<SlackTokens?> getStoredTokens() async {
    try {
      final tokensJson = await _storage.read(key: 'slack_tokens');
      if (tokensJson == null) return null;

      final data = jsonDecode(tokensJson);
      return SlackTokens(
        accessToken: data['access_token'],
        tokenType: data['token_type'],
        scope: data['scope'],
        userId: data['user_id'],
        teamId: data['team_id'],
        teamName: data['team_name'],
      );
    } catch (e) {
      debugPrint('Error getting stored Slack tokens: $e');
      return null;
    }
  }

  /// Sign out and clear stored tokens
  static Future<void> signOut() async {
    try {
      await _storage.delete(key: 'slack_tokens');
      await _storage.delete(key: 'slack_state');
      debugPrint('Slack sign out successful');
    } catch (e) {
      debugPrint('Slack sign out error: $e');
    }
  }

  /// Generate random string for state parameter
  static String _generateRandomString(int length) {
    const chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = DateTime.now().millisecondsSinceEpoch;
    return List.generate(length, (index) => chars[random % chars.length]).join();
  }

  /// Check if Slack app is installed (Android/iOS specific)
  static Future<bool> isSlackAppInstalled() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        return await canLaunchUrl(Uri.parse('slack://'));
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        return await canLaunchUrl(Uri.parse('slack://'));
      }
      return false;
    } catch (e) {
      debugPrint('Error checking Slack app installation: $e');
      return false;
    }
  }

  /// Fallback authentication for when Slack app is not installed
  static Future<SlackTokens> authenticateWithWebFallback() async {
    // This would open a web browser as fallback
    // Implementation similar to the existing web flow
    throw UnimplementedError('Web fallback not implemented yet');
  }
}

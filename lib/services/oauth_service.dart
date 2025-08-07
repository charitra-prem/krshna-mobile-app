import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/oauth_models.dart';

class OAuthService {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  
  // Note: Gmail authentication is now handled directly by Gmail MCP server using Google Sign-In SDK
  // This avoids OAuth configuration issues and storage relay URI errors
  
  // Slack OAuth configuration from environment variables
  static String get _slackClientId => dotenv.env['SLACK_CLIENT_ID'] ?? '';
  static String get _slackClientSecret => dotenv.env['SLACK_CLIENT_SECRET'] ?? '';
  static String get _slackWebRedirectUri => dotenv.env['SLACK_WEB_REDIRECT_URI'] ?? '';
  
  static const List<String> _slackUserScopes = [
    'channels:read',
    'channels:history',
    'users:read',
    'users:read.email',
  ];

  // Slack Authentication for Web
  Future<SlackTokens> authenticateSlack() async {
    if (!kIsWeb) {
      throw Exception('Web Slack authentication not supported on mobile. Use mobile auth flow instead.');
    }

    if (_slackClientId.isEmpty || _slackClientSecret.isEmpty) {
      throw SlackOAuthPendingException('Slack OAuth credentials not configured. Please set SLACK_CLIENT_ID and SLACK_CLIENT_SECRET in your .env file.');
    }

    try {
      // Generate state for security
      final state = _generateRandomString(32);
      await _storage.write(key: 'slack_state', value: state);

      // Create OAuth URL
      final authUrl = Uri.https('slack.com', '/oauth/v2/authorize', {
        'client_id': _slackClientId,
        'scope': _slackUserScopes.join(' '),
        'redirect_uri': _slackWebRedirectUri,
        'state': state,
        'response_type': 'code',
        'user_scope': _slackUserScopes.join(' '),
      });

      debugPrint('Opening Slack OAuth URL: $authUrl');

      // Launch OAuth URL
      final launched = await launchUrl(authUrl, mode: LaunchMode.externalApplication);
      if (!launched) {
        throw Exception('Could not launch Slack authentication URL');
      }

      // For web, we need manual code entry since we can't intercept the redirect
      throw SlackOAuthPendingException(
        'Please complete the Slack authentication in your browser, then copy the authorization code from the redirect URL and paste it in the dialog.'
      );
    } catch (e) {
      debugPrint('Slack authentication error: $e');
      rethrow;
    }
  }

  // Complete Slack authentication with authorization code (Web only)
  Future<SlackTokens> authenticateSlackWithCode(String authorizationCode, String state) async {
    try {
      // Verify state parameter
      final storedState = await _storage.read(key: 'slack_state');
      if (state != storedState) {
        throw Exception('Invalid state parameter - possible CSRF attack');
      }

      // Exchange code for tokens
      final response = await http.post(
        Uri.parse(kIsWeb ? '/api/slack/oauth.v2.access' : 'https://slack.com/api/oauth.v2.access'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'client_id': _slackClientId,
          'client_secret': _slackClientSecret,
          'code': authorizationCode,
          'redirect_uri': _slackWebRedirectUri,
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
      await _storeSlackTokens(tokens);
      
      // Clean up temporary storage
      await _storage.delete(key: 'slack_state');

      debugPrint('Slack authentication successful for team: ${tokens.teamName}');
      return tokens;
    } catch (e) {
      debugPrint('Slack code exchange error: $e');
      rethrow;
    }
  }

  // Get stored Slack tokens
  Future<SlackTokens?> getStoredSlackTokens() async {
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

  // Sign out from Slack
  Future<void> signOutSlack() async {
    try {
      await _storage.delete(key: 'slack_tokens');
      await _storage.delete(key: 'slack_state');
      debugPrint('Slack sign out successful');
    } catch (e) {
      debugPrint('Slack sign out error: $e');
    }
  }

  // Private helper methods
  Future<void> _storeSlackTokens(SlackTokens tokens) async {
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
  }

  String _generateRandomString(int length) {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final random = Random.secure();
    return List.generate(length, (index) => chars[random.nextInt(chars.length)]).join();
  }
}

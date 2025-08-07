import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:crypto/crypto.dart';
import 'package:google_sign_in/google_sign_in.dart';

class OAuthService {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  
  // Gmail OAuth configuration from environment variables
  static List<String> get _gmailScopes => [
    'https://www.googleapis.com/auth/gmail.readonly',
    'https://www.googleapis.com/auth/gmail.send',
    'https://www.googleapis.com/auth/gmail.modify',
    'https://www.googleapis.com/auth/gmail.labels',
  ];

  // Slack OAuth configuration from environment variables
  static String get _slackClientId => dotenv.env['SLACK_CLIENT_ID'] ?? '';
  static String get _slackClientSecret => dotenv.env['SLACK_CLIENT_SECRET'] ?? '';
  static String get _slackRedirectUri => kIsWeb 
      ? (dotenv.env['SLACK_WEB_REDIRECT_URI'] ?? 'https://6c0c18d058f9.ngrok-free.app/slack-callback.html')
      : (dotenv.env['SLACK_REDIRECT_URI'] ?? 'com.example.krshnaMobileApp://oauth/slack');

  // Slack OAuth scopes for user token - using only the scopes that were working
  static List<String> get _slackUserScopes => [
    'channels:read',
    'channels:history',
    'users:read',
    'users:read.email',
  ];

  late final GoogleSignIn _googleSignIn;

  OAuthService() {
    _googleSignIn = GoogleSignIn(
      scopes: _gmailScopes,
      // For web, specify the client ID directly
      clientId: kIsWeb ? dotenv.env['GOOGLE_WEB_CLIENT_ID'] : null,
    );
  }

  // Gmail Authentication using Google Sign-In
  Future<GmailTokens> authenticateGmail() async {
    try {
      // Sign out first to ensure fresh authentication
      await _googleSignIn.signOut();
      
      final GoogleSignInAccount? account = await _googleSignIn.signIn();
      if (account == null) {
        throw Exception('Gmail sign-in was cancelled by user');
      }

      final GoogleSignInAuthentication authentication = await account.authentication;
      
      if (authentication.accessToken == null) {
        throw Exception('Failed to get Gmail access token');
      }

      final tokens = GmailTokens(
        accessToken: authentication.accessToken!,
        refreshToken: authentication.idToken,
        expiresIn: 3600, // Google tokens typically expire in 1 hour
        tokenType: 'Bearer',
        userEmail: account.email,
        userName: account.displayName ?? account.email,
      );

      // Store tokens securely
      await _storeGmailTokens(tokens);
      
      return tokens;
    } catch (e) {
      debugPrint('Gmail authentication error: $e');
      rethrow;
    }
  }

  // Slack Authentication using OAuth 2.0 with web-compatible approach
  Future<SlackTokens> authenticateSlack() async {
    try {
      if (_slackClientId.isEmpty || _slackClientSecret.isEmpty) {
        throw Exception('Slack OAuth credentials not configured. Please set SLACK_CLIENT_ID and SLACK_CLIENT_SECRET in your .env file.');
      }

      final state = _generateRandomString(32);
      
      // Store state for later verification
      await _storage.write(key: 'slack_state', value: state);

      if (kIsWeb) {
        // For web, use a popup window approach
        return await _handleWebSlackAuthWithPopup(state);
      } else {
        // For mobile, use deep linking
        final authUrl = Uri.https('slack.com', '/oauth/v2/authorize', {
          'client_id': _slackClientId,
          'scope': _slackUserScopes.join(' '),
          'redirect_uri': _slackRedirectUri,
          'state': state,
          'response_type': 'code',
          'user_scope': _slackUserScopes.join(' '),
        });

        if (!await launchUrl(authUrl, mode: LaunchMode.externalApplication)) {
          throw Exception('Could not launch Slack authentication URL');
        }
        
        throw SlackOAuthPendingException(
          'Please complete Slack authentication and then call handleSlackCallback with the callback URL'
        );
      }
      
    } catch (e) {
      if (e is SlackOAuthPendingException) {
        rethrow;
      }
      debugPrint('Slack authentication error: $e');
      rethrow;
    }
  }

  // Web-specific Slack OAuth using popup and postMessage
  Future<SlackTokens> _handleWebSlackAuthWithPopup(String state) async {
    // Use the configured redirect URI
    final callbackUrl = _slackRedirectUri;
    
    final authUrl = Uri.https('slack.com', '/oauth/v2/authorize', {
      'client_id': _slackClientId,
      'scope': _slackUserScopes.join(' '),
      'redirect_uri': callbackUrl,
      'state': state,
      'response_type': 'code',
      'user_scope': _slackUserScopes.join(' '),
    });

    // For web, launch the OAuth URL
    if (!await launchUrl(authUrl, mode: LaunchMode.externalApplication)) {
      throw Exception('Could not launch Slack authentication URL');
    }

    // Throw exception to trigger manual code entry
    throw SlackOAuthPendingException(
      'Please complete Slack authentication in the browser and copy the authorization code from the URL'
    );
  }

  // Alternative method: authenticate with authorization code directly
  Future<SlackTokens> authenticateSlackWithCode(String authorizationCode, String state) async {
    try {
      // Verify state parameter
      final storedState = await _storage.read(key: 'slack_state');
      if (state != storedState) {
        throw Exception('Invalid state parameter');
      }

      // Exchange code for tokens - use the same redirect URI that was used for auth
      final redirectUri = _slackRedirectUri;
      
      final response = await http.post(
        Uri.parse(kIsWeb ? '/api/slack/oauth.v2.access' : 'https://slack.com/api/oauth.v2.access'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'client_id': _slackClientId,
          'client_secret': _slackClientSecret,
          'code': authorizationCode,
          'redirect_uri': redirectUri,
        },
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to exchange Slack code: ${response.body}');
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

      return tokens;
    } catch (e) {
      debugPrint('Slack code exchange error: $e');
      rethrow;
    }
  }

  // Handle Slack OAuth callback (call this from your deep link handler)
  Future<SlackTokens> handleSlackCallback(String callbackUrl) async {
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
        throw Exception('Invalid state parameter');
      }

      // Get stored code verifier
      final codeVerifier = await _storage.read(key: 'slack_code_verifier');
      if (codeVerifier == null) {
        throw Exception('Code verifier not found');
      }

      // Exchange code for tokens
      final response = await http.post(
        Uri.parse('https://slack.com/api/oauth.v2.access'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'client_id': _slackClientId,
          'client_secret': _slackClientSecret,
          'code': code,
          'redirect_uri': _slackRedirectUri,
          'code_verifier': codeVerifier,
        },
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to exchange Slack code: ${response.body}');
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
      await _storage.delete(key: 'slack_code_verifier');
      await _storage.delete(key: 'slack_state');

      return tokens;
    } catch (e) {
      debugPrint('Slack callback handling error: $e');
      rethrow;
    }
  }

  // Refresh Gmail token
  Future<GmailTokens?> refreshGmailToken() async {
    try {
      final GoogleSignInAccount? account = await _googleSignIn.signInSilently();
      if (account == null) {
        return null;
      }

      final GoogleSignInAuthentication authentication = await account.authentication;
      
      if (authentication.accessToken == null) {
        return null;
      }

      final tokens = GmailTokens(
        accessToken: authentication.accessToken!,
        refreshToken: authentication.idToken,
        expiresIn: 3600,
        tokenType: 'Bearer',
        userEmail: account.email,
        userName: account.displayName ?? account.email,
      );

      await _storeGmailTokens(tokens);
      return tokens;
    } catch (e) {
      debugPrint('Gmail token refresh error: $e');
      return null;
    }
  }

  // Get stored Gmail tokens
  Future<GmailTokens?> getStoredGmailTokens() async {
    try {
      final accessToken = await _storage.read(key: 'gmail_access_token');
      final userEmail = await _storage.read(key: 'gmail_user_email');
      final userName = await _storage.read(key: 'gmail_user_name');
      
      if (accessToken == null || userEmail == null) {
        return null;
      }

      return GmailTokens(
        accessToken: accessToken,
        refreshToken: null,
        expiresIn: 3600,
        tokenType: 'Bearer',
        userEmail: userEmail,
        userName: userName ?? userEmail,
      );
    } catch (e) {
      debugPrint('Error getting stored Gmail tokens: $e');
      return null;
    }
  }

  // Get stored Slack tokens
  Future<SlackTokens?> getStoredSlackTokens() async {
    try {
      final accessToken = await _storage.read(key: 'slack_access_token');
      final userId = await _storage.read(key: 'slack_user_id');
      final teamId = await _storage.read(key: 'slack_team_id');
      final teamName = await _storage.read(key: 'slack_team_name');
      final scope = await _storage.read(key: 'slack_scope');
      
      if (accessToken == null || userId == null || teamId == null) {
        return null;
      }

      return SlackTokens(
        accessToken: accessToken,
        tokenType: 'bearer',
        scope: scope ?? '',
        userId: userId,
        teamId: teamId,
        teamName: teamName ?? 'Unknown Team',
      );
    } catch (e) {
      debugPrint('Error getting stored Slack tokens: $e');
      return null;
    }
  }

  // Sign out from Gmail
  Future<void> signOutGmail() async {
    try {
      await _googleSignIn.signOut();
      await _storage.delete(key: 'gmail_access_token');
      await _storage.delete(key: 'gmail_user_email');
      await _storage.delete(key: 'gmail_user_name');
    } catch (e) {
      debugPrint('Gmail sign out error: $e');
    }
  }

  // Sign out from Slack
  Future<void> signOutSlack() async {
    try {
      await _storage.delete(key: 'slack_access_token');
      await _storage.delete(key: 'slack_user_id');
      await _storage.delete(key: 'slack_team_id');
      await _storage.delete(key: 'slack_team_name');
      await _storage.delete(key: 'slack_scope');
    } catch (e) {
      debugPrint('Slack sign out error: $e');
    }
  }

  // Private helper methods
  Future<void> _storeGmailTokens(GmailTokens tokens) async {
    await _storage.write(key: 'gmail_access_token', value: tokens.accessToken);
    await _storage.write(key: 'gmail_user_email', value: tokens.userEmail);
    await _storage.write(key: 'gmail_user_name', value: tokens.userName);
  }

  Future<void> _storeSlackTokens(SlackTokens tokens) async {
    await _storage.write(key: 'slack_access_token', value: tokens.accessToken);
    await _storage.write(key: 'slack_user_id', value: tokens.userId);
    await _storage.write(key: 'slack_team_id', value: tokens.teamId);
    await _storage.write(key: 'slack_team_name', value: tokens.teamName);
    await _storage.write(key: 'slack_scope', value: tokens.scope);
  }

  String _generateRandomString(int length) {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final random = Random.secure();
    return List.generate(length, (index) => chars[random.nextInt(chars.length)]).join();
  }

  String _generateCodeChallenge(String codeVerifier) {
    final bytes = utf8.encode(codeVerifier);
    final digest = sha256.convert(bytes);
    return base64UrlEncode(digest.bytes)
        .replaceAll('=', '')
        .replaceAll('+', '-')
        .replaceAll('/', '_');
  }

  String base64UrlEncode(List<int> bytes) {
    return base64Encode(bytes)
        .replaceAll('+', '-')
        .replaceAll('/', '_')
        .replaceAll('=', '');
  }
}

class SlackOAuthPendingException implements Exception {
  final String message;
  SlackOAuthPendingException(this.message);
  
  @override
  String toString() => message;
}

class GmailTokens {
  final String accessToken;
  final String? refreshToken;
  final int expiresIn;
  final String tokenType;
  final String userEmail;
  final String userName;

  GmailTokens({
    required this.accessToken,
    this.refreshToken,
    required this.expiresIn,
    required this.tokenType,
    required this.userEmail,
    required this.userName,
  });
}

class SlackTokens {
  final String accessToken;
  final String tokenType;
  final String scope;
  final String userId;
  final String teamId;
  final String teamName;

  SlackTokens({
    required this.accessToken,
    required this.tokenType,
    required this.scope,
    required this.userId,
    required this.teamId,
    required this.teamName,
  });
}

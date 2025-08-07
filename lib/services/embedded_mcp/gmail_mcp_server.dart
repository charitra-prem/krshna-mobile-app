import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/gmail/v1.dart' as gmail;
import 'package:http/http.dart' as http;
import '../../models/mcp_models.dart';

class EmbeddedGmailMcpServer {
  // Don't initialize GoogleSignIn statically to avoid auto-launch
  GoogleSignIn? _googleSignIn;
  gmail.GmailApi? _gmailApi;
  String _userEmail = '';
  String _userName = '';
  bool _isAuthenticated = false;

  bool get isAuthenticated => _isAuthenticated;
  String get userEmail => _userEmail;
  String get userName => _userName;

  Future<void> authenticate() async {
    try {
      // Get Google OAuth credentials from environment
      final googleClientId = kIsWeb 
          ? dotenv.env['GOOGLE_WEB_CLIENT_ID'] 
          : dotenv.env['GOOGLE_CLIENT_ID'];
      
      if (googleClientId == null || googleClientId.isEmpty) {
        throw Exception('Google OAuth credentials not configured. Please set GOOGLE_CLIENT_ID and GOOGLE_WEB_CLIENT_ID in your .env file.');
      }

      // Initialize GoogleSignIn only when user explicitly wants to authenticate
      _googleSignIn = GoogleSignIn(
        clientId: kIsWeb ? googleClientId : null, // For web, specify clientId
        scopes: [
          'https://www.googleapis.com/auth/gmail.readonly',
          'https://www.googleapis.com/auth/gmail.modify',
        ],
        // Force account picker to avoid storage relay issues
        forceCodeForRefreshToken: true,
      );

      // Always sign out first to ensure fresh authentication
      await _googleSignIn!.signOut();
      
      // Force user to pick account explicitly
      final account = await _googleSignIn!.signIn();
      
      if (account == null) {
        throw Exception('Google Sign-In was cancelled by user');
      }

      // Get authentication details
      final GoogleSignInAuthentication auth = await account.authentication;
      
      if (auth.accessToken == null) {
        throw Exception('Failed to get access token from Google Sign-In');
      }

      // Create authenticated HTTP client
      final authClient = _GoogleAuthClient(auth.accessToken!);
      
      // Initialize Gmail API
      _gmailApi = gmail.GmailApi(authClient);
      
      // Test the connection and get user profile
      final profile = await _gmailApi!.users.getProfile('me');
      _userEmail = profile.emailAddress ?? account.email;
      _userName = account.displayName ?? _userEmail.split('@').first;
      
      _isAuthenticated = true;
      debugPrint('Gmail authenticated for: $_userEmail');
    } catch (e) {
      _isAuthenticated = false;
      debugPrint('Gmail authentication failed: $e');
      rethrow;
    }
  }

  Future<void> signOut() async {
    try {
      if (_googleSignIn != null) {
        await _googleSignIn!.signOut();
      }
      _gmailApi = null;
      _googleSignIn = null;
      _userEmail = '';
      _userName = '';
      _isAuthenticated = false;
      debugPrint('Gmail signed out successfully');
    } catch (e) {
      debugPrint('Gmail sign out error: $e');
    }
  }

  Future<List<McpTool>> getAvailableTools() async {
    if (!_isAuthenticated) {
      throw Exception('Gmail server not authenticated');
    }

    return [
      McpTool(
        name: 'search_emails',
        description: 'Search for emails in Gmail using a query string',
        inputSchema: {
          'type': 'object',
          'properties': {
            'query': {
              'type': 'string',
              'description': 'Gmail search query (e.g., "from:john", "subject:meeting", "is:unread")'
            },
            'max_results': {
              'type': 'integer',
              'description': 'Maximum number of emails to return (default: 10, max: 50)',
              'default': 10
            }
          },
          'required': ['query']
        },
      ),
      McpTool(
        name: 'get_recent_emails',
        description: 'Get recent emails from inbox',
        inputSchema: {
          'type': 'object',
          'properties': {
            'count': {
              'type': 'integer',
              'description': 'Number of recent emails to fetch (default: 10, max: 50)',
              'default': 10
            }
          },
        },
      ),
      McpTool(
        name: 'get_unread_count',
        description: 'Get the count of unread emails',
        inputSchema: {
          'type': 'object',
          'properties': {},
        },
      ),
      McpTool(
        name: 'get_email_details',
        description: 'Get detailed information about a specific email',
        inputSchema: {
          'type': 'object',
          'properties': {
            'message_id': {
              'type': 'string',
              'description': 'The Gmail message ID'
            }
          },
          'required': ['message_id']
        },
      ),
    ];
  }

  Future<Map<String, dynamic>> executeTool(String toolName, Map<String, dynamic> arguments) async {
    if (!_isAuthenticated || _gmailApi == null) {
      throw Exception('Gmail server not authenticated');
    }

    switch (toolName) {
      case 'search_emails':
        return await _searchEmails(arguments);
      case 'get_recent_emails':
        return await _getRecentEmails(arguments);
      case 'get_unread_count':
        return await _getUnreadCount(arguments);
      case 'get_email_details':
        return await _getEmailDetails(arguments);
      default:
        throw Exception('Unknown tool: $toolName');
    }
  }

  Future<Map<String, dynamic>> _searchEmails(Map<String, dynamic> args) async {
    final query = args['query'] as String;
    final maxResults = (args['max_results'] as int?) ?? 10;
    
    try {
      final response = await _gmailApi!.users.messages.list(
        'me',
        q: query,
        maxResults: maxResults.clamp(1, 50),
      );

      final messages = response.messages ?? [];
      final emailList = <Map<String, dynamic>>[];

      // Get details for each message
      for (final message in messages.take(maxResults)) {
        try {
          final details = await _gmailApi!.users.messages.get(
            'me', 
            message.id!,
            format: 'metadata',
            metadataHeaders: ['From', 'Subject', 'Date'],
          );

          final headers = details.payload?.headers ?? [];
          final from = _getHeader(headers, 'from');
          final subject = _getHeader(headers, 'subject');
          final date = _getHeader(headers, 'date');

          emailList.add({
            'id': message.id,
            'from': from,
            'subject': subject,
            'date': date,
            'snippet': details.snippet ?? '',
            'thread_id': details.threadId,
          });
        } catch (e) {
          debugPrint('Error getting message details: $e');
        }
      }

      return {
        'emails': emailList,
        'total_found': response.resultSizeEstimate ?? 0,
        'query': query,
      };
    } catch (e) {
      throw Exception('Failed to search emails: $e');
    }
  }

  Future<Map<String, dynamic>> _getRecentEmails(Map<String, dynamic> args) async {
    final count = (args['count'] as int?) ?? 10;
    
    try {
      final response = await _gmailApi!.users.messages.list(
        'me',
        labelIds: ['INBOX'],
        maxResults: count.clamp(1, 50),
      );

      final messages = response.messages ?? [];
      final emailList = <Map<String, dynamic>>[];

      for (final message in messages) {
        try {
          final details = await _gmailApi!.users.messages.get(
            'me',
            message.id!,
            format: 'metadata',
            metadataHeaders: ['From', 'Subject', 'Date'],
          );

          final headers = details.payload?.headers ?? [];
          final from = _getHeader(headers, 'from');
          final subject = _getHeader(headers, 'subject');
          final date = _getHeader(headers, 'date');

          emailList.add({
            'id': message.id,
            'from': from,
            'subject': subject,
            'date': date,
            'snippet': details.snippet ?? '',
            'is_unread': details.labelIds?.contains('UNREAD') ?? false,
          });
        } catch (e) {
          debugPrint('Error getting message details: $e');
        }
      }

      return {
        'emails': emailList,
        'count': emailList.length,
      };
    } catch (e) {
      throw Exception('Failed to get recent emails: $e');
    }
  }

  Future<Map<String, dynamic>> _getUnreadCount(Map<String, dynamic> args) async {
    try {
      final response = await _gmailApi!.users.labels.get('me', 'INBOX');
      
      return {
        'unread_count': response.messagesUnread ?? 0,
        'total_count': response.messagesTotal ?? 0,
      };
    } catch (e) {
      throw Exception('Failed to get unread count: $e');
    }
  }

  Future<Map<String, dynamic>> _getEmailDetails(Map<String, dynamic> args) async {
    final messageId = args['message_id'] as String;
    
    try {
      final message = await _gmailApi!.users.messages.get(
        'me',
        messageId,
        format: 'full',
      );

      final headers = message.payload?.headers ?? [];
      final from = _getHeader(headers, 'from');
      final to = _getHeader(headers, 'to');
      final subject = _getHeader(headers, 'subject');
      final date = _getHeader(headers, 'date');

      // Extract body text
      String bodyText = '';
      if (message.payload?.body?.data != null) {
        bodyText = _decodeBase64(message.payload!.body!.data!);
      } else if (message.payload?.parts != null) {
        for (final part in message.payload!.parts!) {
          if (part.mimeType == 'text/plain' && part.body?.data != null) {
            bodyText = _decodeBase64(part.body!.data!);
            break;
          }
        }
      }

      return {
        'id': message.id,
        'thread_id': message.threadId,
        'from': from,
        'to': to,
        'subject': subject,
        'date': date,
        'snippet': message.snippet ?? '',
        'body': bodyText,
        'labels': message.labelIds ?? [],
      };
    } catch (e) {
      throw Exception('Failed to get email details: $e');
    }
  }

  String _getHeader(List<gmail.MessagePartHeader> headers, String name) {
    return headers.firstWhere(
      (h) => h.name?.toLowerCase() == name.toLowerCase(),
      orElse: () => gmail.MessagePartHeader()..value = name == 'subject' ? 'No Subject' : 'Unknown',
    ).value ?? (name == 'subject' ? 'No Subject' : 'Unknown');
  }

  String _decodeBase64(String encoded) {
    try {
      // Gmail uses URL-safe base64 encoding
      final normalized = encoded.replaceAll('-', '+').replaceAll('_', '/');
      final bytes = base64Decode(normalized);
      return utf8.decode(bytes);
    } catch (e) {
      debugPrint('Failed to decode base64: $e');
      return 'Failed to decode email content';
    }
  }
}

// Custom HTTP client that adds Authorization header
class _GoogleAuthClient extends http.BaseClient {
  final String _accessToken;
  final http.Client _inner = http.Client();

  _GoogleAuthClient(this._accessToken);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['Authorization'] = 'Bearer $_accessToken';
    return _inner.send(request);
  }

  @override
  void close() {
    _inner.close();
  }
}

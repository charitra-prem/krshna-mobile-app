import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:googleapis/gmail/v1.dart' as gmail;
import 'package:http/http.dart' as http;
import '../../models/mcp_models.dart';
import '../oauth_service.dart';

class EmbeddedGmailMcpServer {
  gmail.GmailApi? _gmailApi;
  GmailTokens? _tokens;
  
  List<McpTool> getAvailableTools() {
    return [
      McpTool(
        name: 'list_messages',
        description: 'List Gmail messages with optional filters',
        inputSchema: {
          'type': 'object',
          'properties': {
            'query': {'type': 'string', 'description': 'Search query'},
            'maxResults': {'type': 'integer', 'description': 'Maximum number of results', 'default': 10},
            'labelIds': {'type': 'array', 'items': {'type': 'string'}, 'description': 'Label IDs to filter by'}
          }
        }
      ),
      McpTool(
        name: 'get_message',
        description: 'Get a specific Gmail message by ID',
        inputSchema: {
          'type': 'object',
          'properties': {
            'messageId': {'type': 'string', 'description': 'Message ID', 'required': true}
          },
          'required': ['messageId']
        }
      ),
      McpTool(
        name: 'send_message',
        description: 'Send a Gmail message',
        inputSchema: {
          'type': 'object',
          'properties': {
            'to': {'type': 'string', 'description': 'Recipient email address', 'required': true},
            'subject': {'type': 'string', 'description': 'Email subject', 'required': true},
            'body': {'type': 'string', 'description': 'Email body', 'required': true},
            'cc': {'type': 'string', 'description': 'CC recipients'},
            'bcc': {'type': 'string', 'description': 'BCC recipients'}
          },
          'required': ['to', 'subject', 'body']
        }
      ),
      McpTool(
        name: 'search_messages',
        description: 'Search Gmail messages with advanced queries',
        inputSchema: {
          'type': 'object',
          'properties': {
            'query': {'type': 'string', 'description': 'Gmail search query', 'required': true},
            'maxResults': {'type': 'integer', 'description': 'Maximum results', 'default': 10}
          },
          'required': ['query']
        }
      ),
      McpTool(
        name: 'get_unread_count',
        description: 'Get count of unread messages',
        inputSchema: {
          'type': 'object',
          'properties': {}
        }
      ),
      McpTool(
        name: 'mark_as_read',
        description: 'Mark messages as read',
        inputSchema: {
          'type': 'object',
          'properties': {
            'messageIds': {'type': 'array', 'items': {'type': 'string'}, 'required': true}
          },
          'required': ['messageIds']
        }
      ),
      McpTool(
        name: 'get_labels',
        description: 'Get all Gmail labels',
        inputSchema: {
          'type': 'object',
          'properties': {}
        }
      ),
      McpTool(
        name: 'get_profile',
        description: 'Get Gmail profile information',
        inputSchema: {
          'type': 'object',
          'properties': {}
        }
      )
    ];
  }

  Future<Map<String, dynamic>> executeTool(String toolName, Map<String, dynamic> arguments) async {
    if (_gmailApi == null || _tokens == null) {
      throw Exception('Gmail not authenticated. Please authenticate first.');
    }

    try {
      switch (toolName) {
        case 'list_messages':
          return await _listMessages(arguments);
        case 'get_message':
          return await _getMessage(arguments);
        case 'send_message':
          return await _sendMessage(arguments);
        case 'search_messages':
          return await _searchMessages(arguments);
        case 'get_unread_count':
          return await _getUnreadCount(arguments);
        case 'mark_as_read':
          return await _markAsRead(arguments);
        case 'get_labels':
          return await _getLabels(arguments);
        case 'get_profile':
          return await _getProfile(arguments);
        default:
          throw Exception('Unknown tool: $toolName');
      }
    } catch (e) {
      debugPrint('Gmail API error: $e');
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _listMessages(Map<String, dynamic> args) async {
    final maxResults = args['maxResults'] ?? 10;
    final query = args['query'] as String?;
    final labelIds = args['labelIds'] as List<String>?;

    final response = await _gmailApi!.users.messages.list('me', 
      maxResults: maxResults,
      q: query,
      labelIds: labelIds,
    );

    final messages = response.messages ?? [];
    final detailedMessages = <Map<String, dynamic>>[];

    // Get detailed info for each message (limited to avoid API quota issues)
    for (final message in messages.take(maxResults)) {
      try {
        final messageDetail = await _getMessage({'messageId': message.id!});
        detailedMessages.add(messageDetail);
      } catch (e) {
        debugPrint('Error getting message ${message.id}: $e');
        continue;
      }
    }

    return {
      'messages': detailedMessages,
      'resultSizeEstimate': response.resultSizeEstimate ?? 0,
      'nextPageToken': response.nextPageToken
    };
  }

  Future<Map<String, dynamic>> _getMessage(Map<String, dynamic> args) async {
    final messageId = args['messageId'] as String;
    
    final message = await _gmailApi!.users.messages.get('me', messageId);

    String getHeaderValue(String name) {
      final headers = message.payload?.headers ?? [];
      final header = headers.firstWhere(
        (h) => h.name?.toLowerCase() == name.toLowerCase(),
        orElse: () => gmail.MessagePartHeader()..value = ''
      );
      return header.value ?? '';
    }

    String extractBody(gmail.MessagePart? payload) {
      if (payload?.body?.data != null) {
        try {
          final decoded = base64Decode(payload!.body!.data!.replaceAll('-', '+').replaceAll('_', '/'));
          return utf8.decode(decoded);
        } catch (e) {
          debugPrint('Error decoding message body: $e');
          return '';
        }
      }
      
      if (payload?.parts != null) {
        for (final part in payload!.parts!) {
          if (part.mimeType == 'text/plain' && part.body?.data != null) {
            try {
              final decoded = base64Decode(part.body!.data!.replaceAll('-', '+').replaceAll('_', '/'));
              return utf8.decode(decoded);
            } catch (e) {
              continue;
            }
          }
        }
        for (final part in payload.parts!) {
          if (part.mimeType == 'text/html' && part.body?.data != null) {
            try {
              final decoded = base64Decode(part.body!.data!.replaceAll('-', '+').replaceAll('_', '/'));
              return utf8.decode(decoded);
            } catch (e) {
              continue;
            }
          }
        }
      }
      
      return message.snippet ?? '';
    }

    return {
      'id': message.id,
      'threadId': message.threadId,
      'snippet': message.snippet,
      'from': getHeaderValue('From'),
      'to': getHeaderValue('To'),
      'subject': getHeaderValue('Subject'),
      'date': getHeaderValue('Date'),
      'body': extractBody(message.payload),
      'labels': message.labelIds ?? [],
      'sizeEstimate': message.sizeEstimate
    };
  }

  Future<Map<String, dynamic>> _sendMessage(Map<String, dynamic> args) async {
    final to = args['to'] as String;
    final subject = args['subject'] as String;
    final body = args['body'] as String;
    final cc = args['cc'] as String?;
    final bcc = args['bcc'] as String?;

    final message = StringBuffer();
    message.writeln('To: $to');
    if (cc != null && cc.isNotEmpty) message.writeln('Cc: $cc');
    if (bcc != null && bcc.isNotEmpty) message.writeln('Bcc: $bcc');
    message.writeln('Subject: $subject');
    message.writeln('Content-Type: text/plain; charset=utf-8');
    message.writeln();
    message.write(body);

    final encodedMessage = base64UrlEncode(utf8.encode(message.toString()));

    final gmailMessage = gmail.Message();
    gmailMessage.raw = encodedMessage;

    final sentMessage = await _gmailApi!.users.messages.send(gmailMessage, 'me');
    
    return {
      'id': sentMessage.id,
      'threadId': sentMessage.threadId,
      'status': 'sent',
      'to': to,
      'subject': subject,
      'sentAt': DateTime.now().toIso8601String(),
      'message': 'Email sent successfully to $to'
    };
  }

  Future<Map<String, dynamic>> _searchMessages(Map<String, dynamic> args) async {
    return await _listMessages(args);
  }

  Future<Map<String, dynamic>> _getUnreadCount(Map<String, dynamic> args) async {
    final response = await _gmailApi!.users.messages.list('me', q: 'is:unread');
    
    return {
      'unreadCount': response.resultSizeEstimate ?? 0,
      'messages': response.messages?.map((m) => m.id).toList() ?? []
    };
  }

  Future<Map<String, dynamic>> _markAsRead(Map<String, dynamic> args) async {
    final messageIds = args['messageIds'] as List<String>;
    
    final results = <Map<String, dynamic>>[];
    
    for (final messageId in messageIds) {
      try {
        final modifyRequest = gmail.ModifyMessageRequest();
        modifyRequest.removeLabelIds = ['UNREAD'];
        
        await _gmailApi!.users.messages.modify(modifyRequest, 'me', messageId);
        
        results.add({
          'messageId': messageId,
          'status': 'marked_as_read'
        });
      } catch (e) {
        results.add({
          'messageId': messageId,
          'status': 'failed',
          'error': e.toString()
        });
      }
    }

    return {
      'results': results,
      'totalProcessed': messageIds.length
    };
  }

  Future<Map<String, dynamic>> _getLabels(Map<String, dynamic> args) async {
    final response = await _gmailApi!.users.labels.list('me');
    
    return {
      'labels': response.labels?.map((label) => {
        'id': label.id,
        'name': label.name,
        'type': label.type,
        'messagesTotal': label.messagesTotal,
        'messagesUnread': label.messagesUnread,
        'threadsTotal': label.threadsTotal,
        'threadsUnread': label.threadsUnread,
      }).toList() ?? []
    };
  }

  Future<Map<String, dynamic>> _getProfile(Map<String, dynamic> args) async {
    final profile = await _gmailApi!.users.getProfile('me');
    
    return {
      'emailAddress': profile.emailAddress,
      'messagesTotal': profile.messagesTotal,
      'threadsTotal': profile.threadsTotal,
      'historyId': profile.historyId,
    };
  }

  Future<void> authenticate(GmailTokens tokens) async {
    try {
      _tokens = tokens;
      
      // Create authenticated HTTP client
      final authClient = _AuthenticatedClient(tokens.accessToken);
      
      // Initialize Gmail API
      _gmailApi = gmail.GmailApi(authClient);
      
      // Test the connection
      await _gmailApi!.users.getProfile('me');
      
      debugPrint('Gmail API authenticated successfully for ${tokens.userEmail}');
    } catch (e) {
      _gmailApi = null;
      _tokens = null;
      debugPrint('Gmail authentication failed: $e');
      throw Exception('Failed to authenticate with Gmail: $e');
    }
  }

  bool get isAuthenticated => _gmailApi != null && _tokens != null;

  String get userEmail => _tokens?.userEmail ?? '';
  String get userName => _tokens?.userName ?? '';

  String base64UrlEncode(List<int> bytes) {
    return base64Encode(bytes)
        .replaceAll('+', '-')
        .replaceAll('/', '_')
        .replaceAll('=', '');
  }
}

// Custom HTTP client for authenticated requests
class _AuthenticatedClient extends http.BaseClient {
  final String accessToken;
  final http.Client _inner = http.Client();

  _AuthenticatedClient(this.accessToken);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['Authorization'] = 'Bearer $accessToken';
    return _inner.send(request);
  }

  @override
  void close() {
    _inner.close();
  }
}

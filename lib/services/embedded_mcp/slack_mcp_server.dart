import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../models/mcp_models.dart';
import '../oauth_service.dart';

class EmbeddedSlackMcpServer {
  static const String _slackApiBase = 'https://slack.com/api';
  SlackTokens? _tokens;
  
  List<McpTool> getAvailableTools() {
    return [
      McpTool(
        name: 'list_channels',
        description: 'List Slack channels the user has access to',
        inputSchema: {
          'type': 'object',
          'properties': {
            'types': {'type': 'string', 'description': 'Channel types (public_channel)', 'default': 'public_channel'},
            'exclude_archived': {'type': 'boolean', 'description': 'Exclude archived channels', 'default': true},
            'limit': {'type': 'integer', 'description': 'Maximum number of channels', 'default': 100}
          }
        }
      ),
      McpTool(
        name: 'get_channel_history',
        description: 'Get message history from a Slack channel',
        inputSchema: {
          'type': 'object',
          'properties': {
            'channel': {'type': 'string', 'description': 'Channel ID or name', 'required': true},
            'count': {'type': 'integer', 'description': 'Number of messages to retrieve', 'default': 10},
            'latest': {'type': 'string', 'description': 'Latest timestamp to fetch from'},
            'oldest': {'type': 'string', 'description': 'Oldest timestamp to fetch from'}
          },
          'required': ['channel']
        }
      ),
      McpTool(
        name: 'get_user_info',
        description: 'Get information about a Slack user',
        inputSchema: {
          'type': 'object',
          'properties': {
            'user': {'type': 'string', 'description': 'User ID', 'required': true}
          },
          'required': ['user']
        }
      ),
      McpTool(
        name: 'get_channel_info',
        description: 'Get information about a Slack channel',
        inputSchema: {
          'type': 'object',
          'properties': {
            'channel': {'type': 'string', 'description': 'Channel ID', 'required': true}
          },
          'required': ['channel']
        }
      ),
      McpTool(
        name: 'get_user_profile',
        description: 'Get the authenticated user\'s profile',
        inputSchema: {
          'type': 'object',
          'properties': {}
        }
      ),
    ];
  }

  Future<Map<String, dynamic>> executeTool(String toolName, Map<String, dynamic> arguments) async {
    if (_tokens == null) {
      throw Exception('Slack not authenticated. Please authenticate first.');
    }

    try {
      switch (toolName) {
        case 'list_channels':
          return await _listChannels(arguments);
        case 'get_channel_history':
          return await _getChannelHistory(arguments);
        case 'get_user_info':
          return await _getUserInfo(arguments);
        case 'get_channel_info':
          return await _getChannelInfo(arguments);
        case 'get_user_profile':
          return await _getUserProfile(arguments);
        default:
          throw Exception('Unknown tool: $toolName');
      }
    } catch (e) {
      debugPrint('Slack API error: $e');
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _listChannels(Map<String, dynamic> args) async {
    final types = args['types'] as String? ?? 'public_channel';
    final excludeArchived = args['exclude_archived'] as bool? ?? true;
    final limit = args['limit'] as int? ?? 100;

    final response = await _makeSlackApiCall('conversations.list', {
      'types': types,
      'exclude_archived': excludeArchived.toString(),
      'limit': limit.toString(),
    });

    return {
      'ok': response['ok'],
      'channels': response['channels'] ?? [],
      'response_metadata': response['response_metadata']
    };
  }

  Future<Map<String, dynamic>> _getChannelHistory(Map<String, dynamic> args) async {
    final channelInput = args['channel'] as String;
    final count = args['count'] as int? ?? 10;
    final latest = args['latest'] as String?;
    final oldest = args['oldest'] as String?;

    // Resolve channel name to ID if needed
    final channelId = await _resolveChannelId(channelInput);

    final params = <String, String>{
      'channel': channelId,
      'limit': count.toString(),
    };
    
    if (latest != null) params['latest'] = latest;
    if (oldest != null) params['oldest'] = oldest;

    final response = await _makeSlackApiCall('conversations.history', params);

    return {
      'ok': response['ok'],
      'messages': response['messages'] ?? [],
      'has_more': response['has_more'] ?? false,
      'channel': channelId
    };
  }

  Future<Map<String, dynamic>> _getUserInfo(Map<String, dynamic> args) async {
    final userId = args['user'] as String;

    final response = await _makeSlackApiCall('users.info', {
      'user': userId
    });

    return {
      'ok': response['ok'],
      'user': response['user']
    };
  }

  Future<Map<String, dynamic>> _getChannelInfo(Map<String, dynamic> args) async {
    final channelId = args['channel'] as String;

    final response = await _makeSlackApiCall('conversations.info', {
      'channel': channelId
    });

    return {
      'ok': response['ok'],
      'channel': response['channel']
    };
  }

  Future<Map<String, dynamic>> _getUserProfile(Map<String, dynamic> args) async {
    final response = await _makeSlackApiCall('users.profile.get', {});

    return {
      'ok': response['ok'],
      'profile': response['profile']
    };
  }

  Future<String> _resolveChannelId(String channelInput) async {
    // If it's already an ID (starts with C), return as-is
    if (channelInput.startsWith('C')) {
      return channelInput;
    }

    // Remove # prefix if present
    final channelName = channelInput.startsWith('#') ? channelInput.substring(1) : channelInput;

    // Search for channel by name (only public channels with our limited scopes)
    final response = await _makeSlackApiCall('conversations.list', {
      'limit': '1000',
      'types': 'public_channel'
    });

    if (response['ok'] == true) {
      final channels = response['channels'] as List<dynamic>;
      
      for (final channel in channels) {
        if (channel['name'] == channelName) {
          return channel['id'];
        }
      }
    }

    throw Exception('Channel not found: $channelInput');
  }

  Future<Map<String, dynamic>> _makeSlackApiCall(
    String endpoint, 
    Map<String, String> params, 
    {String method = 'GET'}
  ) async {
    // Use proxy endpoint for web to avoid CORS issues
    final baseUrl = kIsWeb ? '/api/slack' : _slackApiBase;
    final uri = Uri.parse('$baseUrl/$endpoint');
    
    http.Response response;
    
    if (method == 'POST') {
      response = await http.post(
        uri,
        headers: {
          'Authorization': 'Bearer ${_tokens!.accessToken}',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: params,
      );
    } else {
      final uriWithParams = uri.replace(queryParameters: params);
      response = await http.get(
        uriWithParams,
        headers: {
          'Authorization': 'Bearer ${_tokens!.accessToken}',
          'Content-Type': 'application/json',
        },
      );
    }

    if (response.statusCode != 200) {
      throw Exception('Slack API request failed: ${response.statusCode} ${response.body}');
    }

    final data = jsonDecode(response.body);
    
    if (data['ok'] != true) {
      throw Exception('Slack API error: ${data['error'] ?? 'Unknown error'}');
    }

    return data;
  }

  Future<void> authenticate(SlackTokens tokens) async {
    try {
      _tokens = tokens;
      
      // Test the connection by getting user info
      final response = await _makeSlackApiCall('auth.test', {});
      
      if (response['ok'] != true) {
        throw Exception('Slack authentication test failed: ${response['error']}');
      }
      
      debugPrint('Slack API authenticated successfully for team: ${tokens.teamName}');
    } catch (e) {
      _tokens = null;
      debugPrint('Slack authentication failed: $e');
      throw Exception('Failed to authenticate with Slack: $e');
    }
  }

  bool get isAuthenticated => _tokens != null;

  String get userId => _tokens?.userId ?? '';
  String get teamName => _tokens?.teamName ?? '';
  String get teamId => _tokens?.teamId ?? '';
}

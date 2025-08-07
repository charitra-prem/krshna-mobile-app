import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../models/mcp_models.dart';
import '../../models/oauth_models.dart';
import '../slack_mobile_auth.dart';

class EmbeddedSlackMcpServer {
  static const String _slackApiBase = 'https://slack.com/api';
  
  SlackTokens? _tokens;
  String _userId = '';
  String _teamName = '';
  bool _isAuthenticated = false;

  bool get isAuthenticated => _isAuthenticated;
  String get userId => _userId;
  String get teamName => _teamName;

  /// Authenticate using mobile-optimized flow
  Future<void> authenticate() async {
    try {
      if (kIsWeb) {
        throw Exception('Mobile Slack auth not supported on web. Please use web auth flow.');
      }

      // Check if Slack app is installed
      final isSlackInstalled = await SlackMobileAuth.isSlackAppInstalled();
      if (!isSlackInstalled) {
        throw Exception('Slack app is not installed. Please install the Slack mobile app to continue.');
      }

      // Authenticate using mobile flow
      _tokens = await SlackMobileAuth.authenticate();
      
      // Test the connection
      final response = await _makeSlackApiCall('auth.test', {});
      
      if (response['ok'] != true) {
        throw Exception('Slack authentication test failed: ${response['error']}');
      }

      _userId = response['user_id'] ?? '';
      _teamName = response['team'] ?? '';
      _isAuthenticated = true;
      
      debugPrint('Slack MCP server authenticated for user: $_userId in team: $_teamName');
    } catch (e) {
      _isAuthenticated = false;
      debugPrint('Slack mobile authentication failed: $e');
      rethrow;
    }
  }

  /// Authenticate with existing tokens (for restoration)
  Future<void> authenticateWithTokens(SlackTokens tokens) async {
    try {
      _tokens = tokens;
      
      // Test the connection
      final response = await _makeSlackApiCall('auth.test', {});
      
      if (response['ok'] != true) {
        throw Exception('Slack token validation failed: ${response['error']}');
      }

      _userId = response['user_id'] ?? tokens.userId;
      _teamName = response['team'] ?? tokens.teamName;
      _isAuthenticated = true;
      
      debugPrint('Slack MCP server authenticated with stored tokens');
    } catch (e) {
      _isAuthenticated = false;
      debugPrint('Slack token authentication failed: $e');
      rethrow;
    }
  }

  /// Sign out and clear tokens
  Future<void> signOut() async {
    try {
      await SlackMobileAuth.signOut();
      _tokens = null;
      _userId = '';
      _teamName = '';
      _isAuthenticated = false;
      debugPrint('Slack signed out successfully');
    } catch (e) {
      debugPrint('Slack sign out error: $e');
    }
  }

  /// Get stored tokens
  Future<SlackTokens?> getStoredTokens() async {
    return await SlackMobileAuth.getStoredTokens();
  }

  Future<List<McpTool>> getAvailableTools() async {
    if (!_isAuthenticated) {
      throw Exception('Slack server not authenticated');
    }

    return [
      McpTool(
        name: 'list_channels',
        description: 'List all channels in the Slack workspace',
        inputSchema: {
          'type': 'object',
          'properties': {
            'types': {
              'type': 'string',
              'description': 'Channel types to include (public_channel, private_channel, mpim, im)',
              'default': 'public_channel'
            },
            'exclude_archived': {
              'type': 'boolean',
              'description': 'Exclude archived channels',
              'default': true
            },
            'limit': {
              'type': 'integer',
              'description': 'Maximum number of channels to return',
              'default': 100
            }
          }
        },
      ),
      McpTool(
        name: 'get_channel_history',
        description: 'Get message history from a specific channel',
        inputSchema: {
          'type': 'object',
          'properties': {
            'channel': {
              'type': 'string',
              'description': 'Channel ID or name (with # prefix)'
            },
            'limit': {
              'type': 'integer',
              'description': 'Number of messages to retrieve',
              'default': 10
            },
            'oldest': {
              'type': 'string',
              'description': 'Oldest timestamp to include (optional)'
            }
          },
          'required': ['channel']
        },
      ),
      McpTool(
        name: 'get_user_info',
        description: 'Get information about a Slack user',
        inputSchema: {
          'type': 'object',
          'properties': {
            'user': {
              'type': 'string',
              'description': 'User ID'
            }
          },
          'required': ['user']
        },
      ),
      McpTool(
        name: 'get_channel_info',
        description: 'Get information about a specific channel',
        inputSchema: {
          'type': 'object',
          'properties': {
            'channel': {
              'type': 'string',
              'description': 'Channel ID or name'
            }
          },
          'required': ['channel']
        },
      ),
      McpTool(
        name: 'search_channels',
        description: 'Search for channels by name',
        inputSchema: {
          'type': 'object',
          'properties': {
            'query': {
              'type': 'string',
              'description': 'Channel name to search for'
            }
          },
          'required': ['query']
        },
      ),
    ];
  }

  Future<Map<String, dynamic>> executeTool(String toolName, Map<String, dynamic> arguments) async {
    if (!_isAuthenticated) {
      throw Exception('Slack server not authenticated');
    }

    switch (toolName) {
      case 'list_channels':
        return await _listChannels(arguments);
      case 'get_channel_history':
        return await _getChannelHistory(arguments);
      case 'get_user_info':
        return await _getUserInfo(arguments);
      case 'get_channel_info':
        return await _getChannelInfo(arguments);
      case 'search_channels':
        return await _searchChannels(arguments);
      default:
        throw Exception('Unknown tool: $toolName');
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
      'channels': response['channels'] ?? [],
      'response_metadata': response['response_metadata'] ?? {},
    };
  }

  Future<Map<String, dynamic>> _getChannelHistory(Map<String, dynamic> args) async {
    final channel = args['channel'] as String;
    final limit = args['limit'] as int? ?? 10;
    final oldest = args['oldest'] as String?;

    // Convert channel name to ID if needed
    final channelId = await _resolveChannelId(channel);

    final params = {
      'channel': channelId,
      'limit': limit.toString(),
    };
    
    if (oldest != null) params['oldest'] = oldest;

    final response = await _makeSlackApiCall('conversations.history', params);

    return {
      'messages': response['messages'] ?? [],
      'has_more': response['has_more'] ?? false,
      'response_metadata': response['response_metadata'] ?? {},
    };
  }

  Future<Map<String, dynamic>> _getUserInfo(Map<String, dynamic> args) async {
    final userId = args['user'] as String;

    final response = await _makeSlackApiCall('users.info', {
      'user': userId
    });

    return {
      'user': response['user'] ?? {},
    };
  }

  Future<Map<String, dynamic>> _getChannelInfo(Map<String, dynamic> args) async {
    final channelId = args['channel'] as String;

    final response = await _makeSlackApiCall('conversations.info', {
      'channel': channelId
    });

    return {
      'channel': response['channel'] ?? {},
    };
  }

  Future<Map<String, dynamic>> _searchChannels(Map<String, dynamic> args) async {
    final query = args['query'] as String;

    // Search for channel by name (only public channels with our limited scopes)
    final response = await _makeSlackApiCall('conversations.list', {
      'limit': '1000',
      'types': 'public_channel'
    });

    final channels = response['channels'] as List<dynamic>? ?? [];
    final matchingChannels = channels.where((channel) {
      final name = channel['name'] as String? ?? '';
      return name.toLowerCase().contains(query.toLowerCase());
    }).toList();

    return {
      'channels': matchingChannels,
      'query': query,
    };
  }

  Future<String> _resolveChannelId(String channel) async {
    // If it's already an ID (starts with C), return as-is
    if (channel.startsWith('C')) {
      return channel;
    }

    // Remove # prefix if present
    final channelName = channel.startsWith('#') ? channel.substring(1) : channel;

    // Search for the channel
    final searchResult = await _searchChannels({'query': channelName});
    final channels = searchResult['channels'] as List<dynamic>;
    
    if (channels.isNotEmpty) {
      return channels.first['id'] as String;
    }

    throw Exception('Channel not found: $channel');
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
      throw Exception('Slack API error: ${data['error']}');
    }

    return data;
  }
}

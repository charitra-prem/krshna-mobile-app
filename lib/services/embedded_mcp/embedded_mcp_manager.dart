import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'gmail_mcp_server.dart';
import 'slack_mcp_server.dart';
import '../../models/mcp_models.dart';
import '../oauth_service.dart';

class EmbeddedMcpManager {
  final EmbeddedGmailMcpServer _gmailServer = EmbeddedGmailMcpServer();
  final EmbeddedSlackMcpServer _slackServer = EmbeddedSlackMcpServer();
  final OAuthService _oauthService = OAuthService();
  
  final Map<String, bool> _serverStatus = {
    'Gmail': false,
    'Slack': false,
  };

  Map<String, bool> get serverStatus => Map.unmodifiable(_serverStatus);

  // Initialize with stored tokens if available
  Future<void> initializeWithStoredTokens() async {
    try {
      // Try to load stored Gmail tokens
      final gmailTokens = await _oauthService.getStoredGmailTokens();
      if (gmailTokens != null) {
        try {
          await _gmailServer.authenticate(gmailTokens);
          _serverStatus['Gmail'] = true;
          debugPrint('Gmail restored from stored tokens');
        } catch (e) {
          debugPrint('Stored Gmail tokens invalid, need re-authentication: $e');
          // Try to refresh token
          final refreshedTokens = await _oauthService.refreshGmailToken();
          if (refreshedTokens != null) {
            await _gmailServer.authenticate(refreshedTokens);
            _serverStatus['Gmail'] = true;
            debugPrint('Gmail tokens refreshed successfully');
          }
        }
      }

      // Try to load stored Slack tokens
      final slackTokens = await _oauthService.getStoredSlackTokens();
      if (slackTokens != null) {
        try {
          await _slackServer.authenticate(slackTokens);
          _serverStatus['Slack'] = true;
          debugPrint('Slack restored from stored tokens');
        } catch (e) {
          debugPrint('Stored Slack tokens invalid, need re-authentication: $e');
        }
      }
    } catch (e) {
      debugPrint('Error initializing with stored tokens: $e');
    }
  }

  Future<void> authenticateGmail() async {
    try {
      final tokens = await _oauthService.authenticateGmail();
      await _gmailServer.authenticate(tokens);
      _serverStatus['Gmail'] = true;
      debugPrint('Gmail MCP server authenticated successfully');
    } catch (e) {
      _serverStatus['Gmail'] = false;
      debugPrint('Gmail authentication failed: $e');
      rethrow;
    }
  }

  Future<void> authenticateSlack() async {
    try {
      final tokens = await _oauthService.authenticateSlack();
      await _slackServer.authenticate(tokens);
      _serverStatus['Slack'] = true;
      debugPrint('Slack MCP server authenticated successfully');
    } catch (e) {
      _serverStatus['Slack'] = false;
      debugPrint('Slack authentication failed: $e');
      rethrow;
    }
  }

  Future<void> completeSlackAuth(String authorizationCode) async {
    try {
      // Get the stored state
      const storage = FlutterSecureStorage();
      final state = await storage.read(key: 'slack_state') ?? '';
      
      final tokens = await _oauthService.authenticateSlackWithCode(authorizationCode, state);
      await _slackServer.authenticate(tokens);
      _serverStatus['Slack'] = true;
      debugPrint('Slack authentication completed with authorization code');
    } catch (e) {
      _serverStatus['Slack'] = false;
      debugPrint('Slack authentication completion failed: $e');
      rethrow;
    }
  }

  Future<List<McpTool>> getAvailableTools(String serverName) async {
    switch (serverName.toLowerCase()) {
      case 'gmail':
        if (!_gmailServer.isAuthenticated) {
          throw Exception('Gmail server not authenticated');
        }
        return _gmailServer.getAvailableTools();
      case 'slack':
        if (!_slackServer.isAuthenticated) {
          throw Exception('Slack server not authenticated');
        }
        return _slackServer.getAvailableTools();
      default:
        throw Exception('Unknown server: $serverName');
    }
  }

  Future<Map<String, dynamic>> executeTool(
    String serverName, 
    String toolName, 
    Map<String, dynamic> arguments
  ) async {
    switch (serverName.toLowerCase()) {
      case 'gmail':
        if (!_gmailServer.isAuthenticated) {
          throw Exception('Gmail server not authenticated');
        }
        return await _gmailServer.executeTool(toolName, arguments);
      case 'slack':
        if (!_slackServer.isAuthenticated) {
          throw Exception('Slack server not authenticated');
        }
        return await _slackServer.executeTool(toolName, arguments);
      default:
        throw Exception('Unknown server: $serverName');
    }
  }

  Future<Map<String, List<McpTool>>> getAllAvailableTools() async {
    final Map<String, List<McpTool>> allTools = {};

    if (_gmailServer.isAuthenticated) {
      try {
        allTools['Gmail'] = await getAvailableTools('Gmail');
      } catch (e) {
        debugPrint('Failed to get Gmail tools: $e');
        allTools['Gmail'] = [];
      }
    }

    if (_slackServer.isAuthenticated) {
      try {
        allTools['Slack'] = await getAvailableTools('Slack');
      } catch (e) {
        debugPrint('Failed to get Slack tools: $e');
        allTools['Slack'] = [];
      }
    }

    return allTools;
  }

  bool isServerAuthenticated(String serverName) {
    switch (serverName.toLowerCase()) {
      case 'gmail':
        return _gmailServer.isAuthenticated;
      case 'slack':
        return _slackServer.isAuthenticated;
      default:
        return false;
    }
  }

  List<String> get authenticatedServers {
    return _serverStatus.entries
        .where((entry) => entry.value)
        .map((entry) => entry.key)
        .toList();
  }

  List<String> get availableServers => ['Gmail', 'Slack'];

  Future<void> disconnectServer(String serverName) async {
    switch (serverName.toLowerCase()) {
      case 'gmail':
        await _oauthService.signOutGmail();
        _serverStatus['Gmail'] = false;
        break;
      case 'slack':
        await _oauthService.signOutSlack();
        _serverStatus['Slack'] = false;
        break;
    }
    debugPrint('$serverName server disconnected');
  }

  Future<void> disconnectAll() async {
    await _oauthService.signOutGmail();
    await _oauthService.signOutSlack();
    _serverStatus['Gmail'] = false;
    _serverStatus['Slack'] = false;
  }

  // Get user information
  String getGmailUserEmail() => _gmailServer.userEmail;
  String getGmailUserName() => _gmailServer.userName;
  String getSlackUserId() => _slackServer.userId;
  String getSlackTeamName() => _slackServer.teamName;
}

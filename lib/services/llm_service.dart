import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'embedded_mcp/embedded_mcp_manager.dart';

class LLMService {
  final EmbeddedMcpManager _mcpManager;

  LLMService(this._mcpManager);

  // OpenRouter configuration from environment variables
  static String get _openRouterApiUrl => kIsWeb 
      ? '/api/openrouter/chat/completions' 
      : 'https://openrouter.ai/api/v1/chat/completions';
  static String get _model => dotenv.env['OPENROUTER_MODEL'] ?? 'deepseek/deepseek-chat';
  static String get _apiKey => dotenv.env['OPENROUTER_API_KEY'] ?? '';
  static String get _appUrl => dotenv.env['APP_URL'] ?? 'https://github.com/your-username/krshna_mobile_app';

  Future<void> disconnectMcpServer(String name) async {
    _mcpManager.disconnectServer(name);
  }

  Future<String> processVoiceCommand(String userInput) async {
    try {
      // Validate API key
      if (_apiKey.isEmpty) {
        throw Exception('OpenRouter API key not configured. Please set OPENROUTER_API_KEY in your .env file.');
      }

      // Get available tools in OpenAI format
      final availableTools = await _getAvailableToolsForOpenAI();
      
      // Initial conversation with system prompt
      final messages = [
        {
          'role': 'system',
          'content': _buildSystemPrompt()
        },
        {
          'role': 'user', 
          'content': userInput
        }
      ];

      // Make initial API call
      final response = await _callOpenRouterAPI(messages, availableTools);
      final message = response['choices'][0]['message'];
      
      // Check if the LLM wants to call tools
      if (message['tool_calls'] != null && message['tool_calls'].isNotEmpty) {
        return await _handleToolCalls(message['tool_calls'], messages);
      }

      return message['content'] ?? 'I apologize, but I couldn\'t generate a response.';
    } catch (e) {
      debugPrint('Error processing voice command: $e');
      return 'Sorry, I encountered an error processing your request: ${e.toString()}';
    }
  }

  Future<Map<String, dynamic>> _callOpenRouterAPI(
    List<Map<String, dynamic>> messages, 
    List<Map<String, dynamic>> tools
  ) async {
    final requestBody = {
      'model': _model,
      'messages': messages,
      'temperature': 0.7,
      'max_tokens': 1500,
    };

    // Add tools if available
    if (tools.isNotEmpty) {
      requestBody['tools'] = tools;
      requestBody['tool_choice'] = 'auto';
    }

    final response = await http.post(
      Uri.parse(_openRouterApiUrl),
      headers: {
        'Authorization': 'Bearer $_apiKey',
        'Content-Type': 'application/json',
        'HTTP-Referer': _appUrl,
        'X-Title': 'Krishna Voice Assistant',
      },
      body: jsonEncode(requestBody),
    );

    if (response.statusCode != 200) {
      throw Exception('OpenRouter API request failed: ${response.statusCode} ${response.body}');
    }

    return jsonDecode(response.body);
  }

  Future<String> _handleToolCalls(
    List<dynamic> toolCalls, 
    List<Map<String, dynamic>> messages
  ) async {
    // Add the assistant's message with tool calls to conversation
    messages.add({
      'role': 'assistant',
      'tool_calls': toolCalls,
    });

    // Execute each tool call
    for (final toolCall in toolCalls) {
      final toolCallId = toolCall['id'];
      final functionName = toolCall['function']['name'];
      final arguments = jsonDecode(toolCall['function']['arguments']);

      debugPrint('Executing tool: $functionName with arguments: $arguments');

      try {
        // Execute the tool and get results
        final result = await _executeToolCall(functionName, arguments);
        
        // Add tool result to conversation
        messages.add({
          'role': 'tool',
          'tool_call_id': toolCallId,
          'content': jsonEncode(result),
        });

        debugPrint('Tool execution successful: ${jsonEncode(result)}');
      } catch (e) {
        debugPrint('Tool execution failed: $e');
        
        // Add error result to conversation
        messages.add({
          'role': 'tool',
          'tool_call_id': toolCallId,
          'content': jsonEncode({'error': 'Tool execution failed: ${e.toString()}'}),
        });
      }
    }

    // Make follow-up API call to get the final response based on tool results
    final followUpResponse = await _callOpenRouterAPI(messages, []);
    return followUpResponse['choices'][0]['message']['content'] ?? 'Tool execution completed, but no response generated.';
  }

  Future<Map<String, dynamic>> _executeToolCall(String functionName, Map<String, dynamic> arguments) async {
    // Determine which server the tool belongs to
    String? serverName;
    
    if (_mcpManager.isServerAuthenticated('Gmail')) {
      final gmailTools = await _mcpManager.getAvailableTools('Gmail');
      if (gmailTools.any((tool) => tool.name == functionName)) {
        serverName = 'Gmail';
      }
    }
    
    if (serverName == null && _mcpManager.isServerAuthenticated('Slack')) {
      final slackTools = await _mcpManager.getAvailableTools('Slack');
      if (slackTools.any((tool) => tool.name == functionName)) {
        serverName = 'Slack';
      }
    }

    if (serverName == null) {
      throw Exception('Tool $functionName not found in any authenticated server');
    }

    // Execute the tool through MCP manager
    return await _mcpManager.executeTool(serverName, functionName, arguments);
  }

  Future<List<Map<String, dynamic>>> _getAvailableToolsForOpenAI() async {
    final List<Map<String, dynamic>> tools = [];
    
    if (_mcpManager.isServerAuthenticated('Gmail')) {
      try {
        final gmailTools = await _mcpManager.getAvailableTools('Gmail');
        for (final tool in gmailTools) {
          tools.add({
            'type': 'function',
            'function': {
              'name': tool.name,
              'description': tool.description,
              'parameters': tool.inputSchema,
            }
          });
        }
        debugPrint('Added ${gmailTools.length} Gmail tools');
      } catch (e) {
        debugPrint('Error getting Gmail tools: $e');
      }
    }
    
    if (_mcpManager.isServerAuthenticated('Slack')) {
      try {
        final slackTools = await _mcpManager.getAvailableTools('Slack');
        for (final tool in slackTools) {
          tools.add({
            'type': 'function',
            'function': {
              'name': tool.name,
              'description': tool.description,
              'parameters': tool.inputSchema,
            }
          });
        }
        debugPrint('Added ${slackTools.length} Slack tools');
      } catch (e) {
        debugPrint('Error getting Slack tools: $e');
      }
    }
    
    debugPrint('Total tools available: ${tools.length}');
    return tools;
  }

  String _buildSystemPrompt() {
    return '''You are Krishna, a helpful AI voice assistant with access to Gmail and Slack through function calling.

When users ask you to perform actions, use the available functions to help them. You can:

Gmail Functions:
- Search and read emails
- Get email details and attachments
- Help manage their inbox

Slack Functions:  
- List channels and get channel information
- Read message history from channels
- Get user information from their workspace

Always provide helpful, natural responses based on the actual data you retrieve from the functions. When you receive function results, interpret them and provide a user-friendly summary.

Be conversational and helpful. If a function returns data, explain what you found in a natural way rather than just dumping raw data.''';
  }
}

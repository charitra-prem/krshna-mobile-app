import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../models/mcp_models.dart';

class McpClient {
  WebSocketChannel? _channel;
  final Map<String, Completer<McpResponse>> _pendingRequests = {};
  final StreamController<McpResponse> _notificationController = StreamController.broadcast();
  
  String? _serverUrl;
  bool _isConnected = false;
  
  Stream<McpResponse> get notifications => _notificationController.stream;
  bool get isConnected => _isConnected;

  Future<void> connect(String serverUrl) async {
    try {
      _serverUrl = serverUrl;
      _channel = WebSocketChannel.connect(Uri.parse(serverUrl));
      
      _channel!.stream.listen(
        _handleMessage,
        onError: _handleError,
        onDone: _handleDisconnect,
      );
      
      // Initialize connection
      await _initialize();
      _isConnected = true;
    } catch (e) {
      throw Exception('Failed to connect to MCP server: $e');
    }
  }

  Future<void> disconnect() async {
    _isConnected = false;
    await _channel?.sink.close();
    _channel = null;
    _pendingRequests.clear();
  }

  Future<McpResponse> sendRequest(McpRequest request) async {
    if (!_isConnected || _channel == null) {
      throw Exception('Not connected to MCP server');
    }

    final requestId = request.id ?? DateTime.now().millisecondsSinceEpoch.toString();
    final requestWithId = McpRequest(
      method: request.method,
      params: request.params,
      id: requestId,
    );

    final completer = Completer<McpResponse>();
    _pendingRequests[requestId] = completer;

    _channel!.sink.add(jsonEncode(requestWithId.toJson()));

    return completer.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        _pendingRequests.remove(requestId);
        throw TimeoutException('Request timeout', const Duration(seconds: 30));
      },
    );
  }

  Future<List<McpTool>> listTools() async {
    final response = await sendRequest(McpRequest(method: 'tools/list'));
    
    if (response.error != null) {
      throw Exception('Failed to list tools: ${response.error!.message}');
    }

    final tools = (response.result?['tools'] as List?)
        ?.map((tool) => McpTool.fromJson(tool))
        .toList() ?? [];
    
    return tools;
  }

  Future<Map<String, dynamic>> callTool(String toolName, Map<String, dynamic> arguments) async {
    final response = await sendRequest(McpRequest(
      method: 'tools/call',
      params: {
        'name': toolName,
        'arguments': arguments,
      },
    ));

    if (response.error != null) {
      throw Exception('Tool call failed: ${response.error!.message}');
    }

    return response.result ?? {};
  }

  Future<List<McpResource>> listResources() async {
    final response = await sendRequest(McpRequest(method: 'resources/list'));
    
    if (response.error != null) {
      throw Exception('Failed to list resources: ${response.error!.message}');
    }

    final resources = (response.result?['resources'] as List?)
        ?.map((resource) => McpResource.fromJson(resource))
        .toList() ?? [];
    
    return resources;
  }

  void _handleMessage(dynamic message) {
    try {
      final data = jsonDecode(message as String);
      final response = McpResponse.fromJson(data);

      if (response.id != null && _pendingRequests.containsKey(response.id)) {
        // This is a response to a request
        final completer = _pendingRequests.remove(response.id);
        completer?.complete(response);
      } else {
        // This is a notification
        _notificationController.add(response);
      }
    } catch (e) {
      print('Error parsing MCP message: $e');
    }
  }

  void _handleError(error) {
    print('MCP WebSocket error: $error');
    _isConnected = false;
  }

  void _handleDisconnect() {
    print('MCP WebSocket disconnected');
    _isConnected = false;
    
    // Complete all pending requests with error
    for (final completer in _pendingRequests.values) {
      completer.completeError(Exception('Connection lost'));
    }
    _pendingRequests.clear();
  }

  Future<void> _initialize() async {
    // Send initialize request
    final response = await sendRequest(McpRequest(
      method: 'initialize',
      params: {
        'protocolVersion': '2024-11-05',
        'capabilities': {
          'tools': {},
          'resources': {},
        },
        'clientInfo': {
          'name': 'krshna_mobile_app',
          'version': '1.0.0',
        },
      },
    ));

    if (response.error != null) {
      throw Exception('Failed to initialize MCP connection: ${response.error!.message}');
    }

    // Send initialized notification
    _channel!.sink.add(jsonEncode({
      'jsonrpc': '2.0',
      'method': 'notifications/initialized',
    }));
  }
}

// Predefined MCP server configurations
class McpServerConfig {
  final String name;
  final String url;
  final String description;

  McpServerConfig({
    required this.name,
    required this.url,
    required this.description,
  });

  static final gmail = McpServerConfig(
    name: 'Gmail',
    url: 'ws://localhost:3001', // Adjust based on your Gmail MCP server
    description: 'Gmail MCP Server for email operations',
  );

  static final slack = McpServerConfig(
    name: 'Slack',
    url: 'ws://localhost:3002', // Adjust based on your Slack MCP server
    description: 'Slack MCP Server for messaging operations',
  );
}

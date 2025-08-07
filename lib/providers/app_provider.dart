import 'package:flutter/foundation.dart';
import '../services/voice_service.dart';
import '../services/llm_service.dart';
import '../services/embedded_mcp/embedded_mcp_manager.dart';

class AppProvider extends ChangeNotifier {
  final VoiceService _voiceService = VoiceService();
  final EmbeddedMcpManager _mcpManager = EmbeddedMcpManager();
  late final LLMService _llmService;
  
  bool _isInitialized = false;
  String _currentResponse = '';
  String _currentTranscript = '';
  final List<ChatMessage> _chatHistory = [];
  bool _isProcessing = false; // Prevent multiple simultaneous processing

  VoiceService get voiceService => _voiceService;
  LLMService get llmService => _llmService;
  EmbeddedMcpManager get mcpManager => _mcpManager;
  bool get isInitialized => _isInitialized;
  String get currentResponse => _currentResponse;
  String get currentTranscript => _currentTranscript;
  List<ChatMessage> get chatHistory => _chatHistory;
  Map<String, bool> get serverConnections => _mcpManager.serverStatus;
  bool get isProcessing => _isProcessing;

  AppProvider() {
    _llmService = LLMService(_mcpManager);
    _voiceService.addListener(_onVoiceServiceUpdate);
  }

  Future<void> initialize() async {
    try {
      await _voiceService.initialize();
      
      // Initialize MCP connections with stored tokens
      await _mcpManager.initializeWithStoredTokens();
      
      _isInitialized = true;
      notifyListeners();
    } catch (e) {
      debugPrint('App initialization error: $e');
      rethrow;
    }
  }

  Future<void> startVoiceInteraction() async {
    if (!_isInitialized || _isProcessing) return;

    _currentResponse = '';
    _currentTranscript = '';
    await _voiceService.startListening();
  }

  Future<void> stopVoiceInteraction() async {
    await _voiceService.stopListening();
  }

  void _onVoiceServiceUpdate() {
    _currentTranscript = _voiceService.currentTranscript;
    
    // When voice processing is complete, send to LLM (only once)
    if (_voiceService.state == VoiceState.processing && 
        _voiceService.lastWords.isNotEmpty &&
        !_isProcessing) {
      _processVoiceCommand(_voiceService.lastWords);
    }
    
    notifyListeners();
  }

  Future<void> _processVoiceCommand(String command) async {
    if (_isProcessing) return; // Prevent duplicate processing
    
    _isProcessing = true;
    
    try {
      // Add user message to chat history
      _chatHistory.add(ChatMessage(
        text: command,
        isUser: true,
        timestamp: DateTime.now(),
      ));
      notifyListeners();

      // Process with LLM
      final response = await _llmService.processVoiceCommand(command);
      
      _currentResponse = response;
      
      // Add assistant response to chat history
      _chatHistory.add(ChatMessage(
        text: response,
        isUser: false,
        timestamp: DateTime.now(),
      ));

      // Speak the response
      await _voiceService.speak(response);
      
    } catch (e) {
      final errorMessage = 'Sorry, I encountered an error: ${e.toString()}';
      _currentResponse = errorMessage;
      
      _chatHistory.add(ChatMessage(
        text: errorMessage,
        isUser: false,
        timestamp: DateTime.now(),
        isError: true,
      ));
      
      await _voiceService.speak(errorMessage);
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }

  Future<void> reconnectServer(String serverName) async {
    try {
      // Reconnection is handled through the auth screen
      // This method is kept for compatibility with the UI
      debugPrint('Reconnection for $serverName should be handled through authentication');
    } catch (e) {
      debugPrint('Reconnection failed for $serverName: $e');
    }
    notifyListeners();
  }

  void clearChatHistory() {
    _chatHistory.clear();
    _currentResponse = '';
    _currentTranscript = '';
    _isProcessing = false;
    _voiceService.reset();
    notifyListeners();
  }

  @override
  void dispose() {
    _voiceService.removeListener(_onVoiceServiceUpdate);
    _voiceService.dispose();
    super.dispose();
  }
}

class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final bool isError;

  ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.isError = false,
  });
}

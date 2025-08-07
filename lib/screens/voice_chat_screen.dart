import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../providers/app_provider.dart';
import '../widgets/voice_wave_animation.dart';
import '../widgets/chat_history.dart';
import '../widgets/server_status.dart';
import '../services/voice_service.dart';

class VoiceChatScreen extends StatefulWidget {
  const VoiceChatScreen({super.key});

  @override
  State<VoiceChatScreen> createState() => _VoiceChatScreenState();
}

class _VoiceChatScreenState extends State<VoiceChatScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _showServerStatus = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeApp();
    });
  }

  Future<void> _initializeApp() async {
    final appProvider = Provider.of<AppProvider>(context, listen: false);
    try {
      await appProvider.initialize();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Initialization failed: ${e.toString()}'),
            backgroundColor: Colors.red,
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: _initializeApp,
            ),
          ),
        );
      }
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Consumer<AppProvider>(
        builder: (context, appProvider, child) {
          // Auto-scroll when new messages arrive
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (appProvider.chatHistory.isNotEmpty) {
              _scrollToBottom();
            }
          });

          if (!appProvider.isInitialized) {
            return const _LoadingScreen();
          }

          return SafeArea(
            child: Stack(
              children: [
                // Main content
                Column(
                  children: [
                    // App bar
                    _buildAppBar(appProvider),
                    
                    // Chat history
                    Expanded(
                      child: ChatHistory(
                        messages: appProvider.chatHistory,
                        scrollController: _scrollController,
                      ),
                    ),
                    
                    // Current transcript display
                    if (appProvider.currentTranscript.isNotEmpty)
                      _buildTranscriptDisplay(appProvider.currentTranscript),
                    
                    // Voice interface
                    _buildVoiceInterface(appProvider),
                  ],
                ),
                
                // Server status overlay
                if (_showServerStatus)
                  Positioned(
                    top: 80,
                    left: 0,
                    right: 0,
                    child: ServerStatus(
                      serverConnections: appProvider.serverConnections,
                      onReconnect: appProvider.reconnectServer,
                    )
                        .animate()
                        .fadeIn(duration: 200.ms)
                        .slideY(begin: -0.3, end: 0),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildAppBar(AppProvider appProvider) {
    final connectedCount = appProvider.serverConnections.values
        .where((connected) => connected)
        .length;
    final totalCount = appProvider.serverConnections.length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Text(
            'Krishna',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).primaryColor,
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: () {
              setState(() {
                _showServerStatus = !_showServerStatus;
              });
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: connectedCount == totalCount
                    ? Colors.green.shade50
                    : Colors.orange.shade50,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: connectedCount == totalCount
                      ? Colors.green.shade200
                      : Colors.orange.shade200,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: connectedCount == totalCount
                          ? Colors.green
                          : Colors.orange,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$connectedCount/$totalCount',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: connectedCount == totalCount
                          ? Colors.green.shade700
                          : Colors.orange.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: () {
              appProvider.clearChatHistory();
            },
            icon: const Icon(Icons.refresh),
            tooltip: 'Clear chat',
          ),
        ],
      ),
    );
  }

  Widget _buildTranscriptDisplay(String transcript) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Row(
        children: [
          Icon(
            Icons.mic,
            color: Colors.blue.shade600,
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              transcript,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.blue.shade700,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ],
      ),
    )
        .animate()
        .fadeIn(duration: 200.ms)
        .slideY(begin: 0.3, end: 0);
  }

  Widget _buildVoiceInterface(AppProvider appProvider) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          VoiceWaveAnimation(
            state: appProvider.voiceService.state,
            confidence: appProvider.voiceService.confidence,
            soundLevel: appProvider.voiceService.soundLevel,
            onTap: () => _handleVoiceTap(appProvider),
          ),
          const SizedBox(height: 16),
          _buildActionButtons(appProvider),
        ],
      ),
    );
  }

  Widget _buildActionButtons(AppProvider appProvider) {
    final voiceState = appProvider.voiceService.state;
    
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        if (voiceState == VoiceState.speaking)
          ElevatedButton.icon(
            onPressed: () {
              appProvider.voiceService.stopSpeaking();
            },
            icon: const Icon(Icons.stop),
            label: const Text('Stop'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade400,
              foregroundColor: Colors.white,
            ),
          ),
        
        if (voiceState == VoiceState.listening)
          ElevatedButton.icon(
            onPressed: () {
              appProvider.stopVoiceInteraction();
            },
            icon: const Icon(Icons.stop),
            label: const Text('Stop Listening'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.shade400,
              foregroundColor: Colors.white,
            ),
          ),
      ],
    );
  }

  void _handleVoiceTap(AppProvider appProvider) {
    final voiceState = appProvider.voiceService.state;
    
    switch (voiceState) {
      case VoiceState.idle:
        appProvider.startVoiceInteraction();
        break;
      case VoiceState.listening:
        appProvider.stopVoiceInteraction();
        break;
      case VoiceState.speaking:
        appProvider.voiceService.stopSpeaking();
        break;
      case VoiceState.processing:
        // Do nothing during processing
        break;
      case VoiceState.error:
        appProvider.voiceService.reset();
        break;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    Theme.of(context).primaryColor,
                    Theme.of(context).primaryColor.withOpacity(0.6),
                  ],
                ),
              ),
              child: const Icon(
                Icons.smart_toy,
                color: Colors.white,
                size: 40,
              ),
            )
                .animate(onPlay: (controller) => controller.repeat())
                .scale(
                  begin: const Offset(1, 1),
                  end: const Offset(1.1, 1.1),
                  duration: 1000.ms,
                )
                .then()
                .scale(
                  begin: const Offset(1.1, 1.1),
                  end: const Offset(1, 1),
                  duration: 1000.ms,
                ),
            const SizedBox(height: 24),
            Text(
              'Initializing Krishna...',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Setting up voice recognition and MCP connections',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.grey.shade500,
              ),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: 200,
              child: LinearProgressIndicator(
                backgroundColor: Colors.grey.shade200,
                valueColor: AlwaysStoppedAnimation<Color>(
                  Theme.of(context).primaryColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

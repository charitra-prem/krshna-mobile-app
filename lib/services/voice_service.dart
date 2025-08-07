import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:permission_handler/permission_handler.dart';

enum VoiceState {
  idle,
  listening,
  processing,
  speaking,
  error,
}

class VoiceService extends ChangeNotifier {
  final SpeechToText _speechToText = SpeechToText();
  final FlutterTts _flutterTts = FlutterTts();
  
  VoiceState _state = VoiceState.idle;
  String _lastWords = '';
  String _currentTranscript = '';
  bool _isInitialized = false;
  double _confidence = 0.0;
  double _soundLevel = 0.0;
  Timer? _silenceTimer;
  
  // VAD configuration
  static const Duration _silenceThreshold = Duration(seconds: 2);
  static const double _confidenceThreshold = 0.7;

  VoiceState get state => _state;
  String get lastWords => _lastWords;
  String get currentTranscript => _currentTranscript;
  bool get isInitialized => _isInitialized;
  double get confidence => _confidence;
  double get soundLevel => _soundLevel;

  Future<void> initialize() async {
    try {
      // Request microphone permission
      final status = await Permission.microphone.request();
      if (status != PermissionStatus.granted) {
        throw Exception('Microphone permission denied');
      }

      // Initialize speech to text
      final available = await _speechToText.initialize(
        onError: _onSpeechError,
        onStatus: _onSpeechStatus,
      );

      if (!available) {
        throw Exception('Speech recognition not available');
      }

      // Initialize TTS
      await _flutterTts.setLanguage('en-US');
      await _flutterTts.setSpeechRate(0.5);
      await _flutterTts.setVolume(1.0);
      await _flutterTts.setPitch(1.0);

      // Set TTS callbacks
      _flutterTts.setStartHandler(() {
        _setState(VoiceState.speaking);
      });

      _flutterTts.setCompletionHandler(() {
        _setState(VoiceState.idle);
      });

      _flutterTts.setErrorHandler((msg) {
        print('TTS Error: $msg');
        _setState(VoiceState.error);
      });

      _isInitialized = true;
      notifyListeners();
    } catch (e) {
      print('Voice service initialization error: $e');
      _setState(VoiceState.error);
      rethrow;
    }
  }

  Future<void> startListening() async {
    if (!_isInitialized || _state == VoiceState.listening) return;

    try {
      _currentTranscript = '';
      _confidence = 0.0;
      _setState(VoiceState.listening);

      await _speechToText.listen(
        onResult: _onSpeechResult,
        listenFor: const Duration(minutes: 5),
        pauseFor: const Duration(seconds: 3),
        partialResults: true,
        localeId: 'en_US',
        onSoundLevelChange: _onSoundLevelChange,
      );
    } catch (e) {
      print('Error starting speech recognition: $e');
      _setState(VoiceState.error);
    }
  }

  Future<void> stopListening() async {
    if (_state != VoiceState.listening) return;

    _silenceTimer?.cancel();
    await _speechToText.stop();
    
    if (_currentTranscript.isNotEmpty) {
      _lastWords = _currentTranscript;
      _setState(VoiceState.processing);
    } else {
      _setState(VoiceState.idle);
    }
  }

  Future<void> speak(String text) async {
    if (!_isInitialized || text.isEmpty) return;

    try {
      await _flutterTts.stop();
      await _flutterTts.speak(text);
    } catch (e) {
      print('TTS Error: $e');
      _setState(VoiceState.error);
    }
  }

  Future<void> stopSpeaking() async {
    await _flutterTts.stop();
    if (_state == VoiceState.speaking) {
      _setState(VoiceState.idle);
    }
  }

  void _onSpeechResult(result) {
    _currentTranscript = result.recognizedWords;
    _confidence = result.confidence;
    
    // Reset silence timer on new speech
    _silenceTimer?.cancel();
    
    // Start silence detection timer
    _silenceTimer = Timer(_silenceThreshold, () {
      if (_state == VoiceState.listening && _currentTranscript.isNotEmpty) {
        stopListening();
      }
    });

    notifyListeners();
  }

  void _onSpeechError(error) {
    print('Speech recognition error: $error');
    _setState(VoiceState.error);
    _silenceTimer?.cancel();
  }

  void _onSpeechStatus(status) {
    print('Speech status: $status');
    
    if (status == 'done' || status == 'notListening') {
      if (_currentTranscript.isNotEmpty) {
        _lastWords = _currentTranscript;
        _setState(VoiceState.processing);
      } else {
        _setState(VoiceState.idle);
      }
    }
  }

  void _onSoundLevelChange(double level) {
    // Level ranges from 0.0 to 1.0
    _soundLevel = level.clamp(0.0, 1.0);
    notifyListeners();
  }

  void _setState(VoiceState newState) {
    if (_state != newState) {
      _state = newState;
      notifyListeners();
    }
  }

  void reset() {
    _silenceTimer?.cancel();
    _currentTranscript = '';
    _lastWords = '';
    _confidence = 0.0;
    _soundLevel = 0.0;
    _setState(VoiceState.idle);
  }

  @override
  void dispose() {
    _silenceTimer?.cancel();
    _speechToText.cancel();
    _flutterTts.stop();
    super.dispose();
  }
}

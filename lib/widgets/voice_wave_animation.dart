import 'package:flutter/material.dart';
import 'dart:math' as math;
import '../services/voice_service.dart';

class VoiceWaveAnimation extends StatefulWidget {
  final VoiceState state;
  final double confidence;
  final double soundLevel;
  final VoidCallback? onTap;

  const VoiceWaveAnimation({
    super.key,
    required this.state,
    this.confidence = 0.0,
    this.soundLevel = 0.0,
    this.onTap,
  });

  @override
  State<VoiceWaveAnimation> createState() => _VoiceWaveAnimationState();
}

class _VoiceWaveAnimationState extends State<VoiceWaveAnimation>
    with TickerProviderStateMixin {
  late AnimationController _waveController;
  late AnimationController _pulseController;
  late AnimationController _breatheController;

  @override
  void initState() {
    super.initState();
    
    _waveController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    
    _breatheController = AnimationController(
      duration: const Duration(milliseconds: 3000),
      vsync: this,
    );
    
    _updateAnimations();
  }

  @override
  void didUpdateWidget(VoiceWaveAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      _updateAnimations();
    }
  }

  void _updateAnimations() {
    switch (widget.state) {
      case VoiceState.idle:
        _waveController.stop();
        _pulseController.stop();
        _breatheController.repeat();
        break;
      case VoiceState.listening:
        _waveController.repeat();
        _pulseController.repeat();
        _breatheController.stop();
        break;
      case VoiceState.processing:
        _waveController.stop();
        _pulseController.repeat();
        _breatheController.stop();
        break;
      case VoiceState.speaking:
        _waveController.repeat();
        _pulseController.stop();
        _breatheController.stop();
        break;
      case VoiceState.error:
        _waveController.stop();
        _pulseController.stop();
        _breatheController.stop();
        break;
    }
  }

  @override
  void dispose() {
    _waveController.dispose();
    _pulseController.dispose();
    _breatheController.dispose();
    super.dispose();
  }

  Color _getStateColor() {
    switch (widget.state) {
      case VoiceState.idle:
        return Colors.grey.shade400;
      case VoiceState.listening:
        return Colors.blue.shade400;
      case VoiceState.processing:
        return Colors.orange.shade400;
      case VoiceState.speaking:
        return Colors.green.shade400;
      case VoiceState.error:
        return Colors.red.shade400;
    }
  }

  String _getStateText() {
    switch (widget.state) {
      case VoiceState.idle:
        return 'Tap to speak';
      case VoiceState.listening:
        return 'Listening...';
      case VoiceState.processing:
        return 'Processing...';
      case VoiceState.speaking:
        return 'Speaking...';
      case VoiceState.error:
        return 'Error occurred';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: widget.onTap,
          child: Container(
            width: 280,
            height: 280,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Background circle
                Container(
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        _getStateColor().withValues(alpha: 0.1),
                        _getStateColor().withValues(alpha: 0.05),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),

                // Breathing animation for idle state
                if (widget.state == VoiceState.idle)
                  AnimatedBuilder(
                    animation: _breatheController,
                    builder: (context, child) {
                      final breatheValue = (math.sin(_breatheController.value * 2 * math.pi) + 1) / 2;
                      return Container(
                        width: 120 + (20 * breatheValue),
                        height: 120 + (20 * breatheValue),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _getStateColor().withValues(alpha: 0.3 + (0.2 * breatheValue)),
                        ),
                      );
                    },
                  ),

                // Wave animation for listening and speaking
                if (widget.state == VoiceState.listening || widget.state == VoiceState.speaking)
                  AnimatedBuilder(
                    animation: _waveController,
                    builder: (context, child) {
                      return CustomPaint(
                        size: const Size(280, 280),
                        painter: WavePainter(
                          animationValue: _waveController.value,
                          color: _getStateColor(),
                          soundLevel: widget.soundLevel,
                          confidence: widget.confidence,
                          isListening: widget.state == VoiceState.listening,
                        ),
                      );
                    },
                  ),

                // Pulse animation for processing
                if (widget.state == VoiceState.processing)
                  AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, child) {
                      return Container(
                        width: 120 + (40 * _pulseController.value),
                        height: 120 + (40 * _pulseController.value),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _getStateColor().withValues(
                              alpha: 0.8 * (1 - _pulseController.value),
                            ),
                            width: 3,
                          ),
                        ),
                      );
                    },
                  ),

                // Central circle
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _getStateColor(),
                    boxShadow: [
                      BoxShadow(
                        color: _getStateColor().withValues(alpha: 0.4),
                        blurRadius: 20,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: Icon(
                    _getStateIcon(),
                    size: 48,
                    color: Colors.white,
                  ),
                ),

                // Confidence indicator
                if (widget.state == VoiceState.listening && widget.confidence > 0)
                  Positioned(
                    bottom: 60,
                    child: Container(
                      width: 100,
                      height: 6,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(3),
                        color: Colors.white.withValues(alpha: 0.3),
                      ),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: widget.confidence,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(3),
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),

                // Sound level indicator
                if (widget.state == VoiceState.listening && widget.soundLevel > 0)
                  Positioned(
                    bottom: 40,
                    child: Container(
                      width: 80,
                      height: 4,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2),
                        color: Colors.white.withValues(alpha: 0.2),
                      ),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: widget.soundLevel,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(2),
                            gradient: LinearGradient(
                              colors: [
                                Colors.green,
                                Colors.yellow,
                                Colors.red,
                              ],
                              stops: const [0.0, 0.7, 1.0],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        
        const SizedBox(height: 24),
        
        Text(
          _getStateText(),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: _getStateColor(),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  IconData _getStateIcon() {
    switch (widget.state) {
      case VoiceState.idle:
        return Icons.mic;
      case VoiceState.listening:
        return Icons.graphic_eq;
      case VoiceState.processing:
        return Icons.psychology;
      case VoiceState.speaking:
        return Icons.volume_up;
      case VoiceState.error:
        return Icons.error;
    }
  }
}

class WavePainter extends CustomPainter {
  final double animationValue;
  final Color color;
  final double soundLevel;
  final double confidence;
  final bool isListening;

  WavePainter({
    required this.animationValue,
    required this.color,
    required this.soundLevel,
    required this.confidence,
    required this.isListening,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    // Draw multiple wave rings
    for (int i = 0; i < 4; i++) {
      final delay = i * 0.25;
      final waveValue = (animationValue + delay) % 1.0;
      
      // Base radius with sound level influence
      final baseRadius = 60 + (i * 20);
      final soundInfluence = isListening ? (soundLevel * 30) : 0;
      final confidenceInfluence = isListening ? (confidence * 15) : 0;
      
      final radius = baseRadius + soundInfluence + confidenceInfluence + (waveValue * 40);
      
      // Create wave effect
      final path = Path();
      const waveCount = 8;
      final angleStep = (2 * math.pi) / waveCount;
      
      for (int j = 0; j <= waveCount; j++) {
        final angle = j * angleStep;
        final waveOffset = math.sin(angle * 2 + animationValue * 4 * math.pi) * 
                          (isListening ? 8 + soundLevel * 12 : 4);
        final waveRadius = radius + waveOffset;
        
        final x = center.dx + math.cos(angle) * waveRadius;
        final y = center.dy + math.sin(angle) * waveRadius;
        
        if (j == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      path.close();
      
      paint.color = color.withValues(alpha: 0.6 * (1 - waveValue) * (1 - i * 0.2));
      canvas.drawPath(path, paint);
    }

    // Draw frequency bars for speaking state
    if (!isListening) {
      _drawFrequencyBars(canvas, center, paint);
    }
  }

  void _drawFrequencyBars(Canvas canvas, Offset center, Paint paint) {
    const barCount = 12;
    const barWidth = 3.0;
    const maxBarHeight = 40.0;
    
    for (int i = 0; i < barCount; i++) {
      final angle = (i * 2 * math.pi) / barCount;
      final barHeight = maxBarHeight * 
                       (0.3 + 0.7 * math.sin(animationValue * 6 * math.pi + i * 0.5).abs());
      
      final startRadius = 70.0;
      final endRadius = startRadius + barHeight;
      
      final startX = center.dx + math.cos(angle) * startRadius;
      final startY = center.dy + math.sin(angle) * startRadius;
      final endX = center.dx + math.cos(angle) * endRadius;
      final endY = center.dy + math.sin(angle) * endRadius;
      
      paint.strokeWidth = barWidth;
      paint.color = color.withValues(alpha: 0.8);
      paint.strokeCap = StrokeCap.round;
      
      canvas.drawLine(Offset(startX, startY), Offset(endX, endY), paint);
    }
  }

  @override
  bool shouldRepaint(WavePainter oldDelegate) {
    return oldDelegate.animationValue != animationValue ||
           oldDelegate.soundLevel != soundLevel ||
           oldDelegate.confidence != confidence ||
           oldDelegate.isListening != isListening;
  }
}

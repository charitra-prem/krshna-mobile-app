import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../services/voice_service.dart';

class VoiceAnimation extends StatefulWidget {
  final VoiceState state;
  final double confidence;
  final VoidCallback? onTap;

  const VoiceAnimation({
    super.key,
    required this.state,
    this.confidence = 0.0,
    this.onTap,
  });

  @override
  State<VoiceAnimation> createState() => _VoiceAnimationState();
}

class _VoiceAnimationState extends State<VoiceAnimation>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _waveController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _waveController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );
  }

  @override
  void didUpdateWidget(VoiceAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateAnimations();
  }

  void _updateAnimations() {
    switch (widget.state) {
      case VoiceState.listening:
        _pulseController.repeat();
        _waveController.repeat();
        break;
      case VoiceState.processing:
        _pulseController.repeat();
        _waveController.stop();
        break;
      case VoiceState.speaking:
        _pulseController.repeat();
        _waveController.repeat();
        break;
      case VoiceState.idle:
      case VoiceState.error:
        _pulseController.stop();
        _waveController.stop();
        break;
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _waveController.dispose();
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
            width: 200,
            height: 200,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  _getStateColor().withOpacity(0.3),
                  _getStateColor().withOpacity(0.1),
                  Colors.transparent,
                ],
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Outer pulse ring
                if (widget.state == VoiceState.listening ||
                    widget.state == VoiceState.processing ||
                    widget.state == VoiceState.speaking)
                  AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, child) {
                      return Container(
                        width: 160 + (40 * _pulseController.value),
                        height: 160 + (40 * _pulseController.value),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _getStateColor().withOpacity(
                              0.5 * (1 - _pulseController.value),
                            ),
                            width: 2,
                          ),
                        ),
                      );
                    },
                  ),

                // Wave rings for listening state
                if (widget.state == VoiceState.listening)
                  ...List.generate(3, (index) {
                    return AnimatedBuilder(
                      animation: _waveController,
                      builder: (context, child) {
                        final delay = index * 0.3;
                        final animValue = (_waveController.value + delay) % 1.0;
                        return Container(
                          width: 120 + (60 * animValue),
                          height: 120 + (60 * animValue),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _getStateColor().withOpacity(
                                0.3 * (1 - animValue),
                              ),
                              width: 1,
                            ),
                          ),
                        );
                      },
                    );
                  }),

                // Main circle
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _getStateColor(),
                    boxShadow: [
                      BoxShadow(
                        color: _getStateColor().withOpacity(0.3),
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
                    bottom: 20,
                    child: Container(
                      width: 80,
                      height: 4,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2),
                        color: Colors.white.withOpacity(0.3),
                      ),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: widget.confidence,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(2),
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        )
            .animate(target: widget.state == VoiceState.error ? 1 : 0)
            .shake(duration: 500.ms, hz: 4),
        
        const SizedBox(height: 24),
        
        Text(
          _getStateText(),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: _getStateColor(),
            fontWeight: FontWeight.w500,
          ),
        )
            .animate()
            .fadeIn(duration: 300.ms)
            .slideY(begin: 0.3, end: 0),
      ],
    );
  }

  IconData _getStateIcon() {
    switch (widget.state) {
      case VoiceState.idle:
        return Icons.mic;
      case VoiceState.listening:
        return Icons.mic;
      case VoiceState.processing:
        return Icons.psychology;
      case VoiceState.speaking:
        return Icons.volume_up;
      case VoiceState.error:
        return Icons.error;
    }
  }
}

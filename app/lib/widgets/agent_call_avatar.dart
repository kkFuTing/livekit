import 'package:flutter/material.dart';

enum AgentAvatarMode {
  idle,
  connecting,
  listening,
  thinking,
  speaking,
  error,
}

class AgentCallAvatar extends StatefulWidget {
  const AgentCallAvatar({
    super.key,
    required this.mode,
    this.size = 132,
  });

  final AgentAvatarMode mode;
  final double size;

  @override
  State<AgentCallAvatar> createState() => _AgentCallAvatarState();
}

class _AgentCallAvatarState extends State<AgentCallAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _syncPulse();
  }

  @override
  void didUpdateWidget(covariant AgentCallAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode) {
      _syncPulse();
    }
  }

  void _syncPulse() {
    final shouldPulse = widget.mode == AgentAvatarMode.speaking ||
        widget.mode == AgentAvatarMode.listening ||
        widget.mode == AgentAvatarMode.thinking;
    if (shouldPulse && !_pulse.isAnimating) {
      _pulse.repeat();
    } else if (!shouldPulse) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  (List<Color>, Color, IconData) get _style {
    return switch (widget.mode) {
      AgentAvatarMode.error => (
          [const Color(0xFFFCA5A5), const Color(0xFFDC2626)],
          const Color(0xFFDC2626),
          Icons.error_outline,
        ),
      AgentAvatarMode.connecting => (
          [const Color(0xFF93C5FD), const Color(0xFF2563EB)],
          const Color(0xFF2563EB),
          Icons.smart_toy_outlined,
        ),
      AgentAvatarMode.thinking => (
          [const Color(0xFFFCD34D), const Color(0xFFF59E0B)],
          const Color(0xFFF59E0B),
          Icons.psychology_alt_outlined,
        ),
      AgentAvatarMode.speaking => (
          [const Color(0xFF6EE7B7), const Color(0xFF10B981)],
          const Color(0xFF10B981),
          Icons.record_voice_over_outlined,
        ),
      AgentAvatarMode.listening ||
      AgentAvatarMode.idle =>
        (
          [const Color(0xFF93AAFF), const Color(0xFF4C6FFF)],
          const Color(0xFF4C6FFF),
          Icons.smart_toy_outlined,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final (gradient, glow, icon) = _style;
    final pulseScale = widget.mode == AgentAvatarMode.speaking ? 0.14 : 0.08;

    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) {
        final t = _pulse.value;
        final ring = 1 + (t * pulseScale);

        return SizedBox(
          width: widget.size + 36,
          height: widget.size + 36,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (_pulse.isAnimating)
                Container(
                  width: widget.size * ring,
                  height: widget.size * ring,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: glow.withValues(alpha: 0.12),
                  ),
                ),
              Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: gradient,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: glow.withValues(alpha: 0.35),
                      blurRadius: 28,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Icon(icon, size: widget.size * 0.42, color: Colors.white),
              ),
            ],
          ),
        );
      },
    );
  }
}

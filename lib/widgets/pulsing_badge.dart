import 'package:flutter/material.dart';

class PulsingBadge extends StatefulWidget {
  final Widget child;
  final bool isPulsing;
  final Color pulseColor;
  final BorderRadius? borderRadius;

  const PulsingBadge({
    super.key,
    required this.child,
    this.isPulsing = true,
    this.pulseColor = const Color(0xFFEF4444),
    this.borderRadius,
  });

  @override
  State<PulsingBadge> createState() => _PulsingBadgeState();
}

class _PulsingBadgeState extends State<PulsingBadge>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.98, end: 1.05).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isPulsing) return widget.child;

    final isRoundedRect = widget.borderRadius != null;

    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Transform.scale(
          scale: _animation.value,
          child: Container(
            decoration: BoxDecoration(
              shape: isRoundedRect ? BoxShape.rectangle : BoxShape.circle,
              borderRadius: widget.borderRadius,
              boxShadow: [
                BoxShadow(
                  color: widget.pulseColor.withAlpha((70 * _animation.value).toInt()),
                  blurRadius: 8 * _animation.value,
                  spreadRadius: 1 * _animation.value,
                ),
              ],
            ),
            child: widget.child,
          ),
        );
      },
    );
  }
}

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/models/vpn_status.dart';

/// Animated central power/shield orb with pulsing radar waves and smooth state gradients.
class ConnectionOrb extends StatefulWidget {
  const ConnectionOrb({
    super.key,
    required this.state,
    required this.onPressed,
    required this.subtitle,
  });

  final VpnConnectionState state;
  final VoidCallback onPressed;
  final String subtitle;

  @override
  State<ConnectionOrb> createState() => _ConnectionOrbState();
}

class _ConnectionOrbState extends State<ConnectionOrb>
    with TickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final AnimationController _spinController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _syncAnimations();
  }

  @override
  void didUpdateWidget(covariant ConnectionOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      _syncAnimations();
    }
  }

  void _syncAnimations() {
    final isConnected = widget.state == VpnConnectionState.connected;
    final isBusy =
        widget.state == VpnConnectionState.connecting ||
        widget.state == VpnConnectionState.disconnecting;

    if (isConnected || isBusy) {
      if (!_pulseController.isAnimating) _pulseController.repeat();
    } else {
      _pulseController.stop();
      _pulseController.reset();
    }

    if (isBusy) {
      if (!_spinController.isAnimating) _spinController.repeat();
    } else {
      _spinController.stop();
      _spinController.reset();
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _spinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isConnected = widget.state == VpnConnectionState.connected;
    final isBusy =
        widget.state == VpnConnectionState.connecting ||
        widget.state == VpnConnectionState.disconnecting;
    final isError = widget.state == VpnConnectionState.error;

    final Color glowColor = isConnected
        ? AppColors.primary
        : isBusy
        ? AppColors.accent
        : isError
        ? AppColors.danger
        : AppColors.darkTextSecondary;

    final Gradient orbGradient = isConnected
        ? AppColors.connectedGradient
        : isBusy
        ? AppColors.connectingGradient
        : AppColors.disconnectedGradient;

    return GestureDetector(
      onTap: () {
        HapticFeedback.mediumImpact();
        widget.onPressed();
      },
      child: SizedBox(
        width: 240,
        height: 240,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Animated radar ripple rings when connected or connecting
            if (isConnected || isBusy)
              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, _) {
                  return CustomPaint(
                    size: const Size(240, 240),
                    painter: _PulseRingsPainter(
                      progress: _pulseController.value,
                      color: glowColor,
                    ),
                  );
                },
              ),

            // Outer static metallic ring
            Container(
              width: 178,
              height: 178,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: glowColor.withValues(alpha: isConnected ? 0.14 : 0.08),
                border: Border.all(
                  color: glowColor.withValues(alpha: isConnected ? 0.55 : 0.25),
                  width: 1.5,
                ),
              ),
            ),

            // Rotating arc while connecting/disconnecting
            if (isBusy)
              AnimatedBuilder(
                animation: _spinController,
                builder: (context, _) {
                  return Transform.rotate(
                    angle: _spinController.value * 2 * math.pi,
                    child: CustomPaint(
                      size: const Size(178, 178),
                      painter: _SpinnerArcPainter(color: AppColors.accentCyan),
                    ),
                  );
                },
              ),

            // Main tactile power orb
            AnimatedContainer(
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              width: 146,
              height: 146,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: orbGradient,
                boxShadow: [
                  BoxShadow(
                    color: glowColor.withValues(
                      alpha: isConnected ? 0.45 : 0.22,
                    ),
                    blurRadius: isConnected ? 34 : 20,
                    spreadRadius: isConnected ? 3 : 0,
                  ),
                ],
                border: Border.all(
                  color: Colors.white.withValues(
                    alpha: isConnected ? 0.35 : 0.12,
                  ),
                  width: 1.5,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isConnected
                        ? Icons.verified_user_rounded
                        : Icons.power_settings_new_rounded,
                    size: 46,
                    color: isConnected ? const Color(0xFF042016) : Colors.white,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.subtitle,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                      color: isConnected
                          ? const Color(0xFF042016).withValues(alpha: 0.85)
                          : Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PulseRingsPainter extends CustomPainter {
  _PulseRingsPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    for (int i = 0; i < 2; i++) {
      final t = (progress + i * 0.5) % 1.0;
      final radius = 78 + t * 42;
      final opacity = (1.0 - t) * 0.35;
      final paint = Paint()
        ..color = color.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PulseRingsPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

class _SpinnerArcPainter extends CustomPainter {
  _SpinnerArcPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect.deflate(2), 0, math.pi * 0.75, false, paint);
  }

  @override
  bool shouldRepaint(covariant _SpinnerArcPainter oldDelegate) =>
      oldDelegate.color != color;
}

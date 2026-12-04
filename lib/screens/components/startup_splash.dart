import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'jm_logo.dart';

/// A decorative loop accompanies real startup work without delaying navigation.
class StartupSplash extends StatefulWidget {
  const StartupSplash({super.key, required this.status});

  final String status;

  @override
  State<StartupSplash> createState() => _StartupSplashState();
}

class _StartupSplashState extends State<StartupSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _motion.stop();
      _motion.value = 0.25;
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.25),
          radius: 0.9,
          colors: [
            Color.alphaBlend(
              scheme.primary.withValues(alpha: 0.07),
              scheme.surface,
            ),
            scheme.surface,
          ],
        ),
      ),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 32,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: _reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 650),
                        curve: Curves.easeOutCubic,
                        builder: (context, entrance, child) => Opacity(
                          opacity: entrance,
                          child: Transform.translate(
                            offset: Offset(0, 14 * (1 - entrance)),
                            child: child,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ExcludeSemantics(
                              child: AnimatedBuilder(
                                animation: _motion,
                                builder: (context, child) {
                                  final drift = _reduceMotion
                                      ? 0.0
                                      : math.sin(_motion.value * math.pi * 2);
                                  return SizedBox(
                                    width: 180,
                                    height: 160,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        _pageOutline(
                                          scheme,
                                          angle: -0.16 + drift * 0.012,
                                          offset: Offset(-14, -7 - drift * 2),
                                          opacity: 0.28,
                                        ),
                                        _pageOutline(
                                          scheme,
                                          angle: 0.13 - drift * 0.012,
                                          offset: Offset(14, -3 + drift * 2),
                                          opacity: 0.45,
                                        ),
                                        DecoratedBox(
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              24,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: scheme.shadow.withValues(
                                                  alpha: 0.12,
                                                ),
                                                blurRadius: 32,
                                                offset: const Offset(0, 12),
                                              ),
                                            ],
                                          ),
                                          child: child,
                                        ),
                                      ],
                                    ),
                                  );
                                },
                                child: const JmLogo(size: 96),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'JMComic3',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontSize: 25,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 1.2,
                                color: scheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              context.l10n.tr(
                                '翻开下一页故事',
                                en: 'Your next chapter awaits',
                              ),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                                letterSpacing: 0.6,
                              ),
                            ),
                            const SizedBox(height: 48),
                            ExcludeSemantics(
                              child: SizedBox(
                                width: 112,
                                height: 3,
                                child: AnimatedBuilder(
                                  animation: _motion,
                                  builder: (context, _) => CustomPaint(
                                    painter: _StartupTrackPainter(
                                      phase: _motion.value,
                                      color: scheme.primary,
                                      trackColor: scheme.outlineVariant
                                          .withValues(alpha: 0.5),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Semantics(
                              liveRegion: true,
                              child: Text(
                                widget.status,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _pageOutline(
    ColorScheme scheme, {
    required double angle,
    required Offset offset,
    required double opacity,
  }) {
    return Transform.translate(
      offset: offset,
      child: Transform.rotate(
        angle: angle,
        child: Container(
          width: 94,
          height: 112,
          decoration: BoxDecoration(
            color: scheme.surface.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: scheme.primary.withValues(alpha: opacity),
              width: 0.8,
            ),
          ),
        ),
      ),
    );
  }
}

class _StartupTrackPainter extends CustomPainter {
  const _StartupTrackPainter({
    required this.phase,
    required this.color,
    required this.trackColor,
  });

  final double phase;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    final track = RRect.fromRectAndRadius(Offset.zero & size, radius);
    canvas.drawRRect(track, Paint()..color = trackColor);
    final position = (1 - math.cos(phase * math.pi * 2)) / 2;
    final segment = Rect.fromLTWH(
      (size.width - 28) * position,
      0,
      28,
      size.height,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(segment, radius),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_StartupTrackPainter oldDelegate) =>
      phase != oldDelegate.phase ||
      color != oldDelegate.color ||
      trackColor != oldDelegate.trackColor;
}

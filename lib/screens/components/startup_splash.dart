import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'jm_logo.dart';

/// A seamless comic page-flip startup animation with smooth stage progress
/// feedback that never delays navigation.
class StartupSplash extends StatefulWidget {
  const StartupSplash({
    super.key,
    required this.status,
    this.stage = 0,
    this.totalStages = 3,
  });

  final String status;
  final int stage;
  final int totalStages;

  @override
  State<StartupSplash> createState() => _StartupSplashState();
}

class _StartupSplashState extends State<StartupSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flip = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4800),
  );
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _flip.stop();
      _flip.value = 0.16;
    } else if (!_flip.isAnimating) {
      _flip.repeat();
    }
  }

  @override
  void dispose() {
    _flip.dispose();
    super.dispose();
  }

  double get _stageProgress {
    final stages = math.max(1, widget.totalStages);
    final current = widget.stage.clamp(0, stages - 1);
    return (current + 1) / (stages + 0.35);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final surfaceCard = isDark
        ? scheme.surfaceContainerLow
        : scheme.surfaceContainerLowest;
    final desktop = MediaQuery.sizeOf(context).width >= 720;
    final bookSize = desktop ? const Size(216, 134) : const Size(176, 112);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.32),
          radius: desktop ? 0.85 : 1.0,
          colors: [
            Color.alphaBlend(
              scheme.primary.withValues(alpha: isDark ? 0.10 : 0.07),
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
                  padding: EdgeInsets.symmetric(
                    horizontal: desktop ? 32 : 24,
                    vertical: 28,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: desktop ? 420 : 340,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ExcludeSemantics(
                            child: AnimatedBuilder(
                              animation: _flip,
                              builder: (context, logo) {
                                final phase = _flip.value;
                                // Continuous 3-cycle sine matching the 3 flips.
                                final floatY = _reduceMotion
                                    ? 0.0
                                    : math.sin(phase * math.pi * 6) * 2.0;
                                return Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Transform.translate(
                                      offset: Offset(0, floatY),
                                      child: Container(
                                        padding: const EdgeInsets.all(5),
                                        decoration: BoxDecoration(
                                          color: surfaceCard,
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          border: Border.all(
                                            color: scheme.outlineVariant
                                                .withValues(alpha: 0.75),
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: scheme.primary.withValues(
                                                alpha: isDark ? 0.14 : 0.08,
                                              ),
                                              blurRadius: 18,
                                              offset: const Offset(0, 6),
                                            ),
                                          ],
                                        ),
                                        child: logo,
                                      ),
                                    ),
                                    SizedBox(height: desktop ? 22 : 18),
                                    SizedBox(
                                      width: bookSize.width,
                                      height: bookSize.height,
                                      child: CustomPaint(
                                        painter: _ComicBookFlipPainter(
                                          progress: phase,
                                          accent: scheme.primary,
                                          pageFill: surfaceCard,
                                          pageBackFill:
                                              scheme.surfaceContainerLow,
                                          panelFill: scheme.primaryContainer
                                              .withValues(
                                                alpha: isDark ? 0.35 : 0.55,
                                              ),
                                          lineColor: scheme.outlineVariant,
                                          spineShadow: scheme.shadow.withValues(
                                            alpha: isDark ? 0.35 : 0.10,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                              child: JmLogo(size: desktop ? 56 : 48),
                            ),
                          ),
                          SizedBox(height: desktop ? 20 : 16),
                          Text(
                            'JMComic3',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontSize: desktop ? 26 : 23,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.8,
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            context.l10n.tr(
                              '翻开下一页故事',
                              en: 'Your next chapter awaits',
                            ),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                              letterSpacing: 0.3,
                            ),
                          ),
                          SizedBox(height: desktop ? 30 : 26),
                          ExcludeSemantics(
                            child: SizedBox(
                              width: desktop ? 168 : 148,
                              height: 4,
                              child: AnimatedBuilder(
                                animation: _flip,
                                builder: (context, _) => CustomPaint(
                                  painter: _SmoothProgressBarPainter(
                                    progress: _stageProgress,
                                    sweepPhase: _reduceMotion
                                        ? -1
                                        : (_flip.value * 3) % 1.0,
                                    primary: scheme.primary,
                                    highlight: isDark
                                        ? Colors.white.withValues(alpha: 0.45)
                                        : Colors.white.withValues(alpha: 0.6),
                                    track: scheme.outlineVariant.withValues(
                                      alpha: 0.55,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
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
            );
          },
        ),
      ),
    );
  }
}

/// A single continuous rounded bar showing real startup stage progress with a
/// subtle left-to-right sheen that never snaps or reverses abruptly.
class _SmoothProgressBarPainter extends CustomPainter {
  const _SmoothProgressBarPainter({
    required this.progress,
    required this.sweepPhase,
    required this.primary,
    required this.highlight,
    required this.track,
  });

  final double progress;
  final double sweepPhase;
  final Color primary;
  final Color highlight;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    final full = RRect.fromRectAndRadius(Offset.zero & size, radius);
    canvas.save();
    canvas.clipRRect(full);
    canvas.drawRect(Offset.zero & size, Paint()..color = track);

    final fillWidth = (size.width * progress.clamp(0.15, 1.0));
    final fillRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, fillWidth, size.height),
      radius,
    );
    canvas.drawRRect(fillRect, Paint()..color = primary);

    if (sweepPhase >= 0) {
      // Smooth continuous sheen travelling left-to-right across the bar.
      final sheenW = size.width * 0.36;
      final left = -sheenW + (size.width + sheenW) * sweepPhase;
      final sheenRect = Rect.fromLTWH(left, 0, sheenW, size.height);
      final gradient = LinearGradient(
        colors: [Colors.transparent, highlight, Colors.transparent],
      ).createShader(sheenRect);
      canvas.drawRect(sheenRect, Paint()..shader = gradient);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SmoothProgressBarPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      sweepPhase != oldDelegate.sweepPhase ||
      primary != oldDelegate.primary ||
      track != oldDelegate.track;
}

/// Paints a minimal open manga spread with mathematically seamless right-to-left
/// page turns: the state at t=1 of turn k matches t=0 of turn k+1 identically.
class _ComicBookFlipPainter extends CustomPainter {
  const _ComicBookFlipPainter({
    required this.progress,
    required this.accent,
    required this.pageFill,
    required this.pageBackFill,
    required this.panelFill,
    required this.lineColor,
    required this.spineShadow,
  });

  final double progress;
  final Color accent;
  final Color pageFill;
  final Color pageBackFill;
  final Color panelFill;
  final Color lineColor;
  final Color spineShadow;

  // 3 distinct page spreads cycled seamlessly (leftVariant, rightVariant).
  static const _spreads = [(0, 1), (1, 2), (2, 0)];

  @override
  void paint(Canvas canvas, Size size) {
    final scaled = progress * _spreads.length;
    final turnIndex = scaled.floor() % _spreads.length;
    final nextIndex = (turnIndex + 1) % _spreads.length;
    final rawT = scaled - scaled.floor();
    // Continuous sinusoidal ease without a dead pause, so every frame flows.
    final turnT = Curves.easeInOutSine.transform(rawT);

    final (leftNow, rightNow) = _spreads[turnIndex];
    final (leftNext, rightNext) = _spreads[nextIndex];

    final padX = 12.0;
    final topY = 18.0;
    final bottomY = size.height - 14.0;
    final spineX = size.width / 2;
    final halfW = spineX - padX;
    final pageH = bottomY - topY;

    final borderPaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    // Stacked page thickness beneath the open book.
    for (var layer = 2; layer >= 1; layer--) {
      final dy = layer * 3.2;
      final dx = layer * 2.2;
      final stackRect = RRect.fromRectAndRadius(
        Rect.fromLTRB(
          padX - dx,
          topY + dy,
          size.width - padX + dx,
          bottomY + dy,
        ),
        const Radius.circular(8),
      );
      canvas.drawRRect(stackRect, Paint()..color = pageBackFill);
      canvas.drawRRect(
        stackRect,
        Paint()
          ..color = lineColor.withValues(alpha: 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9,
      );
    }

    // Left base page: shows spread[k].left until turning sheet lands on it.
    final leftRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(padX, topY, halfW, pageH),
      topLeft: const Radius.circular(8),
      bottomLeft: const Radius.circular(8),
      topRight: const Radius.circular(2),
      bottomRight: const Radius.circular(2),
    );
    canvas.drawRRect(leftRect, Paint()..color = pageFill);
    canvas.drawRRect(leftRect, borderPaint);
    _drawComicPanels(
      canvas,
      Rect.fromLTWH(padX + 9, topY + 10, halfW - 16, pageH - 20),
      variant: leftNow,
      opacity: 1.0,
    );

    // Right underlying page: shows spread[k+1].right at full crisp opacity as
    // the turning sheet lifts away.
    final rightRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(spineX, topY, halfW, pageH),
      topRight: const Radius.circular(8),
      bottomRight: const Radius.circular(8),
      topLeft: const Radius.circular(2),
      bottomLeft: const Radius.circular(2),
    );
    canvas.drawRRect(rightRect, Paint()..color = pageFill);
    canvas.drawRRect(rightRect, borderPaint);
    _drawComicPanels(
      canvas,
      Rect.fromLTWH(spineX + 7, topY + 10, halfW - 16, pageH - 20),
      variant: rightNext,
      opacity: 1.0,
    );

    // Soft center spine groove shadow.
    final spineGradient = LinearGradient(
      colors: [Colors.transparent, spineShadow, Colors.transparent],
    ).createShader(Rect.fromLTWH(spineX - 10, topY, 20, pageH));
    canvas.drawRect(
      Rect.fromLTWH(spineX - 10, topY, 20, pageH),
      Paint()..shader = spineGradient,
    );

    // Turning sheet: front face is spread[k].right (matches right base at t=0),
    // back face is spread[k+1].left (matches left base at t=1).
    final angle = turnT * math.pi;
    final cosA = math.cos(angle);
    final sinA = math.sin(angle);
    final lift = sinA * 13.0;
    final edgeX = spineX + cosA * halfW;

    final sheetPath = Path()
      ..moveTo(spineX, topY)
      ..quadraticBezierTo(
        (spineX + edgeX) / 2,
        topY - lift,
        edgeX,
        topY - lift * 0.35,
      )
      ..lineTo(edgeX, bottomY - lift * 0.35)
      ..quadraticBezierTo((spineX + edgeX) / 2, bottomY - lift, spineX, bottomY)
      ..close();

    // Soft moving shadow cast onto the underlying page.
    if (sinA > 0.01) {
      final shadowWidth = (1 - cosA.abs()) * 20.0 + 4.0;
      final shadowLeft = cosA >= 0 ? spineX : spineX - shadowWidth;
      canvas.drawRect(
        Rect.fromLTWH(shadowLeft, topY + 1, shadowWidth, pageH - 2),
        Paint()
          ..color = spineShadow.withValues(alpha: 0.42 * sinA)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }

    final showingFront = cosA >= 0;
    canvas.drawPath(
      sheetPath,
      Paint()..color = Color.lerp(pageFill, pageBackFill, sinA * 0.35)!,
    );
    canvas.drawPath(
      sheetPath,
      Paint()
        ..color = Color.lerp(lineColor, accent, sinA * 0.7)!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );

    // Foreshortened manga panels on the turning page face.
    final faceWidth = cosA.abs() * halfW;
    if (faceWidth > 18) {
      final innerLeft = showingFront ? spineX + 7 : edgeX + 9;
      final innerWidth = math.max(0.0, faceWidth - 16);
      final innerTop = topY + 10 - lift * 0.4;
      _drawComicPanels(
        canvas,
        Rect.fromLTWH(innerLeft, innerTop, innerWidth, pageH - 20),
        variant: showingFront ? rightNow : leftNext,
        opacity: cosA.abs().clamp(0.0, 1.0),
      );
    }

    // Crisp spine line.
    canvas.drawLine(
      Offset(spineX, topY),
      Offset(spineX, bottomY),
      Paint()
        ..color = lineColor
        ..strokeWidth = 1.2,
    );
  }

  void _drawComicPanels(
    Canvas canvas,
    Rect bounds, {
    required int variant,
    required double opacity,
  }) {
    if (bounds.width <= 8 || bounds.height <= 8) return;
    final fill = Paint()
      ..color = panelFill.withValues(alpha: panelFill.a * opacity);
    final accentFill = Paint()
      ..color = accent.withValues(alpha: 0.16 * opacity);
    final stroke = Paint()
      ..color = lineColor.withValues(alpha: 0.75 * opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    void box(Rect rect, {bool tinted = false}) {
      final rr = RRect.fromRectAndRadius(rect, const Radius.circular(3));
      canvas.drawRRect(rr, tinted ? accentFill : fill);
      canvas.drawRRect(rr, stroke);
    }

    const gap = 4.0;
    final w = bounds.width;
    final h = bounds.height;
    final l = bounds.left;
    final t = bounds.top;

    switch (variant) {
      case 0:
        final topH = h * 0.46;
        box(Rect.fromLTWH(l, t, w, topH), tinted: true);
        final botY = t + topH + gap;
        final botH = h - topH - gap;
        final leftW = w * 0.44;
        box(Rect.fromLTWH(l, botY, leftW, botH));
        box(Rect.fromLTWH(l + leftW + gap, botY, w - leftW - gap, botH));
        break;
      case 1:
        final colW = (w - gap) * 0.52;
        box(Rect.fromLTWH(l, t, colW, h), tinted: true);
        final rightX = l + colW + gap;
        final rightW = w - colW - gap;
        final halfH = (h - gap) / 2;
        box(Rect.fromLTWH(rightX, t, rightW, halfH));
        box(Rect.fromLTWH(rightX, t + halfH + gap, rightW, halfH));
        break;
      default:
        final row1 = h * 0.30;
        final row2 = h * 0.34;
        box(Rect.fromLTWH(l, t, w, row1));
        box(Rect.fromLTWH(l, t + row1 + gap, w, row2), tinted: true);
        box(
          Rect.fromLTWH(
            l,
            t + row1 + row2 + gap * 2,
            w,
            math.max(0, h - row1 - row2 - gap * 2),
          ),
        );
        break;
    }
  }

  @override
  bool shouldRepaint(_ComicBookFlipPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      accent != oldDelegate.accent ||
      pageFill != oldDelegate.pageFill ||
      lineColor != oldDelegate.lineColor;
}

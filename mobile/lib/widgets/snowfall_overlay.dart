import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

class SnowfallOverlay extends StatefulWidget {
  final bool enabled;
  final bool isDark;
  final int flakeCount;
  final bool paused;
  final int fps;

  const SnowfallOverlay({
    super.key,
    required this.enabled,
    required this.isDark,
    this.flakeCount = 34,
    this.paused = false,
    this.fps = 60,
  });

  @override
  State<SnowfallOverlay> createState() => _SnowfallOverlayState();
}

class _SnowfallOverlayState extends State<SnowfallOverlay>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<int> _frameTick = ValueNotifier<int>(0);
  final math.Random _rng = math.Random(42);

  late List<_SnowParticle> _particles;
  Duration _lastPaintTime = Duration.zero;

  @override
  void initState() {
    super.initState();
    _particles = _generateParticles(widget.flakeCount);
    _ticker = createTicker(_onTick);
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant SnowfallOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.flakeCount != widget.flakeCount) {
      _particles = _generateParticles(widget.flakeCount);
    }
    if (oldWidget.enabled != widget.enabled ||
        oldWidget.paused != widget.paused) {
      _syncTicker();
    }
  }

  void _syncTicker() {
    final shouldRun = widget.enabled && !widget.paused;
    if (shouldRun && !_ticker.isActive) {
      _lastPaintTime = Duration.zero;
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _ticker.stop();
      _lastPaintTime = Duration.zero;
    }
  }

  List<_SnowParticle> _generateParticles(int count) {
    return List.generate(count, (i) {

      final kind = i % 5 == 0 ? 1 : (i % 3 == 0 ? 2 : 0);
      return _SnowParticle(
        x: _rng.nextDouble(),
        y: _rng.nextDouble(),
        speedY: 0.045 + _rng.nextDouble() * 0.065,
        phase: _rng.nextDouble() * math.pi * 2,
        phaseSpeed: 0.8 + _rng.nextDouble() * 1.1,
        driftAmp: 0.008 + _rng.nextDouble() * 0.014,
        radius: kind == 2
            ? 3.2 + _rng.nextDouble() * 2.6
            : 1.6 + _rng.nextDouble() * 2.2,
        opacity: kind == 1
            ? 0.38 + _rng.nextDouble() * 0.35
            : 0.28 + _rng.nextDouble() * 0.42,
        rotation: _rng.nextDouble() * math.pi,
        rotSpeed: (_rng.nextBool() ? 1 : -1) * (0.4 + _rng.nextDouble() * 0.8),
        kind: kind,
      );
    });
  }

  void _onTick(Duration elapsed) {
    if (!widget.enabled || widget.paused) return;

    final minStepUs = (1000000 / widget.fps.clamp(10, 120)).round();
    if (_lastPaintTime != Duration.zero &&
        (elapsed - _lastPaintTime).inMicroseconds < minStepUs) {
      return;
    }

    final rawDt = _lastPaintTime == Duration.zero
        ? 1.0 / widget.fps
        : (elapsed - _lastPaintTime).inMicroseconds / 1000000.0;
    final dt = rawDt.clamp(0.0, 0.05);
    _lastPaintTime = elapsed;

    for (final p in _particles) {
      p.y += p.speedY * dt;
      p.phase += p.phaseSpeed * dt;
      p.rotation += p.rotSpeed * dt;
      if (p.y > 1.05) {
        p.y = -0.05;
        p.x = _rng.nextDouble();
      }
    }

    _frameTick.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frameTick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return const SizedBox.shrink();

    return Positioned.fill(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _SnowPainter(
              particles: _particles,
              isDark: widget.isDark,
              repaint: _frameTick,
            ),
            isComplex: true,
            willChange: !widget.paused,
          ),
        ),
      ),
    );
  }
}

class _SnowParticle {
  double x;
  double y;
  final double speedY;
  double phase;
  final double phaseSpeed;
  final double driftAmp;
  final double radius;
  final double opacity;
  double rotation;
  final double rotSpeed;
  final int kind;

  _SnowParticle({
    required this.x,
    required this.y,
    required this.speedY,
    required this.phase,
    required this.phaseSpeed,
    required this.driftAmp,
    required this.radius,
    required this.opacity,
    required this.rotation,
    required this.rotSpeed,
    required this.kind,
  });
}

class _SnowPainter extends CustomPainter {
  final List<_SnowParticle> particles;
  final bool isDark;

  final Paint _fillPaint = Paint()..style = PaintingStyle.fill;
  final Paint _linePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 1.1;

  _SnowPainter({
    required this.particles,
    required this.isDark,
    required Listenable repaint,
  }) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final snowBase = isDark ? const Color(0xFFE6F2FF) : const Color(0xFF7FA6C9);
    final goldBase = isDark ? const Color(0xFFF2C97D) : const Color(0xFFD4A03E);

    for (final p in particles) {
      final dx = (p.x + math.sin(p.phase) * p.driftAmp) * size.width;
      final dy = p.y * size.height;

      if (p.kind == 1) {

        _fillPaint.color = goldBase.withValues(alpha: p.opacity * 0.25);
        canvas.drawCircle(Offset(dx, dy), p.radius * 2.1, _fillPaint);
        _fillPaint.color = goldBase.withValues(alpha: p.opacity);
        canvas.drawCircle(Offset(dx, dy), p.radius * 0.9, _fillPaint);
      } else if (p.kind == 2) {

        _linePaint.color = snowBase.withValues(alpha: p.opacity);
        final r = p.radius;
        for (int k = 0; k < 3; k++) {
          final a = p.rotation + k * (math.pi / 3);
          final cx = math.cos(a) * r;
          final cy = math.sin(a) * r;
          canvas.drawLine(
            Offset(dx - cx, dy - cy),
            Offset(dx + cx, dy + cy),
            _linePaint,
          );
        }
      } else {
  
        _fillPaint.color = snowBase.withValues(alpha: p.opacity);
        canvas.drawCircle(Offset(dx, dy), p.radius, _fillPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SnowPainter oldDelegate) {
    return oldDelegate.isDark != isDark || oldDelegate.particles != particles;
  }
}
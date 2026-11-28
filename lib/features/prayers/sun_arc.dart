import 'dart:math' as math;

import 'package:flutter/material.dart';

/// One point on the day's arc.
class SunArcPoint {
  const SunArcPoint({
    required this.label,
    required this.time,
    this.done = false,
    this.next = false,
  });
  final String label;
  final DateTime time;
  final bool done;
  final bool next;
}

/// The day drawn as the sun's path: prayers sit on the arc at their real
/// time (Fajr where the day starts, Isha where it ends) and a sun marks now.
/// The day reads in the text direction — right to left in Arabic.
class SunArc extends StatelessWidget {
  const SunArc({
    super.key,
    required this.points,
    required this.now,
    this.height = 170,
  });

  final List<SunArcPoint> points;
  final DateTime now;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _SunArcPainter(
          points: points,
          now: now,
          rtl: Directionality.of(context) == TextDirection.rtl,
          track: scheme.outlineVariant,
          done: scheme.primary,
          pending: scheme.surface,
          pendingBorder: scheme.outline,
          sun: const Color(0xFFF5A623),
          label: text.labelSmall!.copyWith(color: scheme.onSurfaceVariant),
          strongLabel: text.labelMedium!.copyWith(
            color: scheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
          textDirection: Directionality.of(context),
        ),
      ),
    );
  }
}

class _SunArcPainter extends CustomPainter {
  _SunArcPainter({
    required this.points,
    required this.now,
    required this.rtl,
    required this.track,
    required this.done,
    required this.pending,
    required this.pendingBorder,
    required this.sun,
    required this.label,
    required this.strongLabel,
    required this.textDirection,
  });

  final List<SunArcPoint> points;
  final DateTime now;
  final bool rtl;
  final Color track, done, pending, pendingBorder, sun;
  final TextStyle label, strongLabel;
  final TextDirection textDirection;

  /// Position on a quadratic curve for t in [0, 1] along the day.
  Offset _at(Size size, double t) {
    final x0 = rtl ? size.width - 22 : 22.0;
    final x1 = rtl ? 22.0 : size.width - 22;
    final base = size.height - 26;
    const top = 34.0;
    final ctrl = Offset(size.width / 2, top - (base - top));
    final a = Offset(x0, base), b = Offset(x1, base);
    final u = 1 - t;
    return a * (u * u) + ctrl * (2 * u * t) + b * (t * t);
  }

  double _t(DateTime time, DateTime start, DateTime end) {
    final span = end.difference(start).inSeconds;
    if (span <= 0) return 0;
    return (time.difference(start).inSeconds / span).clamp(0.0, 1.0);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final start = points.first.time, end = points.last.time;
    final base = size.height - 26;

    // Horizon.
    final horizon = Paint()
      ..color = track
      ..strokeWidth = 1;
    for (var x = 8.0; x < size.width - 8; x += 8) {
      canvas.drawLine(Offset(x, base + 6), Offset(x + 4, base + 6), horizon);
    }

    // The whole arc, then the part of the day already lived.
    final path = Path(), lived = Path();
    final nowT = _t(now, start, end);
    for (var i = 0; i <= 60; i++) {
      final p = _at(size, i / 60);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      if (i / 60 <= nowT) {
        i == 0 ? lived.moveTo(p.dx, p.dy) : lived.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = track,
    );
    if (now.isAfter(start)) {
      canvas.drawPath(
        lived,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round
          ..color = sun,
      );
    }

    // Prayers, labelled above their point.
    for (final point in points) {
      final p = _at(size, _t(point.time, start, end));
      if (point.next) {
        canvas.drawCircle(p, 15, Paint()..color = sun.withValues(alpha: .25));
      }
      canvas.drawCircle(
        p,
        point.next ? 9 : 7,
        Paint()
          ..color = point.done
              ? done
              : point.next
              ? sun
              : pending,
      );
      if (!point.done && !point.next) {
        canvas.drawCircle(
          p,
          7,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = pendingBorder,
        );
      }
      final painter = TextPainter(
        text: TextSpan(
          text: point.label,
          style: point.next ? strongLabel : label,
        ),
        textDirection: textDirection,
        maxLines: 1,
      )..layout(maxWidth: 90);
      final dx = (p.dx - painter.width / 2).clamp(
        2.0,
        size.width - painter.width - 2,
      );
      painter.paint(canvas, Offset(dx, p.dy - painter.height - 12));
    }

    // The sun now — only between Fajr and Isha.
    if (now.isAfter(start) && now.isBefore(end)) {
      final p = _at(size, nowT);
      canvas.drawCircle(p, 11, Paint()..color = sun.withValues(alpha: .35));
      canvas.drawCircle(p, 6, Paint()..color = sun);
      final rays = Paint()
        ..color = sun
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4;
        final d = Offset(math.cos(a), math.sin(a));
        canvas.drawLine(p + d * 13, p + d * 17, rays);
      }
    }
  }

  @override
  bool shouldRepaint(_SunArcPainter old) =>
      old.now.minute != now.minute ||
      old.points != points ||
      old.rtl != rtl ||
      old.track != track ||
      old.done != done;
}

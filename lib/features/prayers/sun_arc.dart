import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:ramadan_assistant/core/extensions/context_extensions.dart';

/// One prayer on the day's arc.
class SunArcPoint {
  const SunArcPoint({
    required this.label,
    required this.time,
    this.timeLabel,
    this.icon,
    this.done = false,
    this.next = false,
  });
  final String label;
  final DateTime time;

  /// The time as the app shows it (locale digits, AM/PM); hidden when null.
  final String? timeLabel;
  final IconData? icon;
  final bool done;
  final bool next;
}

/// The day drawn as the sun's real path. The horizon is sunset: Maghrib sits
/// on it, Dhuhr near the top, Fajr and Isha below it in twilight. Every
/// prayer is placed at its real time, the lived part of the day is shaded
/// in grey, and the sun (a crescent after dark) marks now. No hue: only the
/// prayers marked as prayed (checkboxes) carry the tint.
/// Names and times sit in their own row under the horizon so nothing
/// overlaps the curve. The day reads in the text direction.
class SunArc extends StatelessWidget {
  const SunArc({
    super.key,
    required this.points,
    required this.now,
    this.height = 196,
  });

  final List<SunArcPoint> points;
  final DateTime now;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final text = theme.textTheme;
    return Semantics(
      label: points
          .map((p) => '${p.label} ${p.timeLabel ?? ''}${p.done ? ' ✓' : ''}')
          .join('، '),
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _SunArcPainter(
              points: points,
              now: now,
              rtl: Directionality.of(context) == TextDirection.rtl,
              colors: _ArcColors(
                horizon: scheme.outlineVariant,
                track: scheme.onSurface.withValues(alpha: dark ? .22 : .16),
                done: scheme.primary,
                onDone: scheme.onPrimary,
                pending: dark ? scheme.surfaceContainerHighest : scheme.surface,
                pendingIcon: scheme.onSurfaceVariant,
                // Now is marked in the label colour, the lived part in grey.
                sun: scheme.onSurface,
                sunText: context.ramadanTheme.textPrimary,
                onSun: scheme.surface,
                dawn: scheme.onSurfaceVariant,
                // Below the horizon: the palette's own tint, not a blue patch.
                night: scheme.surfaceContainerHighest,
                card: context.ramadanTheme.cardSurface,
              ),
              label: text.labelSmall!.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.2,
              ),
              strongLabel: text.labelMedium!.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
              textDirection: Directionality.of(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _ArcColors {
  const _ArcColors({
    required this.horizon,
    required this.track,
    required this.done,
    required this.onDone,
    required this.pending,
    required this.pendingIcon,
    required this.sun,
    required this.sunText,
    required this.onSun,
    required this.dawn,
    required this.night,
    required this.card,
  });
  final Color horizon, track, done, onDone, pending, pendingIcon;
  final Color sun, sunText, onSun, dawn, night;

  /// The card behind the arc, which the next prayer's halo is mixed onto.
  final Color card;

  @override
  bool operator ==(Object other) =>
      other is _ArcColors &&
      other.horizon == horizon &&
      other.track == track &&
      other.done == done &&
      other.pending == pending &&
      other.sun == sun &&
      other.sunText == sunText &&
      other.onSun == onSun &&
      other.night == night &&
      other.card == card;

  @override
  int get hashCode => Object.hash(
    horizon,
    track,
    done,
    pending,
    sun,
    sunText,
    onSun,
    night,
    card,
  );
}

class _SunArcPainter extends CustomPainter {
  _SunArcPainter({
    required this.points,
    required this.now,
    required this.rtl,
    required this.colors,
    required this.label,
    required this.strongLabel,
    required this.textDirection,
  });

  final List<SunArcPoint> points;
  final DateTime now;
  final bool rtl;
  final _ArcColors colors;
  final TextStyle label, strongLabel;
  final TextDirection textDirection;

  static const _side = 22.0;
  static const _labelsHeight = 40.0;
  static const _marker = 13.0;

  late double _horizon, _amplitude, _width;
  late DateTime _from, _to, _sunrise, _sunset;

  /// Sunset is Maghrib; noon is Dhuhr; sunrise mirrors sunset around noon.
  void _setUp(Size size) {
    _width = size.width;
    _horizon = size.height - _labelsHeight - 30;
    _amplitude = _horizon - 26;
    final fajr = points.first.time, isha = points.last.time;
    final dhuhr = points.length >= 2 ? points[1].time : fajr;
    _sunset = points.length >= 4 ? points[3].time : isha;
    _sunrise = dhuhr.subtract(_sunset.difference(dhuhr));
    if (!_sunrise.isAfter(fajr)) {
      _sunrise = fajr.add(const Duration(minutes: 75));
    }
    _from = fajr.subtract(const Duration(minutes: 45));
    _to = isha.add(const Duration(minutes: 45));
  }

  double _x(DateTime time) {
    final span = _to.difference(_from).inSeconds;
    final t = span <= 0
        ? 0.0
        : (time.difference(_from).inSeconds / span).clamp(0.0, 1.0);
    final usable = _width - _side * 2;
    return rtl ? _width - _side - t * usable : _side + t * usable;
  }

  /// Height of the sun: a sine over daylight, a shallow dip in twilight.
  double _y(DateTime time) {
    final day = _sunset.difference(_sunrise).inSeconds;
    if (day <= 0) return _horizon;
    final phase = time.difference(_sunrise).inSeconds / day;
    final altitude = math.sin(math.pi * phase.clamp(-0.5, 1.5));
    return _horizon - _amplitude * (altitude < 0 ? altitude * .32 : altitude);
  }

  Offset _at(DateTime time) => Offset(_x(time), _y(time));

  DateTime _lerp(double t) => _from.add(
    Duration(seconds: (_to.difference(_from).inSeconds * t).round()),
  );

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    _setUp(size);

    // The curve, sampled finely so it stays smooth on wide screens.
    const steps = 120;
    final curve = Path();
    for (var i = 0; i <= steps; i++) {
      final p = _at(_lerp(i / steps));
      i == 0 ? curve.moveTo(p.dx, p.dy) : curve.lineTo(p.dx, p.dy);
    }
    final left = math.min(_x(_from), _x(_to));
    final right = math.max(_x(_from), _x(_to));

    // Daylight above the horizon, twilight below it.
    final area = Path.from(curve)
      ..lineTo(_x(_to), _horizon)
      ..lineTo(_x(_from), _horizon)
      ..close();
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, size.width, _horizon));
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            colors.sun.withValues(alpha: .26),
            colors.sun.withValues(alpha: .02),
          ],
        ).createShader(Rect.fromLTRB(0, 0, size.width, _horizon)),
    );
    canvas.restore();
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, _horizon, size.width, size.height));
    canvas.drawPath(area, Paint()..color = colors.night.withValues(alpha: .28));
    canvas.restore();

    // Horizon.
    canvas.drawLine(
      Offset(left - 8, _horizon),
      Offset(right + 8, _horizon),
      Paint()
        ..color = colors.horizon
        ..strokeWidth = 1,
    );

    // The rest of the day, then the part already lived.
    canvas.drawPath(
      curve,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = colors.track,
    );
    final lived = now.isAfter(_from);
    if (lived) {
      final end = now.isBefore(_to) ? now : _to;
      final livedPath = Path();
      final count =
          (steps *
                  (end.difference(_from).inSeconds /
                      _to.difference(_from).inSeconds))
              .ceil()
              .clamp(1, steps);
      for (var i = 0; i <= count; i++) {
        final time = i == count ? end : _lerp(i / steps);
        final p = _at(time);
        i == 0 ? livedPath.moveTo(p.dx, p.dy) : livedPath.lineTo(p.dx, p.dy);
      }
      final shaderRect = Rect.fromLTRB(left, 0, right, size.height);
      canvas.drawPath(
        livedPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(
            begin: rtl ? Alignment.centerRight : Alignment.centerLeft,
            end: rtl ? Alignment.centerLeft : Alignment.centerRight,
            colors: [colors.dawn, colors.sun, colors.sun, colors.dawn],
            stops: const [0, .3, .7, 1],
          ).createShader(shaderRect),
      );
    }

    // "Now": a sun by day, a crescent in twilight.
    if (now.isAfter(_from) && now.isBefore(_to)) {
      final p = _at(now);
      canvas.drawLine(
        p,
        Offset(p.dx, _horizon),
        Paint()
          ..color = colors.sun.withValues(alpha: .35)
          ..strokeWidth = 1,
      );
      final daylight = now.isAfter(_sunrise) && now.isBefore(_sunset);
      if (daylight) {
        _drawSun(canvas, p);
      } else {
        _drawMoon(canvas, p);
      }
    }

    // Prayers on the curve.
    for (final point in points) {
      _drawMarker(canvas, _at(point.time), point);
    }

    _drawLabels(canvas, size);
  }

  void _drawSun(Canvas canvas, Offset p) {
    canvas.drawCircle(
      p,
      20,
      Paint()
        ..shader = RadialGradient(
          colors: [
            colors.sun.withValues(alpha: .45),
            colors.sun.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: p, radius: 20)),
    );
    canvas.drawCircle(p, 7, Paint()..color = colors.sun);
    final rays = Paint()
      ..color = colors.sun
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(p + d * 11, p + d * 15, rays);
    }
  }

  void _drawMoon(Canvas canvas, Offset p) {
    canvas.drawCircle(
      p,
      16,
      Paint()..color = colors.dawn.withValues(alpha: .2),
    );
    final moon = Path()..addOval(Rect.fromCircle(center: p, radius: 8));
    final bite = Path()
      ..addOval(Rect.fromCircle(center: p + const Offset(4, -3), radius: 7));
    canvas.drawPath(
      Path.combine(PathOperation.difference, moon, bite),
      Paint()..color = colors.dawn,
    );
  }

  void _drawMarker(Canvas canvas, Offset p, SunArcPoint point) {
    if (point.next) {
      // Opaque, so the curve and the night shading stop at its edge.
      canvas.drawCircle(
        p,
        _marker + 7,
        Paint()
          ..color = Color.alphaBlend(
            colors.sun.withValues(alpha: .22),
            colors.card,
          ),
      );
    }
    final fill = point.done
        ? colors.done
        : point.next
        ? colors.sun
        : colors.pending;
    canvas.drawCircle(p, _marker, Paint()..color = fill);
    if (!point.done && !point.next) {
      canvas.drawCircle(
        p,
        _marker,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = colors.track.withValues(alpha: .9),
      );
    }
    final icon = point.done ? Icons.check_rounded : point.icon;
    if (icon == null) return;
    final glyph = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          inherit: false,
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: 15,
          // Card-coloured ink on the label-coloured sun.
          color: point.done
              ? colors.onDone
              : point.next
              ? colors.onSun
              : colors.pendingIcon,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    glyph.paint(canvas, p - Offset(glyph.width / 2, glyph.height / 2));
  }

  /// Name and time under each prayer, kept apart so they never collide:
  /// shrunk if all five can't fit, then pushed apart in reading order and
  /// pulled back inside the card.
  void _drawLabels(Canvas canvas, Size size) {
    const gap = 8.0, edge = 2.0;
    List<TextPainter> layout(double scale) => [
      for (final point in points)
        TextPainter(
          text: TextSpan(
            children: [
              TextSpan(
                text: point.label,
                style: point.next ? strongLabel : label,
              ),
              if (point.timeLabel != null)
                TextSpan(
                  text: '\n${point.timeLabel}',
                  style: label.copyWith(
                    color: point.next ? colors.sunText : null,
                    fontWeight: point.next ? FontWeight.w700 : null,
                  ),
                ),
            ],
          ),
          textAlign: TextAlign.center,
          textDirection: textDirection,
          textScaler: TextScaler.linear(scale),
          maxLines: 2,
        )..layout(),
    ];
    var painters = layout(1);
    double total(List<TextPainter> list) =>
        list.fold(0.0, (sum, p) => sum + p.width) + gap * (list.length - 1);
    final room = size.width - edge * 2;
    if (total(painters) > room) {
      painters = layout((room / total(painters)).clamp(0.6, 1.0) * .98);
    }

    // Visual (left-to-right) order.
    final order = List.generate(points.length, (i) => i)
      ..sort((a, b) => _x(points[a].time).compareTo(_x(points[b].time)));
    final c = [for (final i in order) _x(points[i].time)];
    final w = [for (final i in order) painters[i].width];
    double need(int k) => (w[k - 1] + w[k]) / 2 + gap;
    // Inside the card on the left, then apart going right…
    c[0] = math.max(c[0], edge + w[0] / 2);
    for (var k = 1; k < c.length; k++) {
      c[k] = math.max(c[k], c[k - 1] + need(k));
    }
    // …then back inside on the right, apart going left.
    c[c.length - 1] = math.min(c.last, size.width - edge - w.last / 2);
    for (var k = c.length - 1; k > 0; k--) {
      c[k - 1] = math.min(c[k - 1], c[k] - need(k));
    }

    final top = size.height - _labelsHeight;
    for (var k = 0; k < order.length; k++) {
      final painter = painters[order[k]];
      painter.paint(canvas, Offset(c[k] - painter.width / 2, top));
    }
  }

  @override
  bool shouldRepaint(_SunArcPainter old) =>
      old.now.minute != now.minute ||
      old.points != points ||
      old.rtl != rtl ||
      old.colors != colors ||
      old.label != label;
}

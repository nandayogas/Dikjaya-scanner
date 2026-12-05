import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../app/live_data.dart';
import 'theme.dart';

String hms(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}';

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(14)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: Dk.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Dk.surface2),
        ),
        child: child,
      );
}

class StatusRow extends StatelessWidget {
  const StatusRow(this.label, this.value, this.color, {super.key});
  final String label, value;
  final Color color;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 10),
          SizedBox(
              width: 82,
              child: Text(label, style: const TextStyle(color: Dk.muted))),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
      );
}

class Pill extends StatelessWidget {
  const Pill(this.text, this.color, {super.key});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: color.withAlpha(40),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withAlpha(120)),
        ),
        child: Text(text, style: TextStyle(color: color, fontSize: 11.5)),
      );
}

/// Gauge busur. [value] null = N/A: busur nilai tidak digambar.
class Gauge extends StatelessWidget {
  const Gauge({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.unit,
    this.decimals = 0,
    this.big = false,
  });
  final String label, unit;
  final double? value;
  final double min, max;
  final int decimals;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final v = value;
    final frac = v == null ? 0.0 : ((v - min) / (max - min)).clamp(0.0, 1.0);
    return AspectRatio(
      aspectRatio: big ? 1.35 : 1.0,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: frac),
        duration: const Duration(milliseconds: 350),
        builder: (context, f, _) => CustomPaint(
          painter: _GaugePainter(f, v != null),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(v == null ? 'N/A' : v.toStringAsFixed(decimals),
                    style: TextStyle(
                        fontSize: big ? 40 : 20,
                        fontWeight: FontWeight.w700,
                        color: v == null ? Dk.muted : Dk.text)),
                Text(unit, style: const TextStyle(color: Dk.muted, fontSize: 12)),
                const SizedBox(height: 2),
                Text(label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Dk.pink, fontSize: 11)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter(this.frac, this.hasValue);
  final double frac;
  final bool hasValue;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.min(size.width, size.height) / 2 - 8;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: r);
    const start = 0.75 * math.pi, sweep = 1.5 * math.pi;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..color = Dk.surface2;
    canvas.drawArc(rect, start, sweep, false, track);
    if (hasValue && frac > 0) {
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round
        ..shader = const SweepGradient(
          startAngle: start,
          endAngle: start + sweep,
          colors: [Dk.maroon, Dk.pink],
        ).createShader(rect);
      canvas.drawArc(rect, start, sweep * frac, false, p);
    }
  }

  @override
  bool shouldRepaint(_GaugePainter o) => o.frac != frac || o.hasValue != hasValue;
}

/// Grafik dari sampel nyata. Tanpa sampel tidak ada garis dan tidak ada animasi.
class SampleChart extends StatelessWidget {
  const SampleChart({super.key, required this.samples, required this.unit});
  final List<Sample> samples;
  final String unit;

  @override
  Widget build(BuildContext context) {
    if (samples.length < 2) {
      return Center(
        child: Text('Menunggu sampel nyata dari ECU (${samples.length})',
            style: const TextStyle(color: Dk.muted)),
      );
    }
    return CustomPaint(
        size: Size.infinite, painter: _ChartPainter(List.of(samples), unit));
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter(this.s, this.unit);
  final List<Sample> s;
  final String unit;

  void _label(Canvas c, String t, Offset o) {
    final tp = TextPainter(
        text: TextSpan(text: t, style: const TextStyle(color: Dk.muted, fontSize: 10)),
        textDirection: TextDirection.ltr)
      ..layout();
    tp.paint(c, o);
  }

  @override
  void paint(Canvas canvas, Size size) {
    var lo = s.map((e) => e.v).reduce(math.min);
    var hi = s.map((e) => e.v).reduce(math.max);
    if (hi - lo < 1e-9) {
      lo -= 1;
      hi += 1;
    }
    const left = 42.0, pad = 6.0;
    final w = size.width - left - pad, h = size.height - pad * 2;
    final t0 = s.first.t.millisecondsSinceEpoch.toDouble();
    final t1 = s.last.t.millisecondsSinceEpoch.toDouble();
    final span = math.max(1.0, t1 - t0);
    final grid = Paint()
      ..color = Dk.surface2
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = pad + h * i / 3;
      canvas.drawLine(Offset(left, y), Offset(size.width - pad, y), grid);
      _label(canvas, (hi - (hi - lo) * i / 3).toStringAsFixed(1), Offset(0, y - 6));
    }
    final path = Path();
    for (var i = 0; i < s.length; i++) {
      final x = left + w * (s[i].t.millisecondsSinceEpoch - t0) / span;
      final y = pad + h * (1 - (s[i].v - lo) / (hi - lo));
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Dk.pink);
  }

  @override
  bool shouldRepaint(_ChartPainter o) => true;
}

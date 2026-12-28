import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/auth_client.dart';

const appleKeys = [
  'Healthy',
  'Anthracnose',
  'Black Pox',
  'Powdery Mildew',
  'uncertain',
];
const appleColors = [
  Color(0xff139677),
  Color(0xffd34a60),
  Color(0xff268ad4),
  Color(0xffe49925),
  Color(0xff899aaa),
];
int countAt(Json r, int k) =>
    k == 4 ? r['uncertain_count'] : r['disease_counts'][appleKeys[k]];
num? share(Json r) =>
    r['quality_status'] == 'ok' ? r['apple_assessment']['ratio'] : null;
String percent(num? v) => v == null ? '—' : '${(v * 100).toStringAsFixed(2)}%';

class AppleRing extends CustomPainter {
  AppleRing(this.row);
  final Json row;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..strokeWidth = 14
      ..style = PaintingStyle.stroke;
    final box = (Offset.zero & size).deflate(9);
    final n = row['detected_count'] as int;
    if (n == 0) {
      canvas.drawOval(box, p..color = appleColors.last);
      return;
    }
    var angle = -math.pi / 2;
    for (int k = 0; k < 5; k++) {
      final arc = 2 * math.pi * countAt(row, k) / n;
      canvas.drawArc(box, angle, arc, false, p..color = appleColors[k]);
      angle += arc;
    }
  }

  @override
  bool shouldRepaint(AppleRing old) => old.row != row;
}

enum PlotKind { ratio, diseases, volume }

class ApplePlot extends StatelessWidget {
  const ApplePlot(this.rows, this.index, this.kind, this.onSelect, {super.key});
  final List<Json> rows;
  final int index;
  final PlotKind kind;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (c, box) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (tap) {
          final i = ((tap.localPosition.dx - 42) / (box.maxWidth - 57) * 24)
              .round();
          onSelect(i.clamp(0, rows.length - 1));
        },
        child: CustomPaint(
          size: Size(box.maxWidth, 182),
          painter: _Plot(rows, index, kind, Theme.of(c).colorScheme.onSurface),
        ),
      );
    },
  );
}

class _Plot extends CustomPainter {
  _Plot(this.rows, this.index, this.kind, this.ink);
  final List<Json> rows;
  final int index;
  final PlotKind kind;
  final Color ink;
  @override
  void paint(Canvas canvas, Size size) {
    final ratio = kind == PlotKind.ratio, bars = kind == PlotKind.volume;
    final keys = kind == PlotKind.diseases ? [1, 2, 3] : [0];
    double? value(Json r, int k) {
      if (bars) return (r['detected_count'] as int).toDouble();
      if (r['quality_status'] != 'ok') return null;
      return ratio ? (share(r)?.toDouble()) : countAt(r, k).toDouble();
    }

    var high = ratio ? 0.2 : 4.0;
    for (final r in rows) {
      for (final k in keys) {
        high = math.max(high, value(r, k) ?? 0.0);
      }
    }
    high = ratio ? (high * 5).ceil() / 5 : (high / 4).ceil() * 4.0;
    final w = size.width - 57, h = size.height - 42;
    double x(num i) => 42 + w * i / 24;
    double y(double n) => 12 + h * (1 - n / high);
    void label(String s, double right, double cy) {
      final t = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(color: ink, fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      t.paint(canvas, Offset(right - t.width, cy - t.height / 2));
    }

    final p = Paint()..strokeWidth = 1;
    for (int j = 0; j <= 4; j++) {
      final n = high * j / 4;
      label(ratio ? '${(100 * n).round()}%' : '${n.round()}', 34, y(n));
      canvas.drawLine(
        Offset(x(0), y(n)),
        Offset(x(24), y(n)),
        p..color = ink.withValues(alpha: .13),
      );
      label('${j * 18}h', x(j * 6) + 9, size.height - 11);
    }
    if (ratio) {
      for (final v in [.05, .15]) {
        for (double i = 0; i < w; i += 8) {
          canvas.drawLine(
            Offset(42 + i, y(v)),
            Offset(46 + i, y(v)),
            p..color = v == .05 ? appleColors[3] : appleColors[1],
          );
        }
      }
    }
    canvas.drawLine(
      Offset(x(index), 8),
      Offset(x(index), y(0)),
      p..color = ink.withValues(alpha: .5),
    );
    for (final k in keys) {
      Offset? last;
      final color = appleColors[k];
      for (int i = 0; i < rows.length; i++) {
        final n = value(rows[i], k);
        if (n == null) {
          last = null;
          continue;
        }
        final point = Offset(x(rows[i]['simulated_minutes'] / 180), y(n));
        p.color = color;
        if (bars) {
          p.color = i == index ? appleColors[2] : color;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTRB(
                point.dx - w / 72,
                point.dy,
                point.dx + w / 72,
                y(0),
              ),
              const Radius.circular(2),
            ),
            p,
          );
        } else {
          if (last != null) canvas.drawLine(last, point, p..strokeWidth = 2);
          canvas.drawCircle(point, i == index ? 4 : 2, p);
        }
        last = point;
      }
    }
  }

  @override
  bool shouldRepaint(_Plot old) =>
      old.rows != rows ||
      old.index != index ||
      old.ink != ink ||
      old.kind != kind;
}

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/auth_client.dart';

const airColor = Color(0xff1983d0);
const targetColor = Color(0xff09966f);
const fruitColors = [
  Color(0xff31965a),
  Color(0xffefbc32),
  Color(0xffdd7926),
  Color(0xffb94444),
  Color(0xff92a4b5),
];
const stages = [
  'unripe_count',
  'ripe_count',
  'overripe_count',
  'rotten_count',
  'uncertain_count',
];

class HistoryChart extends StatelessWidget {
  const HistoryChart(
    this.rows,
    this.selected,
    this.onSelect, {
    super.key,
    required this.temperature,
  });
  final List<Json> rows;
  final int selected;
  final ValueChanged<int> onSelect;
  final bool temperature;
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: LayoutBuilder(
      builder: (c, box) {
        void select(double x) {
          final minute = ((x - 38) / (box.maxWidth - 52)).clamp(0, 1) * 4320;
          int best = 0;
          for (int i = 1; i < rows.length; i++) {
            if ((rows[i]['simulated_minutes'] - minute).abs() <
                (rows[best]['simulated_minutes'] - minute).abs()) {
              best = i;
            }
          }
          onSelect(best);
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (e) => select(e.localPosition.dx),
          onHorizontalDragUpdate: (e) => select(e.localPosition.dx),
          child: CustomPaint(
            size: Size(box.maxWidth, 168),
            painter: _Plot(
              rows,
              selected,
              temperature,
              Theme.of(c).brightness == Brightness.dark
                  ? Colors.white70
                  : const Color(0xff506879),
            ),
          ),
        );
      },
    ),
  );
}

class _Plot extends CustomPainter {
  _Plot(this.rows, this.focus, this.temp, this.ink);
  final List<Json> rows;
  final int focus;
  final bool temp;
  final Color ink;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width - 52, h = size.height - 38;
    final temps = rows.expand(
      (r) => [r['air_temperature'] as num, r['new_target'] as num],
    );
    final low = temp ? temps.reduce(math.min).floorToDouble() : 0.0;
    final high = temp
        ? math.max(low + 1, temps.reduce(math.max).ceilToDouble())
        : 100.0;
    double x(num m) => 38 + w * m / 4320;
    double y(num v) => 10 + h * (high - v) / (high - low);
    double time(Json row) => x(row['simulated_minutes']);
    void label(String s, double dx, double dy) {
      final text = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            color: ink,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, Offset(dx - text.width / 2, dy - text.height / 2));
    }

    final grid = Paint()..color = ink.withValues(alpha: .18);
    for (int j = 0; j <= 4; j++) {
      final value = low + (high - low) * j / 4;
      label(
        temp
            ? value.toStringAsFixed((high - low) % 2 == 0 ? 1 : 2)
            : '${value.toInt()}%',
        17,
        y(value),
      );
      canvas.drawLine(Offset(38, y(value)), Offset(38 + w, y(value)), grid);
    }
    for (int j = 0; j <= 4; j++) {
      label('${18 * j}h', x(1080 * j), size.height - 11);
    }
    if (temp) {
      for (final item in [
        ('new_target', targetColor),
        ('air_temperature', airColor),
      ]) {
        final paint = Paint()
          ..color = item.$2
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round;
        Offset point(Json r) => Offset(time(r), y(r[item.$1]));
        for (int i = 0; i < rows.length; i++) {
          final r = rows[i];
          if (i > 0 &&
              r['elapsed_seconds'] - rows[i - 1]['elapsed_seconds'] == 5) {
            final prev = point(rows[i - 1]), next = point(r);
            if (item.$1 == 'new_target') {
              final corner = Offset(next.dx, prev.dy);
              canvas.drawLine(prev, corner, paint);
              canvas.drawLine(corner, next, paint);
            } else {
              canvas.drawLine(prev, next, paint);
            }
          }
          canvas.drawCircle(point(r), i == focus ? 4 : 1.9, paint);
        }
      }
    } else {
      for (final row in rows) {
        final n = row['detected_count'] as int;
        if (n == 0) continue;
        double total = 0;
        for (int i = 0; i < stages.length; i++) {
          final top = total + 100 * (row[stages[i]] as int) / n;
          canvas.drawRect(
            Rect.fromLTRB(
              time(row) - w / 65,
              y(top),
              time(row) + w / 65,
              y(total),
            ),
            Paint()..color = fruitColors[i],
          );
          total = top;
        }
      }
    }
    final dx = time(rows[focus]);
    canvas.drawLine(
      Offset(dx, 5),
      Offset(dx, 15 + h),
      Paint()
        ..color = ink.withValues(alpha: .55)
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_Plot old) =>
      old.rows != rows ||
      old.focus != focus ||
      old.temp != temp ||
      old.ink != ink;
}

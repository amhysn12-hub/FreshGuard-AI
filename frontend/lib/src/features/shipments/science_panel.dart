import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/auth_client.dart';
import '../../theme/app_theme.dart';
import '../settings/preferences.dart';

const _colors = [
  Color(0xff16836a),
  Color(0xff287edf),
  Color(0xff9160cc),
  Color(0xffd46a28),
];
const _keys = ['M', 'V', 'G', 'H'];

class SciencePanel extends StatelessWidget {
  const SciencePanel(
    this.rows,
    this.index,
    this.select,
    this.action, {
    super.key,
  });
  final List<Json> rows;
  final int index;
  final ValueChanged<int> select;
  final String action;

  @override
  Widget build(BuildContext context) {
    final fahrenheit = PreferencesScope.useFahrenheit(context);
    String deg(num n) => fahrenheit
        ? '${(n * 1.8 + 32).toStringAsFixed(2)}°F'
        : '${n.toStringAsFixed(2)}°C';
    final delta = fahrenheit ? '0.036°F' : '0.02°C';
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    String t(String a, String b) => ar ? a : b;
    final s = rows[index]['science'] as Json;
    final factors = s['factors'] as Json;
    final names = [
      t('النضوج الموزون', 'Weighted ripeness'),
      t('سرعة النضوج', 'Ripening rate'),
      t('خطر نفاد العمر الأخضر', 'Green life risk'),
      t('الخطر الحراري', 'Heat risk'),
    ];
    String pct(num? v) => v == null ? '—' : '${(100 * v).toStringAsFixed(1)}%';
    final hours = s['green_hours'] as num?;
    final speed = s['velocity'] as num?;
    final dominant = _keys.indexOf(s['dominant'] ?? '');
    final hue = context.accent;
    final title = TextStyle(
      fontWeight: FontWeight.w800,
      fontSize: 17,
      color: context.ink,
    );
    final note = TextStyle(color: context.subtle, fontSize: 12);
    Widget card(List<Widget> children) => Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: context.panel,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    Widget chart(bool life) => Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(
        builder: (c, b) {
          void seek(double x) {
            final target = (x - 34) / (b.maxWidth - 50) * 4320;
            var best = 0;
            for (var i = 1; i < rows.length; i++) {
              if ((rows[i]['simulated_minutes'] - target).abs() <
                  (rows[best]['simulated_minutes'] - target).abs()) {
                best = i;
              }
            }
            select(best);
          }

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => seek(d.localPosition.dx),
            onHorizontalDragUpdate: (d) => seek(d.localPosition.dx),
            child: CustomPaint(
              key: ValueKey(life ? "life-plot" : "factor-plot"),
              size: Size(b.maxWidth, 154),
              painter: _Curves(rows, index, life, context.subtle),
            ),
          );
        },
      ),
    );
    return Column(
      children: [
        card([
          Text(
            t('العمر الأخضر المقدّر', 'Estimated green life'),
            key: const ValueKey('green-life'),
            style: title,
          ),
          Text(
            hours == null
                ? '—'
                : t(
                    '${hours.toStringAsFixed(1)} ساعة',
                    '${hours.toStringAsFixed(1)} hours',
                  ),
            style: TextStyle(
              fontSize: 25,
              color: hue,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            t(
              'وسيط الوقت المتبقي قبل بدء النضوج للحبات الخضراء، من عمر ابتدائي افتراضي عند ${deg(14)}.',
              'Median time to ripening for green fruit, based on simulated starting ages at ${deg(14)}.',
            ),
            style: note,
          ),
          const SizedBox(height: 12),
          chart(true),
          Text(
            t(
              'المحور الأفقي وقت الرحلة، والعمودي الساعات المتبقية.',
              'Trip hours on the horizontal axis, remaining hours on the vertical axis.',
            ),
            style: note,
          ),
        ]),
        card([
          Text(
            t('تغيّر عوامل التبريد', 'Cooling factors'),
            key: const ValueKey('factors'),
            style: title,
          ),
          Text(
            t(
              'الساعة ${rows[index]["simulated_minutes"] ~/ 60} من الرحلة',
              'Trip hour ${rows[index]["simulated_minutes"] ~/ 60}',
            ),
            style: note,
          ),
          const SizedBox(height: 8),
          chart(false),
          for (int j = 0; j < 4; j++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(Icons.circle, size: 11, color: _colors[j]),
                  const SizedBox(width: 8),
                  Expanded(child: Text(names[j])),
                  Text(
                    pct(factors[_keys[j]]),
                    style: TextStyle(
                      color: context.ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          if (speed != null)
            Text(
              t(
                'تغيّر النضوج خلال 12 ساعة · ${(100 * speed).toStringAsFixed(2)} نقطة مئوية/ساعة',
                '12 h trend · ${(100 * speed).toStringAsFixed(2)} percentage points/h',
              ),
              style: note,
            ),
          const SizedBox(height: 10),
          DecoratedBox(
            decoration: BoxDecoration(
              color: context.tint,
              borderRadius: BorderRadius.circular(14),
            ),
            child: ExpansionTile(
              key: const ValueKey('explain'),
              tilePadding: const EdgeInsets.symmetric(horizontal: 10),
              childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              shape: const Border(),
              collapsedShape: const Border(),
              title: Text(
                t('تحليل قرار التبريد', 'Cooling decision'),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: context.ink,
                ),
              ),
              subtitle: Text(
                action,
                style: TextStyle(color: hue, fontSize: 13),
              ),
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (s['override'] == true)
                      Text(
                        t(
                          'حماية الحرارة لها الأولوية على حساب العوامل.',
                          'Temperature protection overrides the score.',
                        ),
                      )
                    else if (s['score'] == null)
                      Text(
                        t(
                          'لا توجد قراءات كافية لتعديل الهدف.',
                          'Insufficient readings for a target change.',
                        ),
                      )
                    else ...[
                      Text(
                        t(
                          'مؤشر الحاجة للتبريد · ${pct(s["score"])}',
                          'Cooling demand · ${pct(s["score"])}',
                        ),
                      ),
                      if (dominant >= 0)
                        Text(
                          t(
                            'أعلى مساهمة · ${names[dominant]}',
                            'Largest contributor · ${names[dominant]}',
                          ),
                        ),
                      Text(
                        t(
                          'الهدف المحسوب · ${deg(s["proposed_target"])}',
                          'Proposed · ${deg(s["proposed_target"])}',
                        ),
                      ),
                      if (s['action'] == 'stable' ||
                          s['action'] == 'confirming')
                        Text(
                          t(
                            'يبقى الهدف السابق إذا كان الفرق أقل من $delta أو بانتظار التأكيد.',
                            'The previous target holds within $delta or pending confirmation.',
                          ),
                          style: note,
                        ),
                      const Divider(),
                      Text(
                        t(
                          'الوزن الفعلي ← المساهمة',
                          'Effective weight → contribution',
                        ),
                        style: note,
                      ),
                      for (int i = 0; i < 4; i++)
                        Row(
                          children: [
                            Expanded(child: Text(names[i], style: note)),
                            Text(
                              '${pct(s["weights"][_keys[i]])} → ${pct(s["contributions"][_keys[i]])}',
                              textDirection: TextDirection.ltr,
                              style: note,
                            ),
                          ],
                        ),
                    ],
                    Text(
                      t(
                        'الهدف المطبّق · ${deg(rows[index]["new_target"])}',
                        'Applied · ${deg(rows[index]["new_target"])}',
                      ),
                      style: TextStyle(color: hue, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ]),
      ],
    );
  }
}

class _Curves extends CustomPainter {
  _Curves(this.rows, this.index, this.life, this.ink);
  final List<Json> rows;
  final int index;
  final bool life;
  final Color ink;
  @override
  void paint(Canvas c, Size size) {
    final w = size.width - 50, h = size.height - 38;
    double x(num minutes) => 34 + w * minutes / 4320;
    final peak = life
        ? rows
              .map(
                (r) =>
                    (r['science']?['green_hours'] as num?)?.toDouble() ?? 0.0,
              )
              .fold<double>(1, math.max)
        : 1.0;
    final high = life ? (peak / 4).ceil() * 4.0 : 1.0;
    final grid = Paint()..color = ink.withValues(alpha: .18);
    void label(String s, double x, double y) {
      final text = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(color: ink, fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(c, Offset(x - text.width / 2, y - text.height / 2));
    }

    for (int j = 0; j < 5; j++) {
      final y = 10 + h * (1 - j / 4);
      label(life ? '${(high * j / 4).round()}' : '${25 * j}%', 15, y);
      c.drawLine(Offset(34, y), Offset(34 + w, y), grid);
      label('${18 * j}h', x(j * 1080), size.height - 10);
    }
    for (int j = 0; j < (life ? 1 : 4); j++) {
      final pen = Paint()
        ..strokeWidth = 2.3
        ..strokeCap = StrokeCap.round
        ..color = _colors[life ? 0 : j];
      Offset? prev;
      for (int i = 0; i < rows.length; i++) {
        final row = rows[i], s = row['science'];
        final num? v = s == null
            ? null
            : (life ? s['green_hours'] : s['factors'][_keys[j]]);
        if (v == null) {
          prev = null;
          continue;
        }
        final point = Offset(
          x(row['simulated_minutes']),
          10 + h * (1 - v / high),
        );
        if (prev != null &&
            row['elapsed_seconds'] - rows[i - 1]['elapsed_seconds'] == 5) {
          c.drawLine(prev, point, pen);
        }
        c.drawCircle(point, index == i ? 4 : 1.5, pen);
        prev = point;
      }
    }
    final cursor = x(rows[index]['simulated_minutes']);
    c.drawLine(
      Offset(cursor, 5),
      Offset(cursor, 15 + h),
      Paint()
        ..color = ink.withValues(alpha: .55)
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_Curves old) =>
      rows != old.rows ||
      index != old.index ||
      life != old.life ||
      ink != old.ink;
}

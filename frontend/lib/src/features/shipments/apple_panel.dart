import 'package:flutter/material.dart';

import '../../core/auth_client.dart';
import '../../theme/app_theme.dart';
import 'apple_charts.dart';

String applePercent(Json r) => percent(share(r));

class ApplePanel extends StatelessWidget {
  const ApplePanel({
    super.key,
    required this.rows,
    required this.index,
    required this.alarms,
    required this.report,
    required this.onSelect,
  });
  final List<Json> rows, alarms;
  final int index;
  final Json? report;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    String t(String a, String e) => ar ? a : e;
    final r = rows[index], a = r['apple_assessment'] as Json;
    final status = a['status'] as String;
    final names = [
      t('سليم ظاهريًا', 'Visually healthy'),
      t('الأنثراكنوز · Anthracnose', 'Anthracnose'),
      t('الجدري الأسود · Black Pox', 'Black Pox'),
      t('البياض الدقيقي · Powdery Mildew', 'Powdery Mildew'),
      t('غير مؤكد', 'Uncertain'),
    ];
    String message(String key) => switch (key) {
      'observe' => t('لم تُرصد أعراض', 'No visible signs detected'),
      'watch' => t('راجع علامات الاشتباه', 'Check visible signs'),
      'review' => t('الشحنة تحتاج إلى فحص', 'Inspection requested'),
      'priority' => t('أولوية مرتفعة للفحص', 'Prioritize inspection'),
      'worker' => t('توقف التحليل', 'Analysis stopped'),
      _ => t('بيانات غير كافية للتقييم', 'Insufficient visual evidence'),
    };
    Color color(String key) => switch (key) {
      'observe' => appleColors[0],
      'watch' => appleColors[3],
      'review' => Colors.deepOrange,
      'priority' => appleColors[1],
      _ => appleColors[4],
    };
    String hour(num sec) => '${sec * 3 ~/ 5} ${t("ساعة", "h")}';
    Widget line(String k, Object v, [Color? dot]) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          if (dot != null) ...[
            Icon(Icons.circle, size: 11, color: dot),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(k, style: TextStyle(color: context.subtle)),
          ),
          const SizedBox(width: 8),
          Flexible(
            fit: FlexFit.loose,
            child: Text(
              '$v',
              textAlign: TextAlign.end,
              style: TextStyle(fontWeight: FontWeight.bold, color: context.ink),
            ),
          ),
        ],
      ),
    );
    Widget box(String title, List<Widget> children, {bool? open, String? id}) {
      final heading = Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: context.ink,
        ),
      );
      return Container(
        key: ValueKey(id ?? title),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: context.panel,
          border: Border.all(color: context.line),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: open == null
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      heading,
                      const SizedBox(height: 10),
                      ...children,
                    ],
                  ),
                )
              : ExpansionTile(
                  initiallyExpanded: open,
                  title: heading,
                  shape: const Border(),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
        ),
      );
    }

    Widget plot(PlotKind k) =>
        ApplePlot(rows, index, k, onSelect, key: ValueKey(k.name));
    final summary = report;
    final first = rows
        .where((x) => share(x) != null && share(x)! > 0)
        .firstOrNull;
    final last = rows.last;
    final n = r['detected_count'];
    final unknown = status == 'unknown';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        box(t('سلامة المنتج', 'Product safety'), [
          Row(
            children: [
              Icon(Icons.shield_outlined, color: color(status)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message(status),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: context.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!unknown)
            LinearProgressIndicator(
              value: share(r)?.toDouble() ?? 0,
              color: color(status),
              minHeight: 6,
              borderRadius: BorderRadius.circular(9),
            ),
          line(
            t('سليم ظاهريًا', 'Visually healthy'),
            countAt(r, 0),
            appleColors[0],
          ),
          line(t('مشتبه بإصابته', 'Flagged'), a['suspected'], appleColors[1]),
          line(names.last, r['uncertain_count'], appleColors[4]),
          Text(
            t(
              'تقييم بصري للحبات الظاهرة. يلزم فحص لتأكيد الإصابة.',
              'Visual screening of visible apples. Inspect to confirm disease.',
            ),
            style: TextStyle(fontSize: 12, color: context.subtle),
          ),
        ], id: 'apple-health'),
        box(
          t('تطوّر نسبة الاشتباه', 'Flagged share over time'),
          [
            line(hour(r['elapsed_seconds']), applePercent(r)),
            plot(PlotKind.ratio),
            Text(
              t(
                'الخطّان المتقطعان عند 5% و15% للمراجعة في المحاكاة. اضغط على الرسم لعرض الصورة.',
                'Dashed lines mark 5% and 15% simulation thresholds. Tap to view a frame.',
              ),
            ),
          ],
          open: true,
          id: 'apple-trend',
        ),
        box(
          t('توزيع الحالات', 'Visual distribution'),
          [
            Center(
              child: CustomPaint(
                painter: AppleRing(r),
                child: SizedBox.square(
                  dimension: 138,
                  child: Center(
                    child: Text(
                      '$n',
                      style: TextStyle(
                        fontSize: 29,
                        fontWeight: FontWeight.bold,
                        color: context.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            for (int k = 0; k < 5; k++)
              line(names[k], countAt(r, k), appleColors[k]),
          ],
          open: false,
          id: 'apple-ring',
        ),
        box(
          t('تطوّر مؤشرات الأمراض', 'Disease indicators'),
          [
            plot(PlotKind.diseases),
            for (int k = 1; k <= 3; k++)
              line(names[k], countAt(r, k), appleColors[k]),
          ],
          open: false,
          id: 'apple-types',
        ),
        box(
          t('عدد الحبات المكتشفة', 'Visible detections'),
          [plot(PlotKind.volume), line(hour(r['elapsed_seconds']), n)],
          open: false,
          id: 'apple-count',
        ),
        box(
          t('لماذا اتخذ النظام هذا القرار؟', 'Why this decision?'),
          [
            line(t('الحبات المصنّفة', 'Classified'), a['known']),
            line(t('علامات اشتباه', 'Flagged'), a['suspected']),
            if (!unknown)
              line(
                t('النسبة بين المصنّفة', 'Share of classified'),
                applePercent(r),
              ),
            Text(switch (status) {
              'priority' => t(
                'بلغت النسبة 15% أو أكثر لقراءتين متتاليتين.',
                'At least 15% in two successive readings.',
              ),
              'review' => t(
                'بلغت النسبة 5% أو أكثر لقراءتين متتاليتين.',
                'At least 5% in two successive readings.',
              ),
              'watch' => t(
                'ظهرت علامات، ولم يتحقق شرط التصعيد لقراءتين متتاليتين.',
                'Signs observed. Two consecutive readings are required for escalation.',
              ),
              'observe' => t(
                'لم تظهر علامات في الحبات المصنّفة. استمر بالمراقبة.',
                'No flags among classified apples. Continue monitoring.',
              ),
              _ => t(
                'نحتاج 20 حبة مصنّفة على الأقل وتغطية 80% من الكشف. تحقّق من وضوح الصورة.',
                'Check the view. At least 20 classified apples and 80% coverage are required.',
              ),
            }),
          ],
          open: false,
          id: 'apple-why',
        ),
        box(t('النضوج والتبريد', 'Ripeness and cooling'), [
          Text(t('غير متاح حاليًا للتفاح', 'Currently unavailable for apples')),
        ]),
        box(t('تنبيهات الرحلة', 'Trip alerts'), [
          if (alarms.isEmpty) Text(t('لا توجد تنبيهات', 'No alerts')),
          for (final alert in alarms.reversed)
            Builder(
              builder: (c) {
                final k = (alert['type'] as String).replaceFirst('apple_', '');
                final i = rows.indexWhere(
                  (r) => r['elapsed_seconds'] == alert['start_second'],
                );
                return ListTile(
                  key: ValueKey('alert-${alert["start_second"]}'),
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.notifications_outlined, color: color(k)),
                  title: Text(message(k)),
                  subtitle: Text(hour(alert['start_second'])),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: i < 0 ? null : () => onSelect(i),
                );
              },
            ),
        ]),
        if (summary != null)
          box(t('ملخص الرحلة', 'Trip summary'), [
            line(
              t('آخر تقييم', 'Final assessment'),
              message(last['apple_assessment']['status']),
            ),
            line(
              t('أعلى أولوية', 'Highest priority'),
              message(summary['highest']),
            ),
            line(
              t('العدد في البداية والنهاية', 'First / last count'),
              '${rows.first["detected_count"]} / ${last["detected_count"]}',
            ),
            line(t('أعلى نسبة', 'Peak share'), percent(summary['peak'])),
            line(t('النسبة النهائية', 'Final share'), applePercent(last)),
            line(
              t('القراءات الصالحة', 'Usable frames'),
              '${summary["usable_frames"]} / ${rows.length}',
            ),
            line(
              t('أول اشتباه', 'First flag'),
              first == null ? '—' : hour(first['elapsed_seconds']),
            ),
            line(t('عدد التنبيهات', 'Alerts'), alarms.length),
            for (int k = 0; k < 5; k++)
              line(names[k], countAt(last, k), appleColors[k]),
            Text(
              t('التوصية النهائية', 'Final recommendation'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(switch (last['apple_assessment']['status']) {
              'observe' => t('استمر بالمراقبة', 'Continue monitoring'),
              'unknown' => t('تحقق من وضوح المشهد', 'Check camera visibility'),
              final String s => message(s),
              _ => '—',
            }),
            Text(
              t(
                'محاكاة بصرية تحتاج إلى تحقق ميداني.',
                'Simulated observations require on-site verification.',
              ),
            ),
          ], id: 'apple-report'),
      ],
    );
  }
}

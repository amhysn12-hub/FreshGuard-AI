import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show Uint8List;

import '../../core/auth_client.dart';
import '../../core/session_sync.dart';
import '../../theme/app_theme.dart';
import '../settings/preferences.dart';
import 'server_shipments.dart';
import 'monitor_charts.dart';
import 'apple_panel.dart';
import 'science_panel.dart';

class MonitorDashboard extends StatefulWidget {
  const MonitorDashboard(this.server, this.shipment, {super.key});
  final ServerShipments server;
  final Json shipment;
  @override
  State<MonitorDashboard> createState() => _DashboardState();
}

class _DashboardState extends State<MonitorDashboard> {
  String get root => '/shipments/${widget.shipment["id"]}/monitoring';
  String pick(String ar, String en) =>
      Localizations.localeOf(context).languageCode == 'ar' ? ar : en;
  Json? data;
  List<Json> rows = [];
  int? chosen;
  int get index => chosen ?? rows.length - 1;
  Uint8List? image;
  int? loaded;
  int generation = 0;
  bool failed = false, busy = false, frameFailed = false;
  final camera = GlobalKey();
  Timer? replay;
  @override
  void initState() {
    super.initState();
    widget.server.session.watch(root, SessionSync.notifications, refresh);
  }

  @override
  void dispose() {
    replay?.cancel();
    widget.server.session.unwatch(root);
    super.dispose();
  }

  Future<void> refresh({bool start = false}) async {
    if (busy || widget.server.closed) return;
    if (!start && data?['status'] == 'completed' && !failed) {
      if (frameFailed) await loadFrame();
      return;
    }
    setState(() => busy = true);
    try {
      if (start) await widget.server.send('POST', '$root/start');
      final next = await widget.server.send('GET', root);
      if (!mounted) return;
      setState(() {
        data = next;
        failed = false;
        rows = (next['readings'] as List).cast<Json>();
        if (index >= rows.length) chosen = null;
      });
      if (rows.isNotEmpty && loaded != rows[index]['elapsed_seconds']) {
        await loadFrame();
      }
    } on AuthFailure catch (e) {
      if (mounted && e.code != 'superseded') setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> loadFrame() async {
    final v = ++generation;
    final sec = rows[index]['elapsed_seconds'] as int;
    if (loaded == sec) {
      if (frameFailed) setState(() => frameFailed = false);
      return;
    }
    setState(() => frameFailed = false);
    try {
      final r = await widget.server.send('GET', '$root/frames/$sec');
      if (mounted && generation == v) {
        setState(() {
          image = r['bytes'];
          loaded = sec;
        });
      }
    } on AuthFailure {
      if (mounted && generation == v) setState(() => frameFailed = true);
    }
  }

  void select(int? i, {bool playing = false}) {
    if (!playing) {
      replay?.cancel();
      replay = null;
    }
    setState(() => chosen = i);
    unawaited(loadFrame());
  }

  void play() {
    if (replay != null) {
      select(index);
      return;
    }
    if (index == rows.length - 1) select(0);
    replay = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (index == rows.length - 1 || frameFailed) {
        select(index);
        return;
      }
      if (loaded == rows[index]['elapsed_seconds']) {
        select(index + 1, playing: true);
      }
    });
    setState(() {});
  }

  String reason(String? key) => switch (key) {
    'warming_up' => pick('جمع القراءات الأولية', 'Collecting samples'),
    'confirming' => pick('بانتظار قراءة تأكيدية', 'Awaiting confirmation'),
    'ripeness' => pick(
      'تعديل حسب عوامل التبريد',
      'Adjusted for cooling demand',
    ),
    'uncertain' || 'too_few' || 'quality' => pick(
      'تعليق القرار البصري لضعف القراءة',
      'Visual decision paused',
    ),
    'heat_emergency' || 'hot' => pick('ارتفاع الحرارة', 'High temperature'),
    'cold_guard' ||
    'cold' => pick('حماية من البرودة الزائدة', 'Cold protection'),
    'fault' => pick('انقطاع التبريد', 'Cooling interrupted'),
    'damage' => pick('ارتفاع الاشتباه بالتلف', 'Suspected damage'),
    'warm_exposure' => pick('تعرض حراري متراكم', 'Warm exposure'),
    'cold_exposure' => pick('تعرض للبرودة', 'Cold exposure'),
    'rapid' => pick('تسارع النضوج', 'Rapid ripening'),
    'worker' => pick('توقف التحليل', 'Analysis stopped'),
    'camera' => pick('غياب الكشف', 'No detection'),
    _ => pick('ثبات الحرارة المستهدفة', 'Target unchanged'),
  };
  Widget card(String title, List<Widget> children, {Key? key}) => Container(
    key: key,
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      border: Border.all(color: context.line),
      color: context.panel,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 17,
            color: context.ink,
          ),
        ),
        const SizedBox(height: 10),
        ...children,
      ],
    ),
  );
  Widget label(String title, String value, {Color? color}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        if (color != null) ...[
          Icon(Icons.circle, size: 11, color: color),
          const SizedBox(width: 7),
        ],
        Expanded(
          child: Text(title, style: TextStyle(color: context.subtle)),
        ),
        Text(
          value,
          style: TextStyle(color: context.ink, fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
  String deg(num n) => PreferencesScope.useFahrenheit(context)
      ? '${(n * 1.8 + 32).toStringAsFixed(2)}°F'
      : '${n.toStringAsFixed(2)}°C';
  String hour(Json row) => '${row["simulated_minutes"] ~/ 60} h';
  Widget metric(String title, String value, Color color) => Expanded(
    child: Column(
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
        FittedBox(
          child: Text(
            value,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 26,
            ),
          ),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final apple = widget.shipment['product'] == 'apple';
    final fahrenheit = PreferencesScope.useFahrenheit(context);
    final status = data?['status'];
    final done = status == 'completed';
    final r = rows.isEmpty ? null : rows[index];
    final summary = data?['report'] as Json?;
    final names = [
      pick('غير ناضج', 'Unripe'),
      pick('ناضج', 'Ripe'),
      pick('مفرط النضوج', 'Overripe'),
      pick('مشتبه بتلفه', 'Suspected damage'),
      pick('غير مؤكد', 'Uncertain'),
    ];
    final alarms = (data?['alerts'] as List? ?? []).cast<Json>();
    final code = widget.shipment['code'];
    return Scaffold(
      appBar: AppBar(
        title: Text(pick('مراقبة الشحنة', 'Shipment monitoring')),
        actions: [
          IconButton(
            onPressed: busy ? null : refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        code,
                        style: TextStyle(
                          color: context.ink,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: context.tint,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Text(
                          done
                              ? pick('تقرير المحاكاة', 'Simulation report')
                              : pick('محاكاة', 'Simulation'),
                          style: TextStyle(
                            color: context.accent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (failed)
                    Text(
                      pick(
                        'تعذّر التحديث. ستتم إعادة المحاولة تلقائيًا.',
                        'Update failed. Retrying automatically.',
                      ),
                    ),
                  if (data == null && busy) const LinearProgressIndicator(),
                  if (status == 'idle')
                    card(
                      apple
                          ? pick('مراقبة التفاح', 'Apple monitoring')
                          : pick('مراقبة الموز', 'Banana monitoring'),
                      [
                        Text(
                          pick(
                            'دقيقتان تحاكيان رحلة 72 ساعة. يشاهد الطرفان الجلسة نفسها.',
                            'Two minutes simulate 72 hours. Both traders share this session.',
                          ),
                        ),
                        if (data?['shipment']['status'] == 'in_transit')
                          FilledButton.icon(
                            key: const ValueKey('start-monitor'),
                            onPressed: busy ? null : () => refresh(start: true),
                            icon: const Icon(Icons.play_arrow),
                            label: Text(
                              pick('بدء المراقبة', 'Start monitoring'),
                            ),
                          )
                        else
                          Text(
                            pick('لا توجد جلسة مسجّلة', 'No recorded session'),
                          ),
                      ],
                    ),
                  if (status == 'queued' ||
                      (status == 'running' && r == null)) ...[
                    const LinearProgressIndicator(),
                    Text(
                      pick(
                        'بانتظار أول قراءة من الكاميرا',
                        'Waiting for first camera reading',
                      ),
                    ),
                  ],
                  if (status == 'failed')
                    Text(
                      pick(
                        'توقفت المعالجة. القراءات المحفوظة متاحة أدناه.',
                        'Processing stopped. Saved readings remain available.',
                      ),
                    ),
                  if (r != null) ...[
                    ClipRRect(
                      key: camera,
                      borderRadius: BorderRadius.circular(20),
                      child: ColoredBox(
                        color: navy,
                        child: Column(
                          children: [
                            AspectRatio(
                              aspectRatio: 16 / 9,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  if (image != null && !frameFailed)
                                    AnimatedSwitcher(
                                      duration: const Duration(
                                        milliseconds: 600,
                                      ),
                                      child: Image.memory(
                                        image!,
                                        key: ValueKey('frame-$loaded'),
                                        fit: BoxFit.cover,
                                        width: double.infinity,
                                        height: double.infinity,
                                      ),
                                    ),
                                  if (frameFailed)
                                    Center(
                                      child: TextButton(
                                        onPressed: loadFrame,
                                        child: Text(
                                          pick(
                                            'إعادة تحميل الصورة',
                                            'Retry image',
                                          ),
                                          style: const TextStyle(
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    )
                                  else if (loaded != r['elapsed_seconds'])
                                    const ColoredBox(
                                      color: Colors.black45,
                                      child: Center(
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  PositionedDirectional(
                                    top: 10,
                                    start: 10,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black54,
                                        borderRadius: BorderRadius.circular(15),
                                      ),
                                      child: Text(
                                        '${hour(r)} / 72 h',
                                        textDirection: TextDirection.ltr,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            LinearProgressIndicator(
                              value: r['elapsed_seconds'] / 120,
                              color: const Color(0xff55dfc0),
                              backgroundColor: Colors.white24,
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              child: Row(
                                children: [
                                  metric(
                                    apple
                                        ? pick(
                                            'الحبات المكتشفة',
                                            'Detected apples',
                                          )
                                        : pick(
                                            'الحرارة الحالية',
                                            'Current air',
                                          ),
                                    apple
                                        ? r['detected_count'].toString()
                                        : deg(r['air_temperature']),
                                    Colors.white,
                                  ),
                                  const SizedBox(
                                    height: 42,
                                    child: VerticalDivider(
                                      color: Colors.white30,
                                    ),
                                  ),
                                  metric(
                                    apple
                                        ? pick('نسبة الاشتباه', 'Flagged share')
                                        : pick('المستهدفة', 'Target'),
                                    apple
                                        ? applePercent(r)
                                        : deg(r['new_target']),
                                    const Color(0xff71efcf),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        if (done)
                          IconButton(
                            key: const ValueKey('replay'),
                            onPressed: play,
                            icon: Icon(
                              replay == null
                                  ? Icons.play_circle
                                  : Icons.pause_circle,
                              color: context.accent,
                            ),
                          ),
                        Expanded(
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Slider(
                              value: index.toDouble(),
                              max: rows.length == 1 ? 1.0 : rows.length - 1.0,
                              divisions: rows.length == 1 ? 1 : rows.length - 1,
                              onChanged: rows.length < 2
                                  ? null
                                  : (v) => select(v.round()),
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => select(null),
                          child: Text(pick('الأحدث', 'Latest')),
                        ),
                      ],
                    ),
                    if (apple)
                      ApplePanel(
                        rows: rows,
                        index: index,
                        alarms: alarms,
                        report: summary,
                        onSelect: (i) {
                          select(i);
                          final target = camera.currentContext;
                          if (target != null) {
                            Scrollable.ensureVisible(
                              target,
                              duration: const Duration(milliseconds: 300),
                              alignment: 0.06,
                            );
                          }
                        },
                      )
                    else ...[
                      if (data?['mode'] == 'replay')
                        Text(
                          pick('وضع الفيديو الاحتياطي', 'Backup video mode'),
                        ),
                      if (!r['cooling_available'])
                        Text(
                          pick(
                            'التبريد متوقف في هذه اللحظة',
                            'Cooling offline at this point',
                          ),
                          style: const TextStyle(color: Colors.red),
                        ),
                      card(
                        pick('تغيّر الحرارة', 'Temperature history') +
                            (fahrenheit ? '  °F' : '  °C'),
                        [
                          Row(
                            children: [
                              Expanded(
                                child: label(
                                  pick('الحالية', 'Air'),
                                  '',
                                  color: airColor,
                                ),
                              ),
                              Expanded(
                                child: label(
                                  pick('المستهدفة', 'Target'),
                                  '',
                                  color: targetColor,
                                ),
                              ),
                            ],
                          ),
                          HistoryChart(
                            fahrenheit
                                ? [
                                    for (final item in rows)
                                      <String, dynamic>{
                                        ...item,
                                        'air_temperature':
                                            item['air_temperature'] * 1.8 + 32,
                                        'new_target':
                                            item['new_target'] * 1.8 + 32,
                                      },
                                  ]
                                : rows,
                            index,
                            select,
                            temperature: true,
                          ),
                          label(
                            pick('قرار التبريد', 'Cooling decision'),
                            reason(r['reason']),
                          ),
                          Text(
                            pick(
                              'اختر نقطة لعرض صورتها وبياناتها',
                              'Select a point to inspect its frame',
                            ),
                            style: TextStyle(
                              fontSize: 12,
                              color: context.subtle,
                            ),
                          ),
                        ],
                        key: const ValueKey('temp-chart'),
                      ),
                      if (r['science']?['version'] == 2)
                        SciencePanel(rows, index, select, reason(r['reason'])),
                      card(pick('توزيع مراحل النضوج', 'Ripeness distribution'), [
                        label(
                          pick('الحبات المكتشفة', 'Detected fruit'),
                          '${r["detected_count"]}',
                        ),
                        HistoryChart(rows, index, select, temperature: false),
                        for (int j = 0; j < stages.length; j++)
                          label(
                            names[j],
                            r['detected_count'] == 0
                                ? '—'
                                : '${r[stages[j]]}   ·   ${(r[stages[j]] * 100 / r["detected_count"]).toStringAsFixed(1)}%',
                            color: fruitColors[j],
                          ),
                        label(
                          pick('مؤشر النضوج المفلتر', 'Filtered ripeness'),
                          r['filtered_ripeness'] == null
                              ? '—'
                              : '${r["filtered_ripeness"].toStringAsFixed(1)}%',
                        ),
                        Text(
                          pick(
                            'يستثني المؤشر الحبات غير المؤكدة والمشتبه بتلفها.',
                            'The index excludes uncertain and suspected damaged fruit.',
                          ),
                          style: TextStyle(color: context.subtle, fontSize: 12),
                        ),
                        label(
                          pick('سلامة المنتج', 'Product safety'),
                          pick('غير متاحة حاليًا', 'Unavailable'),
                        ),
                      ], key: const ValueKey('fruit-chart')),
                      if (summary != null)
                        card(pick('ملخص الرحلة', 'Trip summary'), [
                          if (summary['science'] != null) ...[
                            label(
                              pick(
                                'التعرض عند ${deg(18)} أو أكثر',
                                'At or above ${deg(18)}',
                              ),
                              '${summary["science"]["hot_hours"]} h',
                            ),
                            label(
                              pick('التعرض تحت ${deg(13)}', 'Below ${deg(13)}'),
                              '${summary["science"]["cold_hours"]} h',
                            ),
                            if (summary['science']['green_hours'] != null)
                              label(
                                pick(
                                  'العمر الأخضر النهائي',
                                  'Final green life',
                                ),
                                '${summary["science"]["green_hours"].toStringAsFixed(1)} h',
                              ),
                          ],
                          label(
                            pick('أقل حرارة', 'Minimum'),
                            deg(summary['min_c']),
                          ),
                          label(
                            pick('أعلى حرارة', 'Maximum'),
                            deg(summary['max_c']),
                          ),
                          label(
                            pick('متوسط القراءات', 'Mean air'),
                            deg(summary['mean_c']),
                          ),
                          label(
                            pick('تغييرات التبريد', 'Target changes'),
                            '${summary["changes"]}',
                          ),
                          label(
                            pick('طوارئ الحرارة', 'Thermal emergency'),
                            '${summary["emergency_minutes"] / 60} h',
                          ),
                          label(
                            pick('العدد في البداية', 'First count'),
                            '${summary["first"]["detected_count"]}',
                          ),
                          label(
                            pick('العدد في النهاية', 'Final count'),
                            '${summary["last"]["detected_count"]}',
                          ),
                          Text(
                            pick(
                              'نتائج محاكاة وليست شهادة سلامة غذائية.',
                              'Simulation only. No food safety certification.',
                            ),
                          ),
                        ]),
                      card(pick('تنبيهات الرحلة', 'Trip alerts'), [
                        if (alarms.isEmpty)
                          Text(pick('لا توجد تنبيهات', 'No alerts')),
                        for (final a in alarms)
                          label(
                            reason(a['type']),
                            '${a["start_second"] * 3 ~/ 5} h – ${a["end_second"] == null ? (done ? '72 h' : pick('مستمر', 'Open')) : '${a["end_second"] * 3 ~/ 5} h'}',
                            color: a['severity'] == 'critical'
                                ? Colors.red
                                : Colors.orange,
                          ),
                      ]),
                      ExpansionTile(
                        title: Text(
                          pick('سجل قرارات التبريد', 'Cooling history'),
                        ),
                        children: [
                          for (final row in rows.reversed)
                            label(
                              '${hour(row)} · ${reason(row["reason"])}',
                              deg(row['new_target']),
                            ),
                        ],
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

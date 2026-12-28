import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';

import '../../core/auth_client.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';
import 'models/shipment.dart';
import 'server_shipments.dart';
import 'monitor_dashboard.dart';
import 'widgets/shipment_card.dart';

class ShipmentDetails extends StatelessWidget {
  const ShipmentDetails(this.server, {super.key});
  final ServerShipments server;

  Future<void> confirm(
    BuildContext context,
    AppStrings t,
    String action,
    String title,
  ) async {
    final id = server.detail!['id'] as String;
    final message = switch (action) {
      'cancel' => t.pick(
        'سيبقى العرض مغلقًا ولن تتمكن من التراجع عن الإلغاء.',
        'The offer will remain closed. Cancellation is permanent.',
      ),
      'dispatch' => t.pick(
        'هل غادرت الشحنة نقطة الانطلاق؟ سيتم إشعار المستورد ولن تتمكن من إلغاء الشحنة.',
        'Has the shipment departed? The importer will be notified and cancellation will no longer be available.',
      ),
      _ => t.pick(
        'هل استلمت الشحنة؟ سيتم إبلاغ المصدّر وإتمام الرحلة.',
        'Have you received the shipment? This will notify the exporter and complete the trip.',
      ),
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => ListenableBuilder(
        listenable: server,
        builder: (_, child) => AlertDialog(
          title: Text(title),
          content: Text(
            server.allows(action)
                ? message
                : t.authError(server.error ?? 'shipment_state'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(t.pick('رجوع', 'Back')),
            ),
            FilledButton(
              key: const ValueKey('confirm-shipment'),
              onPressed: server.allows(action)
                  ? () => Navigator.pop(c, true)
                  : null,
              child: Text(t.pick('تأكيد', 'Confirm')),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await server.change(action, id);
    } on AuthFailure catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(t.authError(e.code))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    return Scaffold(
      appBar: AppBar(title: Text(t.pick('تفاصيل الشحنة', 'Shipment details'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListenableBuilder(
              listenable: server,
              builder: (c, child) {
                final row = server.detail;
                final importing = row?['direction'] == 'import';
                Widget line(String title, String value) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(title, style: TextStyle(color: c.subtle)),
                      ),
                      Expanded(
                        child: Text(
                          value,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            color: c.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
                Widget panel(List<Widget> children) => Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: c.panel,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: c.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  ),
                );
                Widget button(String action, String title) => FilledButton(
                  key: ValueKey(action),
                  style: FilledButton.styleFrom(
                    backgroundColor: action == 'cancel'
                        ? Theme.of(c).colorScheme.error
                        : green,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: server.allows(action)
                      ? () => confirm(context, t, action, title)
                      : null,
                  child: Text(title),
                );
                String event(String kind) => switch (kind) {
                  'created' => t.pick('تم إنشاء الشحنة', 'Shipment created'),
                  'dispatched' => t.pick(
                    'أكّد المصدّر الانطلاق',
                    'Exporter confirmed dispatch',
                  ),
                  'auto_dispatched' => t.pick(
                    'انطلقت الشحنة تلقائيًا',
                    'Automatic dispatch',
                  ),
                  'delivered' => t.pick(
                    'أكّد المستورد الاستلام',
                    'Importer confirmed delivery',
                  ),
                  'cancelled' => t.pick(
                    'ألغى المصدّر الشحنة',
                    'Exporter cancelled shipment',
                  ),
                  _ => kind,
                };
                String stamp(String value) {
                  final d = DateTime.parse(value).toLocal();
                  final local = MaterialLocalizations.of(c);
                  return '${local.formatMediumDate(d)} · ${local.formatTimeOfDay(TimeOfDay.fromDateTime(d))}';
                }

                return RefreshIndicator(
                  onRefresh: server.refresh,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (server.loading || server.busy)
                          const LinearProgressIndicator(),
                        if (server.error != null)
                          TextButton.icon(
                            onPressed: server.refresh,
                            icon: const Icon(Icons.refresh),
                            label: Text(t.authError(server.error!)),
                          ),
                        if (row != null) ...[
                          ShipmentCard(
                            shipment: Shipment.fromServer(
                              row,
                              CountryLocalizations.of(c),
                            ),
                            importing: importing,
                          ),
                          const SizedBox(height: 14),
                          panel([
                            line(t.pick('المنشأة', 'Company'), row['company']),
                            line(
                              t.pick('رقم العرض', 'Offer ID'),
                              row['offer_code'],
                            ),
                            line(
                              t.pick('رقم الطلب', 'Request ID'),
                              row['request_code'],
                            ),
                            line(t.departureDate, row['ship_date']),
                            line(t.arrivalDate, row['arrival_date']),
                          ]),
                          const SizedBox(height: 14),
                          panel([
                            Text(
                              t.pick('سجل الشحنة', 'Shipment history'),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: c.ink,
                                fontSize: 17,
                              ),
                            ),
                            for (final item in server.events)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                key: ValueKey('event-${item["event_type"]}'),
                                leading: Icon(
                                  Icons.check_circle_outline,
                                  color: item['event_type'] == 'cancelled'
                                      ? Theme.of(c).colorScheme.error
                                      : c.accent,
                                ),
                                title: Text(event(item['event_type'])),
                                subtitle: Text(stamp(item['created_at'])),
                              ),
                            if (row['status'] == 'pending')
                              Text(
                                t.pick(
                                  'لم يتم شحن البضاعة بعد. الانطلاق التلقائي عند منتصف الليل بتوقيت عمّان في تاريخ الشحن.',
                                  'Not dispatched yet. Automatic dispatch is at midnight in Amman on the scheduled date.',
                                ),
                              ),
                          ]),
                          if (const [
                                'banana',
                                'apple',
                              ].contains(row['product']) &&
                              [
                                'in_transit',
                                'delivered',
                              ].contains(row['status'])) ...[
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              key: const ValueKey('monitor'),
                              onPressed: () => Navigator.push(
                                c,
                                MaterialPageRoute(
                                  builder: (_) => MonitorDashboard(server, row),
                                ),
                              ),
                              icon: const Icon(Icons.monitor_heart_outlined),
                              label: Text(
                                t.pick('مراقبة الشحنة', 'Shipment monitoring'),
                              ),
                            ),
                          ],
                          if (server.allows('dispatch')) ...[
                            const SizedBox(height: 14),
                            button(
                              'dispatch',
                              t.pick('تأكيد انطلاق الشحنة', 'Confirm dispatch'),
                            ),
                          ],
                          if (server.allows('cancel')) ...[
                            const SizedBox(height: 10),
                            button(
                              'cancel',
                              t.pick('إلغاء الشحنة', 'Cancel shipment'),
                            ),
                          ],
                          if (server.allows('deliver')) ...[
                            const SizedBox(height: 14),
                            button(
                              'deliver',
                              t.pick('تأكيد الاستلام', 'Confirm delivery'),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

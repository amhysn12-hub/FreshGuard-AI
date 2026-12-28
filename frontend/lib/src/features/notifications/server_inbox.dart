import 'dart:async';

import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';

import '../../core/auth_client.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';
import '../export/repositories/server_offers.dart';
import 'server_notifications.dart';

String noticeTitle(Notice n, AppStrings t) => switch (n.type) {
  'request_received' => switch (n.status) {
    'pending' => t.pick('طلب استيراد جديد', 'New import request'),
    'accepted' => t.pick('تم قبول طلب الاستيراد', 'Import request approved'),
    'rejected' => t.pick('تم رفض طلب الاستيراد', 'Import request declined'),
    'expired' => t.pick('انتهت صلاحية الطلب', 'Request expired'),
    _ => t.pick('طلب ملغى', 'Cancelled request'),
  },
  'request_cancelled' => t.pick(
    'ألغى المستورد طلبه',
    'Importer cancelled the request',
  ),
  'request_accepted' => t.pick(
    'تمت الموافقة على طلبك',
    'Your request was approved',
  ),
  'request_rejected' => t.pick('تم رفض طلبك', 'Your request was declined'),
  'request_auto_rejected' => t.pick(
    'تم قبول طلب مستورد آخر',
    'Another importer was selected',
  ),
  'monitor_apple_watch' => t.pick(
    'التفاح · راجع علامات الاشتباه',
    'Apples · Check visible signs',
  ),
  'monitor_apple_review' => t.pick(
    'التفاح · الشحنة تحتاج إلى فحص',
    'Apples · Inspection requested',
  ),
  'monitor_apple_priority' => t.pick(
    'التفاح · أولوية مرتفعة للفحص',
    'Apples · Prioritize inspection',
  ),
  'monitor_hot' => t.pick('ارتفاع حرارة الشحنة', 'High cargo temperature'),
  'monitor_cold' => t.pick('انخفاض حرارة الشحنة', 'Low cargo temperature'),
  'monitor_fault' => t.pick('تعطل تبريد الشحنة', 'Cooling interrupted'),
  'monitor_camera' => t.pick(
    'توقف تحليل الكاميرا',
    'Camera analysis interrupted',
  ),
  'monitor_worker' => t.pick('توقف مراقبة الشحنة', 'Monitoring interrupted'),
  'shipment_dispatched' => t.pick('انطلقت الشحنة', 'Shipment dispatched'),
  'shipment_delivered' => t.pick('تم تأكيد الاستلام', 'Delivery confirmed'),
  'shipment_cancelled' => t.pick('تم إلغاء الشحنة', 'Shipment cancelled'),
  _ => t.alerts,
};

class ServerInbox extends StatefulWidget {
  const ServerInbox(this.store, {super.key});
  final ServerNotifications store;
  @override
  State<ServerInbox> createState() => _ServerInboxState();
}

class _ServerInboxState extends State<ServerInbox> {
  ServerNotifications get box => widget.store;
  final _keys = <String, GlobalKey>{};
  final _viewport = GlobalKey();
  bool reviewing = false;
  bool queued = false;
  AppStrings get t =>
      AppStrings(Localizations.localeOf(context).languageCode == 'ar');

  void report(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> run(Future<void> Function() operation) async {
    try {
      await operation();
    } on AuthFailure catch (e) {
      if (!mounted) return;
      report(t.authError(e.code));
      await box.refresh(force: true);
    } catch (_) {
      if (mounted) report(t.authError('invalid_response'));
    }
  }

  void readVisible() {
    if (queued || reviewing || !box.visible || !box.enabled) return;
    queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      queued = false;
      if (!mounted ||
          reviewing ||
          !box.visible ||
          !box.enabled ||
          ModalRoute.of(context)?.isCurrent != true ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      final area = _viewport.currentContext?.findRenderObject();
      if (area is! RenderBox || !area.hasSize) return;
      final bounds = area.localToGlobal(Offset.zero) & area.size;
      final ids = <String>{};
      for (final n in box.items.where((e) => e.unread)) {
        final card = _keys[n.id]?.currentContext?.findRenderObject();
        if (card is RenderBox &&
            card.hasSize &&
            bounds.overlaps(card.localToGlobal(Offset.zero) & card.size)) {
          ids.add(n.id);
        }
      }
      if (ids.isNotEmpty) unawaited(run(() => box.mark(ids)));
    });
  }

  Future<bool> confirm(Notice n, {bool? approve}) async {
    final deleting = approve == null;
    final message = deleting
        ? t.pick('حذف هذا الإشعار؟', 'Delete this notification?')
        : approve
        ? t.pick(
            'الموافقة تحجز كامل العرض وترفض بقية الطلبات المعلقة. هل تؤكد؟',
            'Approving reserves the entire offer and declines other pending requests. Continue?',
          )
        : t.pick('هل تؤكد رفض هذا الطلب؟', 'Decline this request?');
    return await showDialog<bool>(
          context: context,
          builder: (c) => ListenableBuilder(
            listenable: box,
            builder: (_, child) {
              final valid = deleting || box.active(n.id);
              return AlertDialog(
                title: Text(valid ? message : t.authError('request_closed')),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: Text(t.pick('إلغاء', 'Cancel')),
                  ),
                  FilledButton(
                    key: const ValueKey('confirm-inbox'),
                    onPressed: valid && box.enabled
                        ? () => Navigator.pop(c, true)
                        : null,
                    child: Text(t.pick('تأكيد', 'Confirm')),
                  ),
                ],
              );
            },
          ),
        ) ==
        true;
  }

  Future<void> review(Notice n) async {
    if (reviewing || !box.enabled) return;
    reviewing = true;
    try {
      final r = await box.details(n);
      if (!mounted || !box.active(n.id)) return;
      final offer = ServerOffers.decode(r['offer'] as Json);
      final draft = offer.details;
      final route = draft.shipping;
      final country =
          CountryLocalizations.of(context)
              ?.countryName(countryCode: r['buyer_country']) ??
          r['buyer_country'];
      final strings = t;
      final decision = await showDialog<bool>(
        context: context,
        builder: (c) => ListenableBuilder(
          listenable: box,
          builder: (_, child) {
            final active = box.active(n.id);
            Widget row(String title, String value, {bool ltr = false}) =>
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 4,
                        child: Text(title, style: TextStyle(color: c.subtle)),
                      ),
                      Expanded(
                        flex: 6,
                        child: Text(
                          value,
                          textDirection: ltr ? TextDirection.ltr : null,
                          style: TextStyle(
                            color: c.ink,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
            return Dialog(
              backgroundColor: c.panel,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 28,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            strings.pick('طلب استيراد', 'Import request'),
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: c.ink,
                            ),
                          ),
                        ),
                        const CloseButton(),
                      ],
                    ),
                    Text(
                      n.requestCode,
                      style: TextStyle(
                        color: c.accent,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Divider(),
                    if (!active)
                      Text(strings.authError('request_closed'))
                    else ...[
                      row(
                        strings.pick('المستورد', 'Importer'),
                        r['buyer_name'],
                      ),
                      row(
                        strings.pick('معرف التاجر', 'Merchant ID'),
                        r['buyer_id'],
                      ),
                      row(
                        strings.pick('المنشأة', 'Company'),
                        r['buyer_company'],
                      ),
                      row(
                        strings.pick('دولة التسجيل', 'Registered in'),
                        country,
                      ),
                      row(strings.phone, r['buyer_phone'], ltr: true),
                      const Divider(),
                      row(strings.pick('العرض', 'Offer'), offer.id),
                      row(
                        n.product == 'banana' ? strings.banana : strings.apple,
                        strings.pick('${n.tons} طن', '${n.tons} t'),
                      ),
                      row(
                        strings.pick('المسار', 'Route'),
                        [
                          route.fromLabel(strings.isArabic),
                          route.toLabel(strings.isArabic),
                        ].join(strings.isArabic ? ' ← ' : ' → '),
                      ),
                      row(strings.departureDate, offerDate(route.ship!)),
                      row(
                        strings.pick('سعر الطن', 'Price per ton'),
                        '${route.price} ${route.currency}',
                        ltr: true,
                      ),
                      row(
                        strings.totalPrice,
                        '${route.total(draft.quantity)} ${route.currency}',
                        ltr: true,
                      ),
                      if (box.error != null)
                        Text(strings.authError(box.error!)),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton(
                              key: const ValueKey('approve'),
                              style: FilledButton.styleFrom(
                                backgroundColor: green,
                              ),
                              onPressed: box.enabled
                                  ? () => Navigator.pop(c, true)
                                  : null,
                              child: Text(strings.pick('موافقة', 'Approve')),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton(
                              key: const ValueKey('reject'),
                              onPressed: box.enabled
                                  ? () => Navigator.pop(c, false)
                                  : null,
                              child: Text(strings.pick('رفض', 'Reject')),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      );
      if (decision == null ||
          !mounted ||
          !await confirm(n, approve: decision) ||
          !mounted) {
        return;
      }
      await box.decide(n, decision);
      if (mounted) {
        report(
          decision
              ? t.pick('تم قبول الطلب', 'Request approved')
              : t.pick('تم رفض الطلب', 'Request declined'),
        );
      }
    } finally {
      if (mounted) setState(() => reviewing = false);
    }
  }

  String offerDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

  @override
  Widget build(BuildContext context) {
    final s = t;
    final rows = box.items;
    _keys.removeWhere((id, _) => !rows.any((n) => n.id == id));
    readVisible();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                s.pick('${box.unread} غير مقروءة', '${box.unread} unread'),
                style: TextStyle(
                  color: context.ink,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                s.pick(
                  '${box.pending} بانتظار قرارك',
                  '${box.pending} awaiting decision',
                ),
                style: TextStyle(
                  color: context.accent,
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton(
                onPressed: box.enabled && rows.any((n) => n.unread)
                    ? () => run(() => box.mark(rows.map((n) => n.id).toSet()))
                    : null,
                child: Text(
                  s.pick('تحديد المعروض كمقروء', 'Mark loaded as read'),
                ),
              ),
            ],
          ),
        ),
        if (box.error != null)
          TextButton.icon(
            onPressed: () => box.refresh(force: true),
            icon: const Icon(Icons.refresh),
            label: Text(s.authError(box.error!)),
          ),
        if (!box.loaded && box.visible && box.error == null)
          const LinearProgressIndicator(),
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: (event) {
              readVisible();
              return false;
            },
            child: RefreshIndicator(
              onRefresh: () => box.refresh(force: true),
              child: ListView.separated(
                key: _viewport,
                primary: false,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                itemCount: rows.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (c, i) {
                  if (i == rows.length) {
                    if (rows.length < box.total) {
                      return TextButton(
                        onPressed: box.more,
                        child: Text(s.pick('عرض المزيد', 'Load more')),
                      );
                    }
                    return rows.isEmpty && box.loaded
                        ? Center(
                            child: Text(
                              s.pick(
                                'لا توجد إشعارات بعد',
                                'No notifications yet',
                              ),
                            ),
                          )
                        : const SizedBox.shrink();
                  }
                  final n = rows[i];
                  final time = MaterialLocalizations.of(c);
                  final date =
                      '${time.formatShortDate(n.time)} · ${time.formatTimeOfDay(TimeOfDay.fromDateTime(n.time))}';
                  final product = n.product == 'banana' ? s.banana : s.apple;
                  return Material(
                    key: _keys.putIfAbsent(n.id, () => GlobalKey()),
                    color: c.panel,
                    borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      key: ValueKey('notice-${n.request}-${n.type}'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      leading: Icon(
                        n.actionable
                            ? Icons.inbox_rounded
                            : n.type.startsWith('shipment_')
                            ? Icons.local_shipping_outlined
                            : Icons.notifications_none,
                        color: n.actionable ? c.accent : c.subtle,
                      ),
                      title: Text(
                        noticeTitle(n, s),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: c.ink,
                        ),
                      ),
                      subtitle: Text(
                        '${n.company}\n$product · ${n.tons} ${s.pick("طن", "t")} · ${n.code}\n$date',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (n.unread)
                            Icon(Icons.circle, size: 9, color: c.accent),
                          if (n.actionable)
                            const Icon(Icons.chevron_right)
                          else if (n.deletable)
                            IconButton(
                              key: ValueKey('delete-${n.id}'),
                              tooltip: s.pick('حذف', 'Delete'),
                              icon: const Icon(Icons.delete_outline),
                              onPressed: box.enabled
                                  ? () => run(() async {
                                      if (await confirm(n) && mounted) {
                                        await box.remove(n);
                                      }
                                    })
                                  : null,
                            ),
                        ],
                      ),
                      onTap: n.actionable && box.enabled && !reviewing
                          ? () => run(() => review(n))
                          : null,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

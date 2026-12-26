import 'package:flutter/material.dart';
import 'package:country_picker/country_picker.dart';

import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';
import '../../validators/business_rules.dart';
import '../auth/registration_data.dart';
import '../export/models/export_draft.dart';
import '../import_requests/import_requests.dart';
import '../offers/models/offer_view_status.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key, required this.profile});
  final MerchantProfile profile;
  Future<void> review(
    BuildContext context,
    ImportRequest r,
    AppStrings t,
  ) async {
    if (!r.canDecide(profile.code, DateTime.now())) return;
    final data = r.offer.details;
    final route = data.shipping;
    final country =
        CountryLocalizations.of(context)?.countryName(countryCode: r.country) ??
        r.country;
    final decision = await showDialog<bool>(
      context: context,
      builder: (c) {
        Widget line(String caption, String value, {bool ltr = false}) =>
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 4,
                    child: Text(caption, style: TextStyle(color: c.subtle)),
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
            vertical: 30,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        t.pick('طلب استيراد', 'Import request'),
                        style: TextStyle(
                          color: c.ink,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    CloseButton(onPressed: () => Navigator.pop(c)),
                  ],
                ),
                Text(
                  r.id,
                  style: TextStyle(
                    color: c.accent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Divider(height: 22),
                line(t.pick('المستورد', 'Importer'), r.buyerName),
                line(t.pick('معرف التاجر', 'Merchant ID'), r.buyerId),
                line(t.pick('المنشأة', 'Company'), r.company),
                line(t.pick('دولة التسجيل', 'Registered in'), country),
                line(t.phone, r.phone, ltr: true),
                const Divider(height: 22),
                line(t.pick('العرض', 'Offer'), r.offer.id),
                line(
                  data.fruit == Fruit.banana ? t.banana : t.apple,
                  t.pick('${data.quantity} طن', '${data.quantity} t'),
                ),
                line(
                  t.pick('المسار', 'Route'),
                  [
                    route.fromLabel(t.isArabic),
                    route.toLabel(t.isArabic),
                  ].join(t.isArabic ? ' ← ' : ' → '),
                ),
                line(t.departureDate, BusinessRules.date(route.ship!)),
                line(
                  t.totalPrice,
                  '${route.total(data.quantity)} ${route.currency}',
                  ltr: true,
                ),
                const SizedBox(height: 10),
                Text(
                  t.pick(
                    'الموافقة تحجز كامل الشحنة وترفض بقية الطلبات المعلّقة على العرض.',
                    'Approval reserves the entire shipment and declines other pending requests for this offer.',
                  ),
                  style: TextStyle(color: c.subtle, fontSize: 13),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: green),
                        onPressed: () => Navigator.pop(c, true),
                        child: Text(t.pick('موافقة', 'Approve')),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Theme.of(c).colorScheme.error,
                        ),
                        onPressed: () => Navigator.pop(c, false),
                        child: Text(t.pick('رفض', 'Reject')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (decision == null || !context.mounted) return;
    final ok = ImportRequests.instance.decide(
      r,
      profile,
      accept: decision,
      now: DateTime.now(),
    );
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? r.status.label(t)
                : t.pick('لم يعد الطلب متاحًا', 'Request no longer available'),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final entries = ImportRequests.instance.notices(profile.code);
    if (entries.isEmpty) {
      return Center(
        child: Text(
          t.pick('لا توجد إشعارات بعد', 'No notifications yet'),
          style: TextStyle(color: context.subtle),
        ),
      );
    }
    return ListView.separated(
      primary: false,
      padding: const EdgeInsets.all(16),
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (c, i) {
        final r = entries[i];
        final now = DateTime.now();
        final pending = r.canDecide(profile.code, now);
        final state = r.at(now);
        final accepted = state == OfferViewStatus.accepted;
        final seller = r.sellerId == profile.code;
        final color = pending
            ? c.accent
            : accepted
            ? green
            : c.subtle;
        final title = pending
            ? t.pick('طلب استيراد جديد', 'New import request')
            : !seller
            ? (accepted
                  ? t.pick('تمت الموافقة على طلبك', 'Your request was approved')
                  : t.pick('تم رفض طلبك', 'Your request was declined'))
            : state.label(t);
        return Material(
          color: c.panel,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: c.line),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 9,
            ),
            leading: CircleAvatar(
              backgroundColor: color.withValues(alpha: .1),
              child: Icon(
                pending
                    ? Icons.inbox_outlined
                    : accepted
                    ? Icons.check_circle_outline
                    : Icons.info_outline,
                color: color,
              ),
            ),
            title: Text(
              title,
              style: TextStyle(color: color, fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              '${seller ? r.company : r.offer.company}\n${r.offer.id}  ·  ${r.id}\n${BusinessRules.date((r.closedAt ?? r.createdAt).toLocal())}',
            ),
            trailing: pending ? const Icon(Icons.chevron_right) : null,
            onTap: pending ? () => review(context, r, t) : null,
          ),
        );
      },
    );
  }
}

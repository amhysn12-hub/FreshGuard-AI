import '../../export/models/shipping_details.dart';

import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';
import '../../../localization/app_strings.dart';
import '../models/shipment.dart';

class ShipmentCard extends StatelessWidget {
  const ShipmentCard({
    super.key,
    required this.shipment,
    required this.importing,
  });
  final Shipment shipment;
  final bool importing;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final s = shipment;
    final info = t.isArabic ? s.ar : s.en;
    final total = s.pricePerTon == null || s.currency == null
        ? null
        : (ShippingDetails()
                ..price = s.pricePerTon!
                ..currency = s.currency!)
              .total(s.tons.toString());
    final banana = s.fruit == Fruit.banana;
    final (status, color) = switch (s.status) {
      ShipmentStatus.pending => (t.waiting, context.subtle),
      ShipmentStatus.inTransit => (t.moving, context.accent),
      ShipmentStatus.attention => (
        t.attention,
        context.dark ? const Color(0xFFFFBC77) : const Color(0xFFAB5200),
      ),
      ShipmentStatus.critical => (
        t.critical,
        context.dark ? const Color(0xFFFF9491) : const Color(0xFFBB3736),
      ),
      ShipmentStatus.delivered => (
        t.delivered,
        context.dark ? const Color(0xFF84CDFF) : const Color(0xFF1474AF),
      ),
    };
    final bold = TextStyle(
      color: context.ink,
      fontSize: 14,
      fontWeight: FontWeight.bold,
      height: 1.6,
    );
    final small = TextStyle(
      color: context.subtle,
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
      height: 1.6,
    );
    Widget metric(IconData icon, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Icon(icon, color: context.subtle, size: 17),
        Text(text, style: small.copyWith(color: context.ink)),
      ],
    );
    Widget location(bool start) => Expanded(
      child: Column(
        crossAxisAlignment: start
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.end,
        children: [
          Text(start ? t.origin : t.destination, style: small),
          Text(
            start ? info.origin : info.destination,
            style: bold,
            textAlign: start ? TextAlign.start : TextAlign.end,
          ),
        ],
      ),
    );
    return Material(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(19),
        side: BorderSide(color: context.line),
      ),
      color: context.panel,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Text(
                s.status == ShipmentStatus.pending
                    ? t.pick(
                        'لم يتم شحن البضاعة بعد',
                        'Shipment has not departed yet',
                      )
                    : t.unavailableDetails(s.id),
              ),
              backgroundColor: navy,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 2),
            ),
          ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(15, 14, 15, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    s.id,
                    textDirection: TextDirection.ltr,
                    style: bold.copyWith(letterSpacing: .6),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 4,
                      horizontal: 10,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: .09),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 6,
                      children: [
                        CircleAvatar(radius: 3.5, backgroundColor: color),
                        Text(
                          status,
                          style: small.copyWith(
                            color: color,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                spacing: 12,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: Image.asset(
                      'assets/images/shipments/${s.fruit.name}.png',
                      width: 81,
                      height: 70,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Text(
                          banana ? t.banana : t.apple,
                          style: bold.copyWith(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Row(
                          spacing: 5,
                          children: [
                            Icon(
                              Icons.person_outline_rounded,
                              size: 18,
                              color: context.accent,
                            ),
                            Expanded(
                              child: Text(
                                '${importing ? t.origin : t.destination} ${info.merchant}',
                                style: bold.copyWith(color: context.accent),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Text(t.amount(s.tons), style: bold),
                ],
              ),
              const SizedBox(height: 10),
              if (total != null)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        t.pick('سعر الطن', 'Price per ton'),
                        style: small,
                      ),
                    ),
                    Text(
                      '${ShippingDetails.formatPrice(s.pricePerTon!)} ${s.currency}',
                      textDirection: TextDirection.ltr,
                      style: bold,
                    ),
                  ],
                ),
              Row(
                children: [
                  Expanded(child: Text(t.totalPrice, style: small)),
                  Text(
                    total == null
                        ? t.pick('غير متوفر', 'Unavailable')
                        : '$total ${s.currency}',
                    style: total == null
                        ? small
                        : bold.copyWith(color: context.accent),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  color: context.tint,
                  borderRadius: BorderRadius.circular(13),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    location(true),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        size: 22,
                        color: context.accent,
                      ),
                    ),
                    location(false),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(t.progress, style: small),
                  Text(
                    '${s.percent}%',
                    textDirection: TextDirection.ltr,
                    style: bold.copyWith(color: color),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: s.percent / 100,
                minHeight: 6,
                borderRadius: BorderRadius.circular(8),
                backgroundColor: context.line,
                color: color,
              ),
              if (s.temperature != null || s.hours != null) ...[
                const SizedBox(height: 11),
                Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: [
                    if (s.temperature != null)
                      metric(
                        Icons.thermostat_rounded,
                        '\u2066${s.temperature}°C\u2069',
                      ),
                    if (s.hours != null)
                      metric(Icons.schedule_rounded, t.remaining(s.hours!)),
                  ],
                ),
              ],
              Divider(height: 21, color: context.line),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 6,
                children: [
                  Flexible(
                    child: Text(
                      t.details,
                      style: bold.copyWith(color: context.accent),
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                    color: context.accent,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

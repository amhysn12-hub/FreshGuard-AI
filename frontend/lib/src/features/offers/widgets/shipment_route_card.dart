import 'package:flutter/material.dart';

import '../../../localization/app_strings.dart';
import '../../../theme/app_theme.dart';
import '../../export/models/export_offer.dart';

import 'package:country_picker/country_picker.dart';

import '../../../validators/business_rules.dart';

class ShipmentRouteCard extends StatelessWidget {
  const ShipmentRouteCard(this.offer, {super.key});
  final ExportOffer offer;
  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final d = offer.details.shipping;
    Widget point(Country? c, String city, DateTime? date, bool start) {
      final country = c == null
          ? null
          : CountryLocalizations.of(context)
                    ?.countryName(countryCode: c.countryCode) ??
                c.name;
      return Row(
        children: [
          Icon(
            start ? Icons.trip_origin : Icons.location_on_outlined,
            color: context.accent,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  start
                      ? t.pick('الانطلاق', 'Departure')
                      : t.pick('الوصول', 'Arrival'),
                  style: TextStyle(color: context.subtle, fontSize: 12),
                ),
                Text(
                  country == null ? t.unavailable : '${city.trim()} · $country',
                  style: TextStyle(
                    color: context.ink,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          if (date != null)
            Text(
              BusinessRules.date(date),
              textDirection: TextDirection.ltr,
              style: TextStyle(color: context.subtle),
            ),
        ],
      );
    }

    return Column(
      children: [
        point(d.departure, d.fromLabel(t.isArabic), d.ship, true),
        Row(
          children: [
            Container(
              width: 2,
              height: 44,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              color: context.line,
            ),
            const SizedBox(width: 10),
            if (d.days != null) ...[
              Icon(
                Icons.local_shipping_outlined,
                size: 18,
                color: context.accent,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  t.pick(
                    'مدة الرحلة بالأيام  •  ${d.days}',
                    'Transit days  •  ${d.days}',
                  ),
                  style: TextStyle(color: context.accent, fontSize: 13),
                ),
              ),
            ],
          ],
        ),
        point(d.destination, d.toLabel(t.isArabic), d.arrival, false),
      ],
    );
  }
}

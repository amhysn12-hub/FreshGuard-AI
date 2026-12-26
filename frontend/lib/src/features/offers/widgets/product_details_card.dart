import 'package:flutter/material.dart';

import '../../../localization/app_strings.dart';
import '../../../theme/app_theme.dart';
import '../../export/models/export_offer.dart';

import 'package:country_picker/country_picker.dart';

import '../../export/models/export_draft.dart';

class ProductDetailsCard extends StatelessWidget {
  const ProductDetailsCard(this.offer, {super.key});
  final ExportOffer offer;
  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final d = offer.details;
    final country = d.origin!;
    final values = {
      t.originCountry:
          CountryLocalizations.of(context)
              ?.countryName(countryCode: country.countryCode) ??
          country.name,
      t.quantity: '${d.quantity} ${t.pick("طن", "tons")}',
      t.packaging: switch (d.packing) {
        Packing.crates => t.pick('صناديق', 'Crates'),
        Packing.cartons => t.pick('كراتين', 'Cartons'),
        Packing.other => t.pick('أخرى', 'Other'),
        null => t.unavailable,
      },
    };
    return Column(
      spacing: 12,
      children: [
        for (final item in values.entries)
          Row(
            children: [
              Expanded(
                child: Text(item.key, style: TextStyle(color: context.subtle)),
              ),
              Flexible(
                child: Text(
                  item.value,
                  style: TextStyle(
                    color: context.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

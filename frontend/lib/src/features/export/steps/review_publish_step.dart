import '../../../validators/business_rules.dart';

import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';

import '../../../localization/app_strings.dart';
import '../../../theme/app_theme.dart';
import '../models/export_draft.dart';
import '../widgets/offer_preview_card.dart';
import '../widgets/review_info_card.dart';

class ReviewPublishStep extends StatelessWidget {
  const ReviewPublishStep({
    super.key,
    required this.draft,
    required this.company,
    required this.edit,
    required this.agreed,
    required this.change,
  });
  final ExportDraft draft;
  final String company;
  final ValueChanged<int> edit;
  final bool agreed;
  final ValueChanged<bool> change;
  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final d = draft.shipping;
    String country(Country c) =>
        CountryLocalizations.of(context)
            ?.countryName(countryCode: c.countryCode) ??
        c.name;
    final date = BusinessRules.date;
    final unit = t.pick('طن', 'ton');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Text(
          t.pick('معاينة المنشور', 'Offer preview'),
          style: TextStyle(color: context.ink, fontWeight: FontWeight.bold),
        ),
        OfferPreviewCard(draft: draft, company: company),
        ReviewInfoCard(
          title: t.productInfo,
          edit: () => edit(0),
          values: {
            t.originCountry: country(draft.origin!),
            t.quantity: '${draft.quantity} $unit',
            t.packaging: [
              t.pick('صناديق', 'Crates'),
              t.pick('كراتين', 'Cartons'),
              t.pick('أخرى', 'Other'),
            ][draft.packing!.index],
          },
        ),
        ReviewInfoCard(
          title: t.pick('معلومات الشحن', 'Shipping details'),
          edit: () => edit(1),
          values: {
            t.pick('الانطلاق', 'Departure'):
                '${country(d.departure!)} · ${d.fromLabel(t.isArabic)}',
            t.pick('الوجهة', 'Destination'):
                '${country(d.destination!)} · ${d.toLabel(t.isArabic)}',
            t.departureDate: date(d.ship!),
            t.arrivalDate: date(d.arrival!),
            t.pick('مدة الرحلة بالأيام', 'Transit days'): d.days.toString(),
          },
        ),
        ReviewInfoCard(
          title: t.pick('التسعير', 'Pricing'),
          edit: () => edit(1),
          values: {
            t.pick('سعر الطن', 'Price per ton'):
                '${d.displayedPrice} ${d.currency}',
            t.totalPrice: '${d.total(draft.quantity)} ${d.currency}',
          },
        ),
        Container(
          decoration: BoxDecoration(
            color: context.tint,
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.schedule, color: context.accent),
              const SizedBox(width: 10),
              Expanded(child: Text(t.lifetime)),
            ],
          ),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: agreed,
          title: Text(t.accuracy),
          onChanged: (v) => change(v == true),
        ),
      ],
    );
  }
}

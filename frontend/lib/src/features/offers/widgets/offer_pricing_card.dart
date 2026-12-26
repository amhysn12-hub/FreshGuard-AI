import 'package:flutter/material.dart';

import '../../../localization/app_strings.dart';

import '../../export/models/export_offer.dart';
import '../../export/widgets/price_summary_card.dart';

class OfferPricingCard extends StatelessWidget {
  const OfferPricingCard(this.offer, {super.key});
  final ExportOffer offer;
  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    return PriceSummaryCard(
      draft: offer.details,
      t: t,
      unit: t.pick('طن', 'tons'),
      priceLabel: t.pick('سعر الطن', 'Price per ton'),
    );
  }
}

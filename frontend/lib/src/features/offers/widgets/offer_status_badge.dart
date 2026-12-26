import 'package:flutter/material.dart';

import '../models/offer_view_status.dart';
import '../../../theme/app_theme.dart';
import '../../../localization/app_strings.dart';

class OfferStatusBadge extends StatelessWidget {
  const OfferStatusBadge(this.status, {super.key});
  final OfferViewStatus status;
  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final color = switch (status) {
      OfferViewStatus.available => green,
      OfferViewStatus.pending => const Color(0xff9b5300),
      OfferViewStatus.accepted => const Color(0xff146897),
      OfferViewStatus.rejected => const Color(0xffad3838),
      _ => navy,
    };
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Text(
        status.label(t),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

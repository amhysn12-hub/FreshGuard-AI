import 'package:flutter/material.dart';

import '../../../localization/app_strings.dart';
import '../../../theme/app_theme.dart';
import '../../export/models/export_offer.dart';

class SellerInfoCard extends StatelessWidget {
  const SellerInfoCard(this.offer, {super.key});
  final ExportOffer offer;
  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: context.tint,
              foregroundImage: offer.avatar == null
                  ? null
                  : MemoryImage(offer.avatar!),
              child: Icon(
                Icons.person_rounded,
                size: 32,
                color: context.accent,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    offer.company,
                    style: TextStyle(
                      color: context.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (offer.sellerName.isNotEmpty)
                    Text(offer.sellerName, textDirection: TextDirection.ltr),
                  Text(
                    offer.merchantId,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(color: context.subtle, fontSize: 13),
                  ),
                ],
              ),
            ),
            Text(
              t.unverified,
              style: TextStyle(color: context.subtle, fontSize: 12),
            ),
          ],
        ),
        Divider(height: 1, color: context.line),
        Row(
          children: [
            Expanded(
              child: Text(t.pick('الشحنات المكتملة', 'Completed shipments')),
            ),
            Text(t.unavailable, style: TextStyle(color: context.subtle)),
          ],
        ),
      ],
    );
  }
}

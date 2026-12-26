import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';
import '../../../localization/app_strings.dart';
import '../../shipments/models/shipment.dart';

class AccountStatistics extends StatelessWidget {
  const AccountStatistics({super.key});
  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final total = Shipment.exports
        .followedBy(Shipment.imports)
        .map((s) => s.id)
        .toSet()
        .length;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: navy,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          spacing: 12,
          children: [
            const CircleAvatar(
              radius: 22,
              backgroundColor: Colors.white12,
              child: Icon(Icons.local_shipping_rounded, color: Colors.white),
            ),
            Expanded(
              child: Text(
                t.totalShipments,
                style: const TextStyle(
                  fontSize: 16,
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              '$total',
              style: const TextStyle(
                fontSize: 26,
                height: 1.4,
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../localization/app_strings.dart';
import '../../../theme/app_theme.dart';
import '../../export/models/export_offer.dart';
import '../../../validators/business_rules.dart';

class OfferCountdown extends StatelessWidget {
  const OfferCountdown(this.offer, this.remaining, {super.key});
  final ExportOffer offer;
  final Duration remaining;
  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final time = offer.publishedAt.toLocal();
    String pad(int n) => n.toString().padLeft(2, '0');
    final seconds = (remaining.inMicroseconds + 999999) ~/ 1000000;
    final clock =
        '${pad(seconds ~/ 3600)}:${pad(seconds ~/ 60 % 60)}:${pad(seconds % 60)}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: context.tint,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        spacing: 7,
        children: [
          Row(
            children: [
              Icon(Icons.timer_outlined, color: context.accent, size: 21),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  seconds <= 0
                      ? t.expiredOffer
                      : t.pick('ينتهي العرض خلال', 'Offer expires in'),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: context.ink,
                  ),
                ),
              ),
              if (seconds > 0)
                Text(
                  clock,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                    color: context.accent,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  t.pick('تاريخ النشر', 'Published'),
                  style: TextStyle(color: context.subtle, fontSize: 13),
                ),
              ),
              Text(
                '${BusinessRules.date(time)}   ${pad(time.hour)}:${pad(time.minute)}',
                textDirection: TextDirection.ltr,
                style: TextStyle(color: context.subtle, fontSize: 13),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

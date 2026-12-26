import 'package:flutter/material.dart';

import '../../../localization/app_strings.dart';
import '../../../theme/app_theme.dart';
import '../models/export_draft.dart';

class OfferPreviewCard extends StatelessWidget {
  const OfferPreviewCard({
    super.key,
    required this.draft,
    required this.company,
    this.id,
    this.badge,
    this.footer,
  });
  final ExportDraft draft;
  final String company;
  final String? id;
  final Widget? badge, footer;
  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final d = draft.shipping;
    final unit = t.pick('طن', 'ton');
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: context.panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              Image.asset(
                draft.imageAsset!,
                width: double.infinity,
                height: 165,
                fit: BoxFit.cover,
                cacheWidth: 960,
              ),
              PositionedDirectional(
                top: 12,
                end: 12,
                child:
                    badge ??
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: green,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Text(
                        t.pick('عرض تصدير', 'Export offer'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 7,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        draft.fruit == Fruit.banana ? t.banana : t.apple,
                        style: TextStyle(
                          color: context.ink,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (id != null)
                      Text(
                        id!,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(color: context.subtle, fontSize: 13),
                      ),
                  ],
                ),
                Row(
                  children: [
                    Icon(
                      Icons.storefront_outlined,
                      size: 18,
                      color: context.subtle,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        company,
                        style: TextStyle(color: context.ink),
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Flexible(child: Text(d.fromLabel(t.isArabic))),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(
                        Icons.arrow_forward,
                        size: 18,
                        color: context.accent,
                      ),
                    ),
                    Flexible(child: Text(d.toLabel(t.isArabic))),
                  ],
                ),
                Divider(color: context.line),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${draft.quantity} $unit',
                        style: TextStyle(
                          color: context.ink,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        '${d.displayedPrice} ${d.currency} / $unit',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          color: context.accent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        t.totalPrice,
                        style: TextStyle(
                          color: context.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        '${d.total(draft.quantity)} ${d.currency}',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          color: context.accent,
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                    ),
                  ],
                ),
                ?footer,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../localization/app_strings.dart';
import '../../../theme/app_theme.dart';
import '../models/shipment_post.dart';

class ShipmentPostCard extends StatelessWidget {
  const ShipmentPostCard({super.key, required this.post});
  final ShipmentPost post;
  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final info = t.isArabic ? post.ar : post.en;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD9E6E3)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x070D394B),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              AspectRatio(
                aspectRatio: 1.95,
                child: Image.asset(
                  post.image,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                ),
              ),
              PositionedDirectional(
                top: 12,
                start: 12,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: green,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 6,
                      children: [
                        const Icon(
                          Icons.check_circle_outline_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                        Text(
                          t.available,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            height: 1.45,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 11, 16, 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  info.product,
                  style: const TextStyle(
                    color: navy,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  runSpacing: 3,
                  children: [
                    Text(
                      info.seller,
                      style: const TextStyle(
                        fontSize: 13,
                        color: muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 3,
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 16,
                          color: muted,
                        ),
                        Flexible(
                          child: Text(
                            info.place,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(color: Color(0xFFE4EDEB), height: 21),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 6,
                      children: [
                        const Icon(
                          Icons.inventory_2_outlined,
                          color: muted,
                          size: 19,
                        ),
                        Text(
                          t.amount(post.tons),
                          style: const TextStyle(
                            color: navy,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      t.price(post.pricePerTon),
                      style: const TextStyle(
                        color: Color(0xFF1076B8),
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

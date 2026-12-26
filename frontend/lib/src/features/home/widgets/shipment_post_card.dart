import '../../export/models/shipping_details.dart';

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
        color: context.panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.line),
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
                  style: TextStyle(
                    color: context.ink,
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
                      style: TextStyle(
                        fontSize: 13,
                        color: context.subtle,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 3,
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 16,
                          color: context.subtle,
                        ),
                        Flexible(
                          child: Text(
                            info.place,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: context.subtle,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Divider(color: context.line, height: 21),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 6,
                      children: [
                        Icon(
                          Icons.inventory_2_outlined,
                          color: context.subtle,
                          size: 19,
                        ),
                        Text(
                          t.amount(post.tons),
                          style: TextStyle(
                            color: context.ink,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      t.price(
                        ShippingDetails.formatPrice(
                          post.pricePerTon.toString(),
                        ),
                      ),
                      style: TextStyle(
                        color: context.dark
                            ? const Color(0xFF84CDFF)
                            : const Color(0xFF1076B8),
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        height: 1.55,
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
                        '${(ShippingDetails()..price = post.pricePerTon.toString()).total(post.tons.toString())} JOD',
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../localization/app_strings.dart';
import '../../../theme/app_theme.dart';
import '../models/export_draft.dart';

class PriceSummaryCard extends StatelessWidget {
  const PriceSummaryCard({
    super.key,
    required this.draft,
    required this.t,
    required this.unit,
    required this.priceLabel,
  });
  final AppStrings t;
  final ExportDraft draft;
  final String unit, priceLabel;
  @override
  Widget build(BuildContext context) {
    final d = draft.shipping;
    final total = d.total(draft.quantity);
    Widget row(String label, String value, {bool bold = false}) => Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: Colors.white,
              fontSize: bold ? 16 : 14,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              color: bold ? const Color(0xff93efcf) : Colors.white,
              fontSize: bold ? 18 : 15,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: navy,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        spacing: 10,
        children: [
          row(t.quantity, '${draft.quantity} $unit'),
          row(
            priceLabel,
            total == null ? '—' : '${d.displayedPrice} ${d.currency}',
          ),
          const Divider(color: Colors.white24, height: 6),
          row(
            t.totalPrice,
            total == null ? '—' : '$total ${d.currency}',
            bold: true,
          ),
        ],
      ),
    );
  }
}

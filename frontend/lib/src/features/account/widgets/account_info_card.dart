import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';

class InfoRow extends StatelessWidget {
  const InfoRow(
    this.icon,
    this.label,
    this.value, {
    super.key,
    this.ltr = false,
    this.badge = false,
  });
  final IconData icon;
  final String label, value;
  final bool ltr, badge;
  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final description = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 7,
      children: [
        Icon(icon, size: 19, color: context.accent),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              color: context.subtle,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
    final content = Text(
      value,
      textAlign: rtl ? TextAlign.left : TextAlign.right,
      textDirection: ltr ? TextDirection.ltr : null,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: badge ? const Color(0xFFA64D00) : context.ink,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 5,
        spacing: 12,
        children: [
          description,
          badge
              ? Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF0DB),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  child: content,
                )
              : content,
        ],
      ),
    );
  }
}

class AccountInfoCard extends StatelessWidget {
  const AccountInfoCard(this.title, this.rows, {super.key});
  final String title;
  final List<InfoRow> rows;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 21, bottom: 10),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: context.ink,
          ),
        ),
      ),
      Container(
        decoration: BoxDecoration(
          color: context.panel,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: context.line),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final row in rows) ...[
              if (row != rows.first) Divider(height: 1, color: context.line),
              row,
            ],
          ],
        ),
      ),
    ],
  );
}

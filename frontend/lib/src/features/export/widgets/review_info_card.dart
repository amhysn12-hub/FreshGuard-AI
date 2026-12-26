import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';

class ReviewInfoCard extends StatelessWidget {
  const ReviewInfoCard({
    super.key,
    required this.title,
    required this.values,
    required this.edit,
  });
  final String title;
  final Map<String, String> values;
  final VoidCallback edit;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 17,
                color: context.ink,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          IconButton(
            tooltip: Localizations.localeOf(context).languageCode == 'ar'
                ? 'تعديل'
                : 'Edit',
            onPressed: edit,
            icon: Icon(Icons.edit_outlined, color: context.accent),
          ),
        ],
      ),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: context.panel,
          border: Border.all(color: context.line),
        ),
        child: Column(
          spacing: 12,
          children: [
            for (final row in values.entries)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      row.key,
                      style: TextStyle(color: context.subtle),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      row.value,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        color: context.ink,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    ],
  );
}

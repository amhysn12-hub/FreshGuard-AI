import 'package:flutter/material.dart';

import '../../../localization/app_strings.dart';
import '../../../theme/app_theme.dart';

class ExportProgressBar extends StatelessWidget {
  const ExportProgressBar({super.key, required this.t, required this.step});
  final AppStrings t;
  final int step;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              [t.productInfo, t.shippingTitle, t.review][step],
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: context.ink,
              ),
            ),
          ),
          Text(
            t.step(step),
            style: TextStyle(
              color: context.accent,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        spacing: 6,
        children: [
          for (int i = 0; i < 3; i++)
            Expanded(
              child: Container(
                height: 5,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(5),
                  color: i <= (step) ? context.accent : context.line,
                ),
              ),
            ),
        ],
      ),
    ],
  );
}

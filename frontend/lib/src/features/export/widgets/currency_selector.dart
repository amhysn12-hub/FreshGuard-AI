import 'package:flutter/material.dart';

import '../../../validators/markets.dart';

import '../../../localization/app_strings.dart';

class CurrencySelector extends StatelessWidget {
  const CurrencySelector({
    super.key,
    required this.code,
    required this.t,
    required this.select,
  });
  final String code;
  final AppStrings t;
  final ValueChanged<String> select;
  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    key: ValueKey(code),
    initialValue: code,
    isExpanded: true,
    decoration: InputDecoration(labelText: t.currency),
    items: [
      for (final c in Markets.currencies)
        DropdownMenuItem(
          value: c,
          child: Text(c, textDirection: TextDirection.ltr),
        ),
    ],
    onChanged: (c) {
      if (c != null) select(c);
    },
  );
}

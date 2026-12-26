import 'package:flutter/material.dart';

import '../models/market_city.dart';
import '../../../localization/app_strings.dart';
import '../../../theme/app_theme.dart';

class CityPicker extends StatefulWidget {
  const CityPicker(this.iso, {super.key});
  final String iso;
  @override
  State<CityPicker> createState() => _CityPickerState();
}

class _CityPickerState extends State<CityPicker> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final list = MarketCity.load(widget.iso)
        .where((r) => r.matches(query))
        .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: .86,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
              child: TextField(
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  labelText: t.pick(
                    'ابحث عن المحافظة أو المنطقة',
                    'Find a governorate or region',
                  ),
                ),
                onChanged: (s) =>
                    setState(() => query = MarketCity.normalize(s)),
              ),
            ),
            Expanded(
              child: list.isEmpty
                  ? Center(child: Text(t.pick('لا توجد نتائج', 'No matches')))
                  : ListView.builder(
                      key: ValueKey((widget.iso, query)),
                      itemCount: list.length,
                      itemBuilder: (context, i) {
                        final c = list[i];
                        return ListTile(
                          leading: Icon(
                            Icons.location_on_outlined,
                            color: context.accent,
                          ),
                          title: Text(
                            c.label(t.isArabic),
                            style: TextStyle(
                              color: context.ink,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(c.label(!t.isArabic)),
                          onTap: () => Navigator.pop(context, c),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

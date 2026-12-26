import '../../../validators/markets.dart';

import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';

import '../../../localization/app_strings.dart';

void showDestinationPicker(
  BuildContext context,
  AppStrings t,
  ValueChanged<Country> select,
  String? excluded,
) {
  showCountryPicker(
    context: context,
    countryFilter: Markets.countries.where((c) => c != excluded).toList(),
    countryListTheme: CountryListThemeData(
      inputDecoration: InputDecoration(
        hintText: t.countryOnly,
        prefixIcon: const Icon(Icons.search),
      ),
    ),
    onSelect: (country) {
      if (country.countryCode != excluded &&
          Markets.countries.contains(country.countryCode)) {
        select(country);
      }
    },
  );
}

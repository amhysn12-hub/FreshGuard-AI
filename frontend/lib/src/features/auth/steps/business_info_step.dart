import '../../../validators/markets.dart';

import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';

import '../../../localization/app_strings.dart';
import '../../../theme/app_theme.dart';
import '../../../validators/input_validators.dart';
import '../registration_data.dart';

class CountryField extends StatelessWidget {
  const CountryField({
    super.key,
    required this.country,
    required this.onSelect,
  });
  final Country country;
  final ValueChanged<Country> onSelect;
  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final name =
        CountryLocalizations.of(context)
            ?.countryName(countryCode: country.countryCode) ??
        country.name;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        FocusScope.of(context).unfocus();
        showCountryPicker(
          countryFilter: List.of(Markets.countries),
          context: context,
          onSelect: onSelect,
          countryListTheme: CountryListThemeData(
            inputDecoration: InputDecoration(
              hintText: t.countryOnly,
              prefixIcon: const Icon(Icons.search),
            ),
          ),
        );
      },
      child: InputDecorator(
        decoration: InputDecoration(
          prefixIcon: Center(
            widthFactor: 1,
            child: Text(
              country.flagEmoji,
              style: const TextStyle(fontSize: 20),
            ),
          ),
          suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded),
        ),
        child: Text(name, style: TextStyle(color: context.ink, fontSize: 15)),
      ),
    );
  }
}

class BusinessInfoStep extends StatefulWidget {
  const BusinessInfoStep({
    super.key,
    required this.draft,
    this.editing = false,
    this.contactOnly = false,
    required this.onNext,
  });
  final RegistrationData draft;
  final bool editing, contactOnly;
  final VoidCallback onNext;
  @override
  State<BusinessInfoStep> createState() => _BusinessInfoStepState();
}

class _BusinessInfoStepState extends State<BusinessInfoStep> {
  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final d = widget.draft;
    Widget field(
      String label,
      String value,
      IconData icon,
      int max,
      ValueChanged<String> save, {
      bool last = false,
      bool code = false,
    }) {
      final city = label == t.city;
      final pattern = code
          ? InputValidators.registry
          : city
          ? InputValidators.city
          : InputValidators.business;
      final message = code
          ? t.invalid
          : city
          ? t.cityRule
          : t.businessRule;
      return TextFormField(
        inputFormatters: [InputValidators.restrict(context, pattern, message)],
        initialValue: value,
        onChanged: save,
        textInputAction: last ? TextInputAction.done : TextInputAction.next,
        onFieldSubmitted: last ? (_) => widget.onNext() : null,
        validator: (v) {
          if (v == null || v.trim().isEmpty) return t.requiredField;
          if (!InputValidators.text(v, max, min: code ? 1 : 2)) {
            return t.invalid;
          }
          if (!pattern.hasMatch(v)) return message;
          if ((city || label == t.company) &&
              !InputValidators.bilingualLetter.hasMatch(v)) {
            return message;
          }
          return null;
        },
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
      );
    }

    return Column(
      spacing: 18,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.contactOnly)
          field(
            t.company,
            d.company,
            Icons.storefront_outlined,
            200,
            (v) => d.company = v,
          ),
        if (!widget.editing)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 5,
            children: [
              Text(
                t.registeredIn,
                style: TextStyle(
                  color: context.ink,
                  fontWeight: FontWeight.bold,
                ),
              ),
              CountryField(
                country: d.registrationCountry,
                onSelect: (c) {
                  if (mounted) setState(() => d.registrationCountry = c);
                },
              ),
            ],
          ),
        if (!widget.contactOnly)
          DropdownButtonFormField<int>(
            initialValue: d.type,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: t.companyType,
              prefixIcon: const Icon(Icons.business_outlined),
            ),
            items: List.generate(
              t.types.length,
              (i) => DropdownMenuItem(
                value: i,
                child: Text(t.types[i], style: const TextStyle(fontSize: 14)),
              ),
            ),
            onChanged: (v) => d.type = v,
            validator: (v) => v == null ? t.typeHint : null,
          ),
        if (!widget.editing)
          field(
            t.registration,
            d.registration,
            Icons.badge_outlined,
            100,
            (v) => d.registration = v,
            code: true,
          ),
        field(
          t.city,
          d.city,
          Icons.location_city_outlined,
          100,
          (v) => d.city = v,
        ),
        field(
          t.address,
          d.address,
          Icons.location_on_outlined,
          300,
          (v) => d.address = v,
          last: true,
        ),
      ],
    );
  }
}

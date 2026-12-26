import '../../../validators/markets.dart';

import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';

import '../../../validators/input_validators.dart';

import '../../../theme/app_theme.dart';
import '../../../localization/app_strings.dart';

import '../models/export_draft.dart';
import '../validators/export_validators.dart';
import '../widgets/product_selector.dart';

class ProductInfoStep extends StatefulWidget {
  const ProductInfoStep({
    super.key,
    required this.draft,
    required this.partial,
  });
  final ExportDraft draft;
  final bool Function() partial;
  @override
  State<ProductInfoStep> createState() => _ProductInfoState();
}

class _ProductInfoState extends State<ProductInfoStep> {
  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    String? requiredValue(Object? v) =>
        v == null && !widget.partial() ? t.requiredField : null;
    Widget dropdown<T>(
      String label,
      List<T> values,
      T? initial,
      String Function(T) name,
      ValueChanged<T?> select, {
      Key? key,
      IconData? icon,
    }) => DropdownButtonFormField<T>(
      key: key,
      initialValue: initial,
      isExpanded: true,
      validator: requiredValue,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: icon == null ? null : Icon(icon),
      ),
      items: [
        for (final v in values)
          DropdownMenuItem(
            value: v,
            child: Text(name(v), overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: values.isEmpty ? null : select,
    );
    Widget number() => TextFormField(
      key: const ValueKey('quantity'),
      initialValue: d.quantity,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textDirection: TextDirection.ltr,
      inputFormatters: [
        InputValidators.restrict(context, RegExp(r'^-?[0-9.]*$'), t.digitsOnly),
      ],
      onChanged: (v) => d.quantity = v,
      validator: (v) => v == null || v.isEmpty
          ? requiredValue(null)
          : ExportValidators.quantity(v)
          ? null
          : t.positive,
      decoration: InputDecoration(
        labelText: t.quantity,
        suffixText: t.pick('طن', 'ton'),
        helperText: t.pick('10–40 طن', '10–40 tons'),
        prefixIcon: const Icon(Icons.scale_outlined),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 18,
      children: [
        FormField<Fruit>(
          initialValue: d.fruit,
          validator: requiredValue,
          builder: (state) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 9,
            children: [
              Text(
                t.selectFruit,
                style: TextStyle(
                  color: context.ink,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              ProductSelector(
                t: t,
                selected: d.fruit,
                choose: (v) {
                  state.didChange(v);
                  setState(() => d.choose(v));
                },
              ),
              if (state.hasError)
                Text(
                  state.errorText!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
        FormField<Country>(
          initialValue: d.origin,
          validator: requiredValue,
          builder: (state) {
            final country = state.value;
            return InkWell(
              onTap: () {
                FocusScope.of(context).unfocus();
                showCountryPicker(
                  countryFilter: List.of(Markets.countries),
                  context: context,
                  onSelect: (c) {
                    if (state.mounted) {
                      d.origin = c;
                      state.didChange(c);
                    }
                  },
                  countryListTheme: CountryListThemeData(
                    inputDecoration: InputDecoration(
                      hintText: t.countryOnly,
                      prefixIcon: const Icon(Icons.search),
                    ),
                  ),
                );
              },
              child: InputDecorator(
                isEmpty: country == null,
                decoration: InputDecoration(
                  labelText: t.originCountry,
                  errorText: state.errorText,
                  prefixIcon: const Icon(Icons.public),
                  suffixIcon: const Icon(Icons.arrow_drop_down),
                ),
                child: Text(
                  country == null
                      ? ''
                      : '${country.flagEmoji}  ${CountryLocalizations.of(context)?.countryName(countryCode: country.countryCode) ?? country.name}',
                ),
              ),
            );
          },
        ),
        number(),
        dropdown<Packing>(
          t.packaging,
          Packing.values,
          d.packing,
          (v) => [
            t.pick('صناديق', 'Crates'),
            t.pick('كراتين', 'Cartons'),
            t.pick('أخرى', 'Other'),
          ][v.index],
          (v) => d.packing = v,
          icon: Icons.all_inbox_outlined,
        ),
      ],
    );
  }
}

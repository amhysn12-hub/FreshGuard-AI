import '../../../localization/number_calendar.dart';
import '../../../validators/business_rules.dart';
import '../../../validators/markets.dart';

import 'package:flutter/material.dart';

import '../../../validators/input_validators.dart';

import 'package:country_picker/country_picker.dart';

import '../../../localization/app_strings.dart';
import '../../../theme/app_theme.dart';
import '../models/export_draft.dart';
import '../validators/export_validators.dart';
import '../widgets/currency_selector.dart';
import '../widgets/destination_selector.dart';
import '../widgets/price_summary_card.dart';

class ShippingPricingStep extends StatefulWidget {
  const ShippingPricingStep({
    super.key,
    required this.draft,
    required this.partial,
  });
  final ExportDraft draft;
  final bool Function() partial;
  @override
  State<ShippingPricingStep> createState() => _ShippingState();
}

class _ShippingState extends State<ShippingPricingStep> {
  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final d = widget.draft.shipping;
    final unit = t.pick('طن', 'ton');
    final priceLabel = t.pick('سعر الطن', 'Price per ton');
    String? requiredValue(Object? x) =>
        x == null && !widget.partial() ? t.requiredField : null;
    Widget title(String text, IconData icon) => Row(
      children: [
        Icon(icon, color: context.accent, size: 22),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: context.ink,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
    Widget country(bool source) => FormField<Country>(
      key: ValueKey(source ? 'departure' : 'destination'),
      initialValue: source ? d.departure : d.destination,
      validator: (v) => v != null && !Markets.countries.contains(v.countryCode)
          ? t.invalid
          : requiredValue(v),
      builder: (field) {
        final c = field.value;
        return InkWell(
          onTap: () {
            FocusScope.of(context).unfocus();
            if (!source) {
              showDestinationPicker(context, t, (v) {
                if (field.mounted) {
                  d.destination = v;
                  field.didChange(v);
                }
              });
              return;
            }
            showCountryPicker(
              countryFilter: List.of(Markets.countries),
              context: context,
              countryListTheme: CountryListThemeData(
                inputDecoration: InputDecoration(
                  hintText: t.countryOnly,
                  prefixIcon: const Icon(Icons.search),
                ),
              ),
              onSelect: (v) {
                if (!field.mounted) return;
                d.departure = v;
                field.didChange(v);
              },
            );
          },
          child: InputDecorator(
            isEmpty: c == null,
            decoration: InputDecoration(
              labelText: source ? t.dispatchCountry : t.arrivalCountry,
              errorText: field.errorText,
              prefixIcon: const Icon(Icons.public),
              suffixIcon: const Icon(Icons.arrow_drop_down),
            ),
            child: Text(
              c == null
                  ? ''
                  : '${c.flagEmoji}  ${CountryLocalizations.of(context)?.countryName(countryCode: c.countryCode) ?? c.name}',
            ),
          ),
        );
      },
    );
    Widget city(bool source) => TextFormField(
      key: ValueKey(source ? 'from' : 'to'),
      initialValue: source ? d.from : d.to,
      decoration: InputDecoration(
        labelText: source ? t.dispatchCity : t.arrivalCity,
        prefixIcon: const Icon(Icons.location_city_outlined),
      ),
      onChanged: (v) {
        if (source) {
          d.from = v;
        } else {
          d.to = v;
        }
      },
      validator: (v) => v == null || v.trim().isEmpty
          ? requiredValue(null)
          : !source && d.sameCity
          ? t.pick('اختر مدينة مختلفة', 'Choose a different city')
          : ExportValidators.city(v)
          ? null
          : t.cityRule,
    );
    Widget date(int i) {
      final label = [t.departureDate, t.arrivalDate][i];
      final v = [d.ship, d.arrival][i];
      return FormField<DateTime>(
        key: ValueKey((i, v)),
        initialValue: v,
        validator: (x) => x == null
            ? requiredValue(null)
            : d.validDate(x, DateTime.now(), isArrival: i == 1)
            ? null
            : t.invalidDate,
        builder: (field) => InkWell(
          onTap: () async {
            FocusScope.of(context).unfocus();
            final now = DateTime.now();
            if (i == 1 && (d.ship == null || !d.validDate(d.ship!, now))) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    t.pick(
                      'اختر تاريخ شحن صالحًا أولًا',
                      'Select a valid departure date first',
                    ),
                  ),
                ),
              );
              return;
            }
            final first = i == 1 ? d.ship! : BusinessRules.earliestShip(now);
            final last = i == 1
                ? BusinessRules.addDays(first, BusinessRules.maxTransit)
                : BusinessRules.latestShip(now);
            final initial = v == null || v.isBefore(first) || v.isAfter(last)
                ? first
                : v;
            final value = await showDatePicker(
              builder: numberCalendar,
              initialEntryMode: DatePickerEntryMode.calendarOnly,
              context: context,
              helpText: label,
              firstDate: first,
              lastDate: last,
              initialDate: initial,
            );
            if (!field.mounted || value == null) return;
            setState(() {
              if (i == 0) {
                d.setDepartureDate(value, DateTime.now());
              } else {
                d.arrival = value;
              }
              field.didChange(value);
            });
          },
          child: InputDecorator(
            isEmpty: v == null,
            decoration: InputDecoration(
              labelText: label,
              errorText: field.errorText,
              prefixIcon: const Icon(Icons.calendar_today_outlined),
              suffixIcon: const Icon(Icons.arrow_drop_down),
            ),
            child: Text(v == null ? '' : BusinessRules.date(v)),
          ),
        ),
      );
    }

    final days = d.days;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        title(
          t.pick('نقطة الانطلاق', 'Departure'),
          Icons.local_shipping_outlined,
        ),
        country(true),
        city(true),
        title(t.pick('الوجهة', 'Destination'), Icons.route_outlined),
        country(false),
        city(false),
        title(
          t.pick('مواعيد الشحن', 'Schedule'),
          Icons.calendar_month_outlined,
        ),
        date(0),
        date(1),
        Text(t.shippingRule, style: TextStyle(color: context.subtle)),
        if (days != null)
          Text(
            days < 0
                ? t.invalidDate
                : days == 0
                ? t.pick('الوصول في يوم الشحن', 'Same-day arrival')
                : t.pick(
                    'مدة الرحلة بالأيام  •  $days',
                    'Transit days  •  $days',
                  ),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: days < 0
                  ? Theme.of(context).colorScheme.error
                  : context.accent,
            ),
          ),
        title(t.pick('التسعير', 'Pricing'), Icons.payments_outlined),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Expanded(
              flex: 3,
              child: TextFormField(
                key: const ValueKey('price'),
                initialValue: d.price,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textDirection: TextDirection.ltr,
                inputFormatters: [
                  InputValidators.restrict(
                    context,
                    RegExp(r'^-?[0-9]*(?:\.[0-9]{0,2})?$'),
                    t.pick(
                      'استخدم الأرقام 0–9 وبحد أقصى منزلتين عشريتين',
                      'Use digits 0–9 and up to two decimal places',
                    ),
                  ),
                ],
                decoration: InputDecoration(
                  labelText: priceLabel,
                  errorMaxLines: 4,
                ),
                onChanged: (v) => setState(() => d.price = v),
                validator: (v) {
                  if (v == null || v.isEmpty) return requiredValue(null);
                  if (!ExportValidators.price(v)) {
                    return t.pick(
                      'أدخل سعرًا موجبًا حتى 1,000,000 وبحد أقصى منزلتين عشريتين',
                      'Use a positive price up to 1,000,000 with up to 2 decimal places',
                    );
                  }
                  return null;
                },
              ),
            ),
            Expanded(
              flex: 2,
              child: CurrencySelector(
                code: d.currency,
                t: t,
                select: (c) => setState(() => d.currency = c),
              ),
            ),
          ],
        ),
        PriceSummaryCard(
          draft: widget.draft,
          t: t,
          unit: unit,
          priceLabel: priceLabel,
        ),
      ],
    );
  }
}

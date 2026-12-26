import '../../../localization/number_calendar.dart';
import '../../../validators/business_rules.dart';
import '../../../validators/markets.dart';

import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';

import '../../../localization/app_strings.dart';
import '../../../theme/app_theme.dart';
import '../../../validators/input_validators.dart';
import '../registration_data.dart';
import 'business_info_step.dart';

class PersonalInfoStep extends StatefulWidget {
  const PersonalInfoStep({
    super.key,
    required this.onNext,
    required this.draft,
  });
  final RegistrationData draft;
  final VoidCallback onNext;

  @override
  State<PersonalInfoStep> createState() => _PersonalInfoStepState();
}

class _PersonalInfoStepState extends State<PersonalInfoStep> {
  final _dateField = GlobalKey<FormFieldState<DateTime>>();
  final _emailFocus = FocusNode();
  final _phoneFocus = FocusNode();
  final _idFocus = FocusNode();

  @override
  void dispose() {
    _emailFocus.dispose();
    _phoneFocus.dispose();
    _idFocus.dispose();
    super.dispose();
  }

  RegistrationData get data => widget.draft;
  Future<void> _pickDate(FormFieldState<DateTime> field, AppStrings t) async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final last = BusinessRules.youngest(now);
    final selected = await showDatePicker(
      builder: numberCalendar,
      context: context,
      firstDate: BusinessRules.oldest(now),
      lastDate: last,
      initialDate: BusinessRules.validBirth(data.birthDate, now)
          ? data.birthDate
          : last,
      helpText: t.age,
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      initialDatePickerMode: DatePickerMode.year,
    );
    if (!mounted || selected == null) return;
    data.birthDate = selected;
    field.didChange(selected);
  }

  void _country(AppStrings t) {
    FocusScope.of(context).unfocus();
    showCountryPicker(
      countryFilter: List.of(Markets.countries),
      context: context,
      showPhoneCode: true,
      countryListTheme: CountryListThemeData(
        inputDecoration: InputDecoration(
          hintText: t.countrySearch,
          prefixIcon: const Icon(Icons.search),
        ),
      ),
      onSelect: (country) {
        if (mounted) setState(() => data.country = country);
      },
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 5),
    child: Text(
      text,
      style: TextStyle(
        color: context.ink,
        fontSize: 15,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final direction = Directionality.of(context);
    final align = t.isArabic ? TextAlign.right : TextAlign.left;
    final jo = data.nationality.countryCode == 'JO';
    final names = [t.first, t.father, t.grand, t.family];
    final length = InputValidators.idLengths[data.nationality.countryCode];
    Widget name(int i) {
      final optional = !jo && (i == 1 || i == 2);
      return TextFormField(
        initialValue: data.names[i],
        textDirection: TextDirection.ltr,
        textAlign: align,
        inputFormatters: [
          InputValidators.restrict(
            context,
            InputValidators.englishName,
            t.englishOnly,
          ),
        ],
        onEditingComplete: i == 3 ? _idFocus.requestFocus : null,
        onChanged: (v) => data.names[i] = v,
        textCapitalization: TextCapitalization.words,
        keyboardType: TextInputType.name,
        textInputAction: TextInputAction.next,
        style: const TextStyle(fontSize: 15),
        validator: (v) {
          if (v == null || v.trim().isEmpty) {
            return optional ? null : t.requiredField;
          }
          return InputValidators.name(v) ? null : t.nameError;
        },
        decoration: InputDecoration(
          labelText: names[i],
          helperText: optional ? t.optional : null,
          labelStyle: TextStyle(fontSize: 14, color: context.subtle),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label(t.documents),
        Text(t.testOnly, style: TextStyle(fontSize: 13, color: context.subtle)),
        const SizedBox(height: 7),
        LayoutBuilder(
          builder: (context, c) {
            final two =
                c.maxWidth >= 315 &&
                MediaQuery.textScalerOf(context).scale(14) < 18;
            return Wrap(
              spacing: 12,
              runSpacing: 14,
              children: List.generate(
                4,
                (i) => SizedBox(
                  width: two ? (c.maxWidth - 12) / 2 : c.maxWidth,
                  child: name(i),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        _label(t.nationality),
        CountryField(
          country: data.nationality,
          onSelect: (c) {
            if (mounted) setState(() => data.nationality = c);
          },
        ),
        const SizedBox(height: 12),
        _label(t.nationalId),
        TextFormField(
          initialValue: data.nationalId,
          inputFormatters: [
            InputValidators.restrict(
              context,
              length == null
                  ? InputValidators.internationalId
                  : InputValidators.numeric,
              length == null ? t.idError : t.digitsOnly,
            ),
          ],
          focusNode: _idFocus,
          onChanged: (v) => data.nationalId = v,
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: length == null
              ? TextInputType.text
              : TextInputType.number,
          textInputAction: TextInputAction.next,
          onEditingComplete: () async {
            if (data.birthDate == null) {
              await _pickDate(_dateField.currentState!, t);
            }
            if (mounted && data.birthDate != null) _emailFocus.requestFocus();
          },
          decoration: InputDecoration(
            hintText: t.idPrompt,
            prefixIcon: const Icon(Icons.badge_outlined),
          ),
          validator: (v) {
            if (v == null || v.trim().isEmpty) return t.requiredField;
            if (InputValidators.validId(v, data.nationality.countryCode)) {
              return null;
            }
            return length != null && v.length != length
                ? t.digits(length)
                : t.idError;
          },
        ),
        const SizedBox(height: 12),
        _label(t.birth),
        FormField<DateTime>(
          key: _dateField,
          initialValue: data.birthDate,
          validator: (v) => v == null
              ? t.dateHint
              : !BusinessRules.validBirth(v, DateTime.now())
              ? t.age
              : null,
          builder: (field) {
            final date = field.value;
            return InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _pickDate(field, t),
              child: InputDecorator(
                decoration: InputDecoration(
                  errorText: field.errorText,
                  prefixIcon: const Icon(Icons.calendar_month_outlined),
                  suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded),
                ),
                child: Text(
                  date == null ? t.dateHint : BusinessRules.date(date),
                  style: TextStyle(
                    color: date == null ? context.subtle : context.ink,
                    fontSize: 14,
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        _label(t.email),
        TextFormField(
          initialValue: data.email,
          inputFormatters: [
            InputValidators.restrict(
              context,
              InputValidators.emailInput,
              t.emailError,
            ),
          ],
          focusNode: _emailFocus,
          onChanged: (v) => data.email = v,
          textDirection: TextDirection.ltr,
          textAlign: align,
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          onEditingComplete: _phoneFocus.requestFocus,
          validator: (v) =>
              InputValidators.email(v ?? '') ? null : t.emailError,
          decoration: InputDecoration(
            hintText: t.emailHint,
            hintTextDirection: direction,
            prefixIcon: const Icon(Icons.mail_outline_rounded),
          ),
        ),
        const SizedBox(height: 12),
        _label(t.phone),
        Row(
          textDirection: TextDirection.ltr,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OutlinedButton(
              onPressed: () => _country(t),
              style: OutlinedButton.styleFrom(
                backgroundColor: context.panel,
                foregroundColor: context.ink,
                side: BorderSide(color: context.line),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                minimumSize: const Size(0, 56),
              ),
              child: Row(
                textDirection: TextDirection.ltr,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    data.country.flagEmoji,
                    style: const TextStyle(fontSize: 19),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '+${data.country.phoneCode}',
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextFormField(
                initialValue: data.phone,
                inputFormatters: [
                  InputValidators.restrict(
                    context,
                    InputValidators.numeric,
                    t.digitsOnly,
                  ),
                ],
                focusNode: _phoneFocus,
                onChanged: (v) => data.phone = v,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                textAlign: align,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => widget.onNext(),
                validator: (v) =>
                    InputValidators.phone(v ?? '', data.country.countryCode)
                    ? null
                    : t.phoneError,
                decoration: InputDecoration(
                  hintText: t.phoneHint,
                  hintTextDirection: direction,
                  prefixIcon: const Icon(Icons.phone_outlined),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

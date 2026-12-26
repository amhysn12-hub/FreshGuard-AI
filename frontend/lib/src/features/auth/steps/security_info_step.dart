import 'package:flutter/material.dart';

import '../../../localization/app_strings.dart';
import '../../../theme/app_theme.dart';
import '../../../validators/input_validators.dart';

class SecurityInfoStep extends StatefulWidget {
  const SecurityInfoStep({
    super.key,
    required this.password,
    required this.confirm,
    required this.onNext,
  });
  final TextEditingController password, confirm;
  final VoidCallback onNext;
  @override
  State<SecurityInfoStep> createState() => _SecurityInfoStepState();
}

class _SecurityInfoStepState extends State<SecurityInfoStep> {
  final _hidden = [true, true];
  final _confirmFocus = FocusNode();

  @override
  void dispose() {
    _confirmFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppStrings(Localizations.localeOf(context).languageCode == 'ar');
    final p = widget.password.text;
    final length = InputValidators.lengthOk(p);
    final valid = InputValidators.validPassword(p);
    final same = p.isNotEmpty && p == widget.confirm.text;
    final level = p.isEmpty
        ? 0
        : !valid
        ? 1
        : p.runes.length >= 20 && p.runes.toSet().length >= 9
        ? 3
        : 2;
    final color = [
      context.subtle,
      Colors.red.shade700,
      Colors.orange.shade900,
      context.accent,
    ][level];
    Widget passwordField(int i) => TextFormField(
      controller: i == 0 ? widget.password : widget.confirm,
      focusNode: i == 1 ? _confirmFocus : null,
      onEditingComplete: i == 0 ? _confirmFocus.requestFocus : null,
      obscureText: _hidden[i],
      autocorrect: false,
      enableSuggestions: false,
      keyboardType: TextInputType.visiblePassword,
      textInputAction: i == 0 ? TextInputAction.next : TextInputAction.done,
      onFieldSubmitted: i == 1 ? (_) => widget.onNext() : null,
      onChanged: (_) => setState(() {}),
      validator: (value) {
        if (value == null || value.isEmpty) return t.requiredField;
        if (i == 1) return value == widget.password.text ? null : t.mismatch;
        if (!InputValidators.lengthOk(value)) return t.lengthRule;
        if (!InputValidators.upper(value)) return t.upperRule;
        if (!InputValidators.lower(value)) return t.lowerRule;
        if (!InputValidators.digit(value)) return t.numberRule;
        return InputValidators.special(value) ? null : t.specialRule;
      },
      decoration: InputDecoration(
        labelText: i == 0 ? t.password : t.confirm,
        prefixIcon: const Icon(Icons.lock_outline_rounded),
        suffixIcon: IconButton(
          tooltip: _hidden[i] ? t.show : t.hide,
          onPressed: () => setState(() => _hidden[i] = !_hidden[i]),
          icon: Icon(
            _hidden[i]
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
          ),
        ),
      ),
    );
    Widget rule(bool met, String text) => Row(
      spacing: 10,
      children: [
        Icon(
          met ? Icons.check_circle : Icons.radio_button_unchecked,
          color: met ? context.accent : context.subtle,
          size: 19,
        ),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: met ? context.accent : context.subtle,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        passwordField(0),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              t.strength,
              style: TextStyle(color: context.ink, fontWeight: FontWeight.bold),
            ),
            Text(
              ['', t.weak, t.fair, t.strong][level],
              style: TextStyle(color: color, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Row(
          spacing: 6,
          children: List.generate(
            3,
            (i) => Expanded(
              child: Container(
                height: 5,
                decoration: BoxDecoration(
                  color: i < level ? color : context.line,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        passwordField(1),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.panel,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            spacing: 6,
            children: [
              rule(length, t.lengthRule),
              rule(InputValidators.upper(p), t.upperRule),
              rule(InputValidators.lower(p), t.lowerRule),
              rule(InputValidators.digit(p), t.numberRule),
              rule(InputValidators.special(p), t.specialRule),
              rule(same, t.matchRule),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(t.demo, style: TextStyle(color: context.subtle, fontSize: 13)),
      ],
    );
  }
}

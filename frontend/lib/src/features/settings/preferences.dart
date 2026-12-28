import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Preferences extends ChangeNotifier {
  Preferences(this.storage);
  final SharedPreferencesAsync storage;
  bool arabic = true;
  ThemeMode mode = ThemeMode.light;
  bool fahrenheit = false;
  bool failed = false;
  Future<void> load() async {
    try {
      arabic = await storage.getBool('arabic') ?? true;
      mode =
          ThemeMode.values.asNameMap()[await storage.getString('theme')] ??
          ThemeMode.light;
      fahrenheit = await storage.getBool('fahrenheit') ?? false;
    } on Exception {
      failed = true;
    }
  }

  Future<void> _pending = Future.value();
  void _save(Future<void> Function() write) {
    notifyListeners();
    _pending = _pending.then((_) async {
      try {
        await write();
      } on Exception {
        failed = true;
        notifyListeners();
      }
    });
  }

  void language(bool value) {
    arabic = value;
    _save(() => storage.setBool('arabic', value));
  }

  void theme(ThemeMode value) {
    mode = value;
    _save(() => storage.setString('theme', value.name));
  }

  void unit(bool value) {
    fahrenheit = value;
    _save(() => storage.setBool('fahrenheit', value));
  }
}

class PreferencesScope extends InheritedNotifier<Preferences> {
  const PreferencesScope({
    super.key,
    required super.notifier,
    required super.child,
  });
  static bool useFahrenheit(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<PreferencesScope>()
          ?.notifier
          ?.fahrenheit ??
      false;

  static Preferences of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PreferencesScope>()!.notifier!;
}

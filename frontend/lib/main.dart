import 'package:shared_preferences/shared_preferences.dart';

import 'src/features/settings/preferences.dart';

import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'src/features/auth/login_screen.dart';
import 'src/theme/app_theme.dart';
import 'src/core/lan.dart';
import 'src/core/lan_overlay.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = Preferences(SharedPreferencesAsync());
  await preferences.load();
  runApp(MainApp(preferences: preferences));
}

class MainApp extends StatelessWidget {
  const MainApp({super.key, required this.preferences});
  final Preferences preferences;
  @override
  Widget build(BuildContext context) => PreferencesScope(
    notifier: preferences,
    child: ListenableBuilder(
      listenable: preferences,
      builder: (context, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Fresh Guard',
        builder: Lan.enabled
            ? (context, child) => LanOverlay(child: child!)
            : null,
        locale: Locale(preferences.arabic ? 'ar' : 'en'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          CountryLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        theme: appTheme,
        darkTheme: darkTheme,
        themeMode: preferences.mode,
        home: LoginScreen(
          onToggleLanguage: () => preferences.language(!preferences.arabic),
        ),
      ),
    ),
  );
}

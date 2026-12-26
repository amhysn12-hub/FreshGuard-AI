import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../localization/app_strings.dart';
import '../auth/registration_data.dart';
import '../auth/in_memory_auth_repository.dart';
import '../auth/auth_repository.dart';
import '../home/widgets/home_bottom_navigation.dart';
import 'preferences.dart';
import 'edit_screen.dart';
import 'support.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.profile, required this.auth});
  final MerchantProfile profile;
  final AuthRepository auth;

  @override
  Widget build(BuildContext context) {
    final prefs = PreferencesScope.of(context);
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final t = AppStrings(ar);
    String tr(String a, String e) => ar ? a : e;
    final themes = {
      ThemeMode.light: tr('فاتح', 'Light'),
      ThemeMode.dark: tr('داكن', 'Dark'),
      ThemeMode.system: tr('حسب النظام', 'System'),
    };
    final language = tr('اللغة', 'Language'),
        theme = tr('المظهر', 'Appearance'),
        unit = tr('وحدة الحرارة', 'Temperature unit');
    final exit = tr('تسجيل الخروج', 'Sign out');
    Future<void> select<T>(
      String title,
      Map<T, String> choices,
      T selected,
      ValueChanged<T> apply,
    ) async {
      final value = await showModalBottomSheet<T>(
        context: context,
        showDragHandle: true,
        useSafeArea: true,
        builder: (c) => SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: Theme.of(c).textTheme.titleLarge),
                for (final item in choices.entries)
                  ListTile(
                    selected: item.key == selected,
                    title: Text(item.value),
                    trailing: item.key == selected
                        ? const Icon(Icons.check_circle)
                        : null,
                    onTap: () => Navigator.pop(c, item.key),
                  ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      );
      if (context.mounted && value != null && value != selected) apply(value);
    }

    Future<void> logout() async {
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(exit),
          content: Text(
            tr('هل أنت متأكد من تسجيل الخروج؟', 'Sign out of this account?'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(MaterialLocalizations.of(c).cancelButtonLabel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(
                exit,
                style: TextStyle(color: Theme.of(c).colorScheme.error),
              ),
            ),
          ],
        ),
      );
      if (yes == true && context.mounted) Navigator.pop(context, -1);
    }

    Widget row(
      IconData icon,
      String label,
      VoidCallback action, [
      String? value,
    ]) => ListTile(
      leading: Icon(icon, color: context.accent),
      title: Text(
        label,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: context.ink,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (value != null)
            Text(value, style: TextStyle(color: context.subtle)),
          const SizedBox(width: 6),
          Icon(
            Icons.arrow_forward_ios_rounded,
            size: 14,
            color: context.subtle,
          ),
        ],
      ),
      onTap: action,
    );
    Widget group(String title, List<Widget> items) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 9),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 18,
              color: context.ink,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Material(
          color: context.panel,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: context.line),
          ),
          child: Column(
            children: [
              for (final (i, item) in items.indexed) ...[
                if (i > 0)
                  Divider(
                    indent: 16,
                    endIndent: 16,
                    height: 1,
                    color: context.line,
                  ),
                item,
              ],
            ],
          ),
        ),
      ],
    );
    void open(Widget page) =>
        Navigator.push<void>(context, MaterialPageRoute(builder: (_) => page));
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: context.panel,
        foregroundColor: context.ink,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: SizedBox(
                width: 38,
                height: 40,
                child: OverflowBox(
                  minWidth: 66,
                  maxWidth: 66,
                  minHeight: 66,
                  maxHeight: 66,
                  child: Transform.translate(
                    offset: const Offset(-1, 7),
                    child: Image.asset(
                      'assets/images/logo/fresh_guard_original.jpeg',
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              t.settings,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        actions: [const BackButton()],
      ),
      bottomNavigationBar: HomeBottomNavigation(
        selectedIndex: -1,
        onSelect: (i) {
          if (i == 1) {
            open(const SupportScreen(topic: Topic.alerts));
          } else {
            Navigator.pop(context, i);
          }
        },
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            children: [
              group(tr('الحساب والأمان', 'Account & security'), [
                if (auth is! InMemoryAuthRepository)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      tr(
                        'بيانات الحساب للعرض فقط حاليًا. يمكنك مراجعتها من «حسابي».',
                        'Account details are currently read-only. View them in My account.',
                      ),
                    ),
                  )
                else
                  for (final edit in Edit.values)
                    row(
                      edit.icon,
                      edit.label(ar),
                      () => open(
                        EditScreen(
                          edit: edit,
                          profile: profile,
                          auth: auth as InMemoryAuthRepository,
                        ),
                      ),
                    ),
              ]),
              group(tr('تفضيلات التطبيق', 'App preferences'), [
                row(
                  Icons.language,
                  language,
                  () => select(
                    language,
                    {true: 'العربية', false: 'English'},
                    prefs.arabic,
                    prefs.language,
                  ),
                  tr('العربية', 'English'),
                ),
                row(
                  Icons.contrast_rounded,
                  theme,
                  () => select(theme, themes, prefs.mode, prefs.theme),
                  themes[prefs.mode],
                ),
                row(
                  Icons.thermostat,
                  unit,
                  () => select(
                    unit,
                    {false: 'Celsius (°C)', true: 'Fahrenheit (°F)'},
                    prefs.fahrenheit,
                    prefs.unit,
                  ),
                  prefs.fahrenheit ? '°F' : '°C',
                ),
                if (prefs.failed)
                  Text(
                    tr(
                      'تعذّر حفظ التفضيلات أو استعادتها',
                      'Could not save or load preferences',
                    ),
                  ),
              ]),
              group(t.alerts, [
                row(
                  Topic.alerts.icon,
                  Topic.alerts.label(ar),
                  () => open(const SupportScreen(topic: Topic.alerts)),
                ),
              ]),
              group(tr('الخصوصية والدعم', 'Privacy & support'), [
                for (final topic in Topic.values.skip(1))
                  row(
                    topic.icon,
                    topic.label(ar),
                    () => open(SupportScreen(topic: topic)),
                  ),
              ]),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                  side: BorderSide(color: Theme.of(context).colorScheme.error),
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: logout,
                icon: const Icon(Icons.logout),
                label: Text(exit),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  version,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.subtle),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

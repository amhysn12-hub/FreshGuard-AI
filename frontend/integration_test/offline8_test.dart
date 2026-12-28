import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:fresh_guard/src/features/auth/server_auth.dart';
import 'package:fresh_guard/src/features/settings/edit_screen.dart';
import 'package:fresh_guard/src/theme/app_theme.dart';

import '../test/server_auth_test.dart' as f;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('No false save when account service is unavailable', (t) async {
    final client = f.Fake();
    final auth = ServerAuth(
      client,
      f.Store(),
      clock: () => DateTime.utc(2026, 12, 26, 10),
    );
    final profile = await auth.login(
      'a@example.org',
      'sample',
      remember: false,
    );
    client.fail = 'update';
    await t.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: EditScreen(edit: Edit.email, profile: profile, auth: auth),
      ),
    );
    await t.pumpAndSettle();
    for (final (i, v) in [
      'different@example.org',
      'different@example.org',
      'Demo!TestPassword123',
    ].indexed) {
      final field = find.byType(TextFormField).at(i);
      await t.ensureVisible(field);
      await t.enterText(field, v);
      await t.pump();
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    final save = find.text('Save changes');
    await t.ensureVisible(save);
    await t.pumpAndSettle();
    await t.tap(save);
    await t.pump(const Duration(milliseconds: 650));
    expect(find.textContaining('Save unconfirmed'), findsOneWidget);
    expect(profile.data.email, 'a@example.org');
    expect(find.byType(EditScreen), findsOneWidget);
    client.fail = null;
    expect((await auth.profile()).data.email, 'a@example.org');
    expect(await auth.logout(), isTrue);
    await t.pumpWidget(const SizedBox.shrink());
  });
}

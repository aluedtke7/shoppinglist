import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shoppinglist/classic/component/custom_themes.dart' as classic;
import 'package:shoppinglist/classic/view/login_page.dart' as classic;
import 'package:shoppinglist/component/custom_themes.dart';
import 'package:shoppinglist/model/pref_keys.dart';
import 'package:shoppinglist/provider/pocket_base_prov.dart';
import 'package:shoppinglist/service/config_service.dart';
import 'package:shoppinglist/src/generated/i18n/app_localizations.dart';
import 'package:shoppinglist/view/login_page.dart';
import 'package:theme_provider/theme_provider.dart';

import 'load_roboto.dart';

const _oldUrl = 'https://www.slapp.example.com';
const _newUrl = 'https://slapp.example.com';

/// Records the server a login goes to instead of contacting it.
class FakePocketBaseProvider extends PocketBaseProvider {
  final loginUrls = <String>[];

  @override
  Future<void> login(String email, String password) async => loginUrls.add(serverUrl.value);
}

Future<void> _pumpLogin(WidgetTester tester, PocketBaseProvider pbp, List<AppTheme> themes, Widget page) async {
  tester.view.physicalSize = const Size(800, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ChangeNotifierProvider<PocketBaseProvider>.value(
      value: pbp,
      child: ThemeProvider(
        themes: themes,
        child: MaterialApp(
          theme: themes.first.data,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: page,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _login(WidgetTester tester) async {
  await tester.enterText(find.byType(TextFormField).first, 'anna@example.com');
  await tester.enterText(find.byType(TextFormField).last, 'secret');
  await tester.tap(find.text('Login...'));
  await tester.pumpAndSettle();
}

Future<void> _enterUrl(WidgetTester tester, String url) async {
  await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextFormField)), url);
  await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(ElevatedButton)));
  await tester.pumpAndSettle();
}

void main() {
  late FakePocketBaseProvider pbp;

  setUpAll(loadRoboto);

  setUp(() {
    SharedPreferences.setMockInitialValues({PrefKeys.serverUrlPrefsKey: _oldUrl});
    FlutterSecureStorage.setMockInitialValues({});
    pbp = FakePocketBaseProvider();
  });

  testWidgets('uses the url changed on the login page without a restart', (tester) async {
    await pbp.ensurePocketBaseIsLoaded(); // already connected to the old server
    await _pumpLogin(tester, pbp, customThemes, const LoginPage());

    await tester.tap(find.text('change'));
    await tester.pumpAndSettle();
    await _enterUrl(tester, _newUrl);
    await _login(tester);

    expect(pbp.loginUrls, [_newUrl]);
    expect(await getServerUrl(), _newUrl);
  });

  for (final (name, themes, page) in [
    ('modern', customThemes, const LoginPage() as Widget),
    ('classic', classic.customThemes, const classic.LoginPage() as Widget),
  ]) {
    testWidgets('$name login keeps the url changed in the menu', (tester) async {
      await pbp.ensurePocketBaseIsLoaded();
      await _pumpLogin(tester, pbp, themes, page);

      await pbp.changeServerUrl(_newUrl);
      await tester.pumpAndSettle();
      await _login(tester);

      expect(pbp.loginUrls, [_newUrl]);
      expect(await getServerUrl(), _newUrl);
    });
  }

  testWidgets('classic login can be used after configuring the first url', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _pumpLogin(tester, pbp, classic.customThemes, const classic.LoginPage());

    await tester.tap(find.text('Configure server url'));
    await tester.pumpAndSettle();
    await _enterUrl(tester, _newUrl);
    await _login(tester);

    expect(pbp.loginUrls, [_newUrl]);
    expect(await getServerUrl(), _newUrl);
  });
}

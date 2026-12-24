import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shoppinglist/classic/view/active_page.dart' as classic;
import 'package:shoppinglist/classic/view/login_page.dart' as classic;
import 'package:shoppinglist/main.dart';
import 'package:shoppinglist/model/pref_keys.dart';
import 'package:shoppinglist/provider/pocket_base_prov.dart';
import 'package:shoppinglist/provider/ui_style_provider.dart';
import 'package:shoppinglist/view/active_page.dart';
import 'package:shoppinglist/view/login_page.dart';

import 'load_roboto.dart';

const _oldUrl = 'https://old.example.com';
const _newUrl = 'https://new.example.com';

/// A token that is valid until 2100, as far as the client can tell.
final _token = ['{}', '{"exp":4102444800}', 'x'].map((part) => base64Url.encode(utf8.encode(part))).join('.');

/// Uses the real login state, but never contacts a server.
class OfflinePocketBaseProvider extends PocketBaseProvider {
  @override
  Future<void> resubscribeActive(Object subscriber) async {}

  @override
  Future<void> unsubscribeActive(Object subscriber) async {}

  @override
  Future<void> fetchActive([bool doReload = false]) async {}

  @override
  Future<void> fetchAllRecipes([bool doReload = false]) async {}
}

void main() {
  setUpAll(loadRoboto);

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({PrefKeys.accessTokenSecureKey: _token});
    PackageInfo.setMockInitialValues(
        appName: 'shoppinglist', packageName: 'test', version: '1', buildNumber: '1', buildSignature: '');
  });

  Future<String?> savedToken() => const FlutterSecureStorage().read(key: PrefKeys.accessTokenSecureKey);

  test('keeps the login when the server stays the same', () async {
    SharedPreferences.setMockInitialValues({PrefKeys.serverUrlPrefsKey: _oldUrl});
    final pbp = OfflinePocketBaseProvider();
    addTearDown(pbp.logout);
    await pbp.tryAutoLogin();

    await pbp.changeServerUrl(_oldUrl);

    expect(pbp.isAuth, isTrue);
    expect(await savedToken(), _token);
  });

  for (final (style, activePage, loginPage, openSettings) in [
    (UiStyle.modern, ActivePage, LoginPage, Icons.dns_outlined),
    (UiStyle.classic, classic.ActivePage, classic.LoginPage, Icons.settings),
  ]) {
    testWidgets('${style.name}: changing the server logs out and returns to the login', (tester) async {
      SharedPreferences.setMockInitialValues({
        PrefKeys.serverUrlPrefsKey: _oldUrl,
        PrefKeys.accessNamePrefsKey: 'Zoe',
        PrefKeys.uiStylePrefsKey: style.name,
      });
      final pbp = OfflinePocketBaseProvider();
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<PocketBaseProvider>.value(value: pbp),
          ChangeNotifierProvider.value(value: await UiStyleProvider.load()),
        ],
        child: const MyApp(),
      ));
      await tester.pumpAndSettle();
      expect(find.byType(activePage), findsOneWidget);

      if (style == UiStyle.modern) {
        await tester.tap(find.text('Z'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byIcon(openSettings));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextFormField)), _newUrl);
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(ElevatedButton)));
      await tester.pumpAndSettle();

      expect(find.byType(loginPage), findsOneWidget);
      expect(find.byType(activePage), findsNothing);
      expect(pbp.serverUrl.value, _newUrl);
      expect(await savedToken(), isNull);
      expect(tester.takeException(), isNull);
    });
  }
}

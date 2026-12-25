// Creates all screenshots of the README.md in both UI styles. Run it in the project root folder:
//
//     flutter test tool/screenshots/create_screenshots.dart
//
// The real app runs here as a widget test, so neither a device nor a PocketBase server is needed.

// This is a test, just not located in the test folder.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shoppinglist/application.dart';
import 'package:shoppinglist/main.dart';
import 'package:shoppinglist/model/pref_keys.dart';
import 'package:shoppinglist/provider/pocket_base_prov.dart';
import 'package:shoppinglist/provider/ui_style_provider.dart';
import 'package:shoppinglist/view/active_page.dart';
import 'package:shoppinglist/view/article_page.dart';
import 'package:shoppinglist/view/recipe_page.dart';
import 'package:theme_provider/theme_provider.dart';

import '../../test/load_roboto.dart';
import 'fake_pocketbase.dart';

/// The url shown in the app. All requests end up at the fake server, whatever the url is.
const _serverUrl = 'https://pocketbase.example.com';

const _size = Size(400, 860);
const _pixelRatio = 2.0;

class _RedirectToFakeServer extends HttpOverrides {
  _RedirectToFakeServer(this.port);

  final int port;

  @override
  HttpClient createHttpClient(SecurityContext? context) => super.createHttpClient(context)
    ..findProxy = ((_) => 'DIRECT')
    ..connectionFactory = (_, __, ___) => Socket.startConnect(InternetAddress.loopbackIPv4, port);
}

/// Loads the fonts of the app, including the icons. Tests don't do this on their own.
Future<void> _loadAppFonts() async {
  final manifest = json.decode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final font in manifest) {
    final loader = FontLoader(font['family'] as String);
    for (final file in font['fonts'] as List) {
      loader.addFont(rootBundle.load(file['asset'] as String));
    }
    await loader.load();
  }
}

/// Like pumpAndSettle, but also lets the requests to the fake server and the decoding of images finish.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  late FakePocketBase server;

  setUpAll(() async {
    await loadRoboto();
    await _loadAppFonts();
    server = await FakePocketBase.start();
    HttpOverrides.global = _RedirectToFakeServer(server.port);
    WidgetsApp.debugAllowBannerOverride = false;
    EditableText.debugDeterministicCursor = true;
  });

  tearDownAll(() => server.stop());

  for (final style in UiStyle.values) {
    testWidgets('screenshots of the ${style.name} style', (tester) async {
      tester.view.physicalSize = _size * _pixelRatio;
      tester.view.devicePixelRatio = _pixelRatio;
      addTearDown(tester.view.reset);
      debugDisableShadows = false;

      server.isHealthy = true;
      SharedPreferences.setMockInitialValues({
        PrefKeys.serverUrlPrefsKey: _serverUrl,
        PrefKeys.uiStylePrefsKey: style.name,
      });
      FlutterSecureStorage.setMockInitialValues({});
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/local_auth'),
        (call) async => call.method == 'getEnrolledBiometrics' ? <String>[] : false,
      );
      final version = RegExp(r'^version: (.+)\+(.+)$', multiLine: true)
          .firstMatch(File('pubspec.yaml').readAsStringSync())!;
      PackageInfo.setMockInitialValues(
          appName: 'shoppinglist', packageName: '', version: version[1]!, buildNumber: version[2]!, buildSignature: '');

      final boundaryKey = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundaryKey,
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => PocketBaseProvider()),
              ChangeNotifierProvider.value(value: await UiStyleProvider.load()),
            ],
            child: const MyApp(),
          ),
        ),
      );
      Intl.defaultLocale = 'en';
      APPLIC().onLocaleChanged(const Locale('en', ''));
      await _settle(tester);

      Future<void> tap(Finder finder) async {
        await tester.tap(finder);
        await _settle(tester);
      }

      /// As long as a row is swiped open, a tap on any other row only closes it.
      Future<void> closeSwipedRow(Finder otherRow) async {
        await tester.tap(otherRow, warnIfMissed: false);
        await _settle(tester);
      }

      Future<void> swipe(Finder finder, double dx) async {
        await tester.drag(finder, Offset(dx, 0));
        await _settle(tester);
      }

      Future<void> openPage(String routeName) async {
        tester.state<NavigatorState>(find.byType(Navigator).first).pushReplacementNamed(routeName);
        await _settle(tester);
      }

      Future<void> setTheme(String id) async {
        ThemeProvider.controllerOf(tester.element(find.byType(Scaffold).first)).setTheme(id);
        await _settle(tester);
      }

      Future<void> screenshot(String name) async {
        final boundary = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: _pixelRatio);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File('screenshots/${style.name}/$name.png');
          await file.create(recursive: true);
          await file.writeAsBytes(png!.buffer.asUint8List());
        });
      }

      final isModern = style == UiStyle.modern;
      final openMenu = isModern ? find.byTooltip('menu') : find.byTooltip('Open navigation menu');

      // --- Login ---
      await tester.enterText(find.byType(TextFormField).first, 'anna@example.com');
      await tester.enterText(find.byType(TextFormField).last, 'password');
      FocusManager.instance.primaryFocus?.unfocus();
      await _settle(tester);
      await screenshot('login');
      await tap(isModern ? find.text('change') : find.byIcon(Icons.settings));
      await screenshot('server_connection');
      await tap(find.text('Cancel'));
      await tap(find.text('Login...'));

      // --- Shopping list ---
      await screenshot('shopping_list');
      await setTheme('dark-cyan');
      await screenshot('dark_theme');
      await setTheme('light-blue');
      await swipe(find.textContaining('Apples'), 250);
      await screenshot('swipe_right');
      await closeSwipedRow(find.textContaining('Carrots'));
      await swipe(find.textContaining('Carrots'), -250);
      await screenshot('swipe_left');
      await closeSwipedRow(find.textContaining('Apples'));
      await tap(find.byTooltip('search article'));
      await tester.enterText(find.byType(TextField), 'cheese');
      await tester.pump(const Duration(seconds: 1)); // the search is debounced
      await _settle(tester);
      await screenshot('search_article');
      await tap(find.text('Back'));
      await tap(find.byTooltip('select recipe'));
      await screenshot('select_recipe');
      await tap(find.text('Cancel'));
      await tap(find.byTooltip('end shopping'));
      await screenshot('end_shopping');
      await tap(find.text('No'));

      // --- Articles and recipes ---
      await openPage(ArticlePage.routeName);
      await screenshot('article_list');
      await tap(find.text('Baguette'));
      await screenshot('change_article');
      await tester.pageBack();
      await _settle(tester);
      await openPage(RecipePage.routeName);
      await screenshot('recipe_list');
      await tap(find.text('Spaghetti bolognese'));
      await screenshot('change_recipe');
      await tap(find.text('Cancel'));

      // --- Menu ---
      await openPage(ActivePage.routeName);
      await tap(openMenu);
      await screenshot('menu');
      await tester.tapAt(Offset(_size.width - 10, 100));
      await _settle(tester);
      server.isHealthy = false;
      await tester.pump(const Duration(seconds: 10)); // the interval of the health check
      await _settle(tester);
      await screenshot('no_connection');
      server.isHealthy = true;
      await tester.pump(const Duration(seconds: 10));
      await _settle(tester);
      await tap(openMenu);
      await tap(find.text('logout'));
      await screenshot('logout');
      await tap(find.text('Yes'));

      await tester.pump(const Duration(seconds: 20)); // idle connections are closed by a timer
      debugDisableShadows = true;
    });
  }
}

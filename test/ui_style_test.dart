import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shoppinglist/classic/component/article_card.dart';
import 'package:shoppinglist/classic/view/active_page.dart' as classic;
import 'package:shoppinglist/classic/view/article_page.dart' as classic;
import 'package:shoppinglist/classic/view/login_page.dart' as classic;
import 'package:shoppinglist/classic/view/recipe_edit_page.dart' as classic;
import 'package:shoppinglist/classic/view/recipe_page.dart' as classic;
import 'package:shoppinglist/component/active_article_tile.dart';
import 'package:shoppinglist/main.dart';
import 'package:shoppinglist/model/article.dart';
import 'package:shoppinglist/model/pref_keys.dart';
import 'package:shoppinglist/provider/pocket_base_prov.dart';
import 'package:shoppinglist/provider/ui_style_provider.dart';
import 'package:shoppinglist/view/active_page.dart';
import 'package:shoppinglist/view/login_page.dart';
import 'package:theme_provider/theme_provider.dart';

import 'load_roboto.dart';

/// Never talks to a PocketBase server.
class FakePocketBaseProvider extends PocketBaseProvider {
  FakePocketBaseProvider({required this.isAuth});

  final subscribers = <Object>{};

  @override
  final bool isAuth;

  @override
  bool get isHealthy => true;

  @override
  String get userName => 'Anna';

  @override
  List<Article> get activeArticles => const [Article(id: '1', shop: 'Edeka', article: 'Milch', amount: 2, active: true)];

  @override
  Future<bool> tryAutoLogin() async => false;

  @override
  Future<void> resubscribeActive(Object subscriber) async => subscribers.add(subscriber);

  @override
  Future<void> unsubscribeActive(Object subscriber) async => subscribers.remove(subscriber);

  @override
  Future<void> fetchActive([bool doReload = false]) async {}

  @override
  Future<void> fetchAllArticles([bool doReload = false]) async {}

  @override
  Future<void> fetchAllRecipes([bool doReload = false]) async {}
}

Future<void> _pumpApp(WidgetTester tester, PocketBaseProvider pbp) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<PocketBaseProvider>.value(value: pbp),
        ChangeNotifierProvider.value(value: await UiStyleProvider.load()),
      ],
      child: const MyApp(),
    ),
  );
  await tester.pumpAndSettle();
}

/// The switch has the same icon in both styles.
Future<void> _tapSwitch(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.auto_awesome_outlined));
  await tester.pumpAndSettle();
}

Future<void> _tapDrawerEntry(WidgetTester tester, String title) async {
  await tester.tap(find.byTooltip('Open navigation menu'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile, title));
  await tester.pumpAndSettle();
}

String _themeId(WidgetTester tester, Type page) => ThemeProvider.themeOf(tester.element(find.byType(page))).id;

void main() {
  setUpAll(loadRoboto);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/local_auth'),
      (call) async => call.method == 'getEnrolledBiometrics' ? <String>[] : false,
    );
    PackageInfo.setMockInitialValues(
      appName: 'shoppinglist',
      packageName: 'de.luedtke.shoppinglist',
      version: '1.3.0',
      buildNumber: '3',
      buildSignature: '',
    );
  });

  test('uses the modern style by default and remembers the selected one', () async {
    final provider = await UiStyleProvider.load();
    expect(provider.style, UiStyle.modern);

    await provider.toggle();
    expect((await UiStyleProvider.load()).style, UiStyle.classic);

    await provider.toggle();
    expect((await UiStyleProvider.load()).style, UiStyle.modern);
  });

  testWidgets('switches between both styles when logged in', (tester) async {
    final pbp = FakePocketBaseProvider(isAuth: true);
    await _pumpApp(tester, pbp);
    expect(find.byType(ActivePage), findsOneWidget);
    expect(find.byType(ActiveArticleTile), findsOneWidget);

    await tester.tap(find.text('A')); // user initial, opens the menu
    await tester.pumpAndSettle();
    await _tapSwitch(tester);
    expect(find.byType(classic.ActivePage), findsOneWidget);
    expect(find.byType(ActivePage), findsNothing);
    expect(find.byType(ArticleCard), findsOneWidget);
    expect(pbp.subscribers, hasLength(1));

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await _tapSwitch(tester);
    expect(find.byType(ActivePage), findsOneWidget);
    expect(find.byType(classic.ActivePage), findsNothing);
    expect(pbp.subscribers, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('switches between both styles on the login page', (tester) async {
    await _pumpApp(tester, FakePocketBaseProvider(isAuth: false));
    expect(find.byType(LoginPage), findsOneWidget);

    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    await _tapSwitch(tester);
    expect(find.byType(classic.LoginPage), findsOneWidget);

    await _tapSwitch(tester);
    expect(find.byType(LoginPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps the selected theme when switching', (tester) async {
    await _pumpApp(tester, FakePocketBaseProvider(isAuth: true));
    ThemeProvider.controllerOf(tester.element(find.byType(ActivePage))).setTheme('dark-orange');
    await tester.pumpAndSettle();

    await tester.tap(find.text('A'));
    await tester.pumpAndSettle();
    await _tapSwitch(tester);

    expect(_themeId(tester, classic.ActivePage), 'dark-orange');
  });

  testWidgets('asks before the switch discards a recipe being edited', (tester) async {
    SharedPreferences.setMockInitialValues({PrefKeys.uiStylePrefsKey: UiStyle.classic.name});
    await _pumpApp(tester, FakePocketBaseProvider(isAuth: true));
    final navigator = Navigator.of(tester.element(find.byType(classic.ActivePage)));
    navigator.pushNamed(classic.RecipeEditPage.routeName);
    await tester.pumpAndSettle();
    // Another page on top still keeps the edited recipe below.
    navigator.pushNamed(classic.ArticlePage.routeName);
    await tester.pumpAndSettle();

    Future<void> switchAndAnswer(int button) async {
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await _tapSwitch(tester);
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(ElevatedButton)).at(button));
      await tester.pumpAndSettle();
    }

    await switchAndAnswer(0); // no
    expect(find.byType(classic.ArticlePage), findsOneWidget);
    tester.state<ScaffoldState>(find.byType(Scaffold).last).closeDrawer();
    await tester.pumpAndSettle();

    await switchAndAnswer(1); // yes
    expect(find.byType(ActivePage), findsOneWidget);
  });

  testWidgets('navigates to the classic pages from the drawer', (tester) async {
    SharedPreferences.setMockInitialValues({PrefKeys.uiStylePrefsKey: UiStyle.classic.name});
    await _pumpApp(tester, FakePocketBaseProvider(isAuth: true));

    final context = tester.element(find.byType(classic.ActivePage));
    final isGerman = Localizations.localeOf(context).languageCode == 'de';

    await _tapDrawerEntry(tester, isGerman ? 'Artikelliste' : 'article list');
    expect(find.byType(classic.ArticlePage), findsOneWidget);

    await _tapDrawerEntry(tester, isGerman ? 'Rezepte' : 'recipes');
    expect(find.byType(classic.RecipePage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

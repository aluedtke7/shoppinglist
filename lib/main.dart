import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:theme_provider/theme_provider.dart';

import 'package:shoppinglist/application.dart';
import 'package:shoppinglist/classic/component/custom_themes.dart' as classic;
import 'package:shoppinglist/classic/view/active_page.dart' as classic;
import 'package:shoppinglist/classic/view/article_edit_page.dart' as classic;
import 'package:shoppinglist/classic/view/article_page.dart' as classic;
import 'package:shoppinglist/classic/view/login_page.dart' as classic;
import 'package:shoppinglist/classic/view/recipe_edit_page.dart' as classic;
import 'package:shoppinglist/classic/view/recipe_page.dart' as classic;
import 'package:shoppinglist/component/custom_themes.dart';
import 'package:shoppinglist/component/update_banner.dart';
import 'package:shoppinglist/provider/pocket_base_prov.dart';
import 'package:shoppinglist/provider/ui_style_provider.dart';
import 'package:shoppinglist/provider/update_provider.dart';
import 'package:shoppinglist/service/update_service.dart';
import 'package:shoppinglist/src/generated/i18n/app_localizations.dart';
import 'package:shoppinglist/view/active_page.dart';
import 'package:shoppinglist/view/article_edit_page.dart';
import 'package:shoppinglist/view/article_page.dart';
import 'package:shoppinglist/view/recipe_edit_page.dart';
import 'package:shoppinglist/view/recipe_page.dart';
import 'package:shoppinglist/view/login_page.dart';
import 'package:shoppinglist/view/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final uiStyle = await UiStyleProvider.load();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (context) => PocketBaseProvider()),
        ChangeNotifierProvider.value(value: uiStyle),
        // The releases on GitHub contain an app for Android only.
        if (!kIsWeb && Platform.isAndroid)
          ChangeNotifierProvider(create: (context) => UpdateProvider(UpdateService())..check()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  Locale? _locale;

  @override
  void initState() {
    super.initState();
    final String initialLanguage;
    if (kIsWeb) {
      initialLanguage = PlatformDispatcher.instance.locale.languageCode;
    } else {
      initialLanguage = Platform.localeName.substring(0, 2);
    }
    _locale = Locale(initialLanguage);
    Intl.defaultLocale = initialLanguage;
    APPLIC().onLocaleChanged = onLocaleChange;
  }

  void onLocaleChange(Locale locale) {
    setState(() {
      debugPrint('onLocaleChange: ${locale.languageCode}');
      _locale = locale;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isClassic = context.watch<UiStyleProvider>().style == UiStyle.classic;

    return ThemeProvider(
      // Both styles use the same theme ids. The key makes a switch rebuild everything below, so the
      // new style starts with its own version of the saved theme and without pages of the old style.
      key: ValueKey(isClassic),
      onThemeChanged: (oldTheme, newTheme) {
        debugPrint('Theme: ${newTheme.id}');
      },
      loadThemeOnInit: true,
      saveThemesOnChange: true,
      themes: isClassic ? classic.customThemes : customThemes,
      child: ThemeConsumer(
        child: Consumer<PocketBaseProvider>(
          builder: (context, pbp, _) => MaterialApp(
            title: 'Shoppinglist',
            builder: (ctx, child) => SafeArea(
              top: false,
              bottom: true,
              child: Column(children: [Expanded(child: child!), const UpdateBanner()]),
            ),
            theme: ThemeProvider.themeOf(context).data,
            locale: _locale,
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: APPLIC().supportedLocales(),
            home: pbp.isAuth
                ? (isClassic ? const classic.ActivePage() : const ActivePage())
                : FutureBuilder(
                    future: pbp.tryAutoLogin(),
                    builder: (context, snapshot) => snapshot.connectionState == ConnectionState.waiting
                        ? const SplashScreen()
                        : (isClassic ? const classic.LoginPage() : const LoginPage()),
                  ),
            routes: {
              // LoginPage.routeName: (context) => const LoginPage(),
              // --- Views/Pages ---
              ActivePage.routeName: (context) => isClassic ? const classic.ActivePage() : const ActivePage(),
              ArticlePage.routeName: (context) => isClassic ? const classic.ArticlePage() : const ArticlePage(),
              RecipePage.routeName: (context) => isClassic ? const classic.RecipePage() : const RecipePage(),
              // --- Edits ---
              ArticleEditPage.routeName: (context) => isClassic ? const classic.ArticleEditPage() : const ArticleEditPage(),
              RecipeEditPage.routeName: (context) => isClassic ? const classic.RecipeEditPage() : const RecipeEditPage(),
            },
          ),
        ),
      ),
    );
  }
}

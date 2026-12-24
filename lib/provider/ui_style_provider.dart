import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shoppinglist/model/pref_keys.dart';

enum UiStyle { classic, modern }

/// Holds the UI style selected by the user and remembers it across app starts.
class UiStyleProvider extends ChangeNotifier {
  UiStyleProvider(this._style);

  UiStyle _style;

  UiStyle get style => _style;

  static Future<UiStyleProvider> load() async {
    final prefs = await SharedPreferences.getInstance();
    final isClassic = prefs.getString(PrefKeys.uiStylePrefsKey) == UiStyle.classic.name;
    return UiStyleProvider(isClassic ? UiStyle.classic : UiStyle.modern);
  }

  Future<void> toggle() async {
    _style = _style == UiStyle.classic ? UiStyle.modern : UiStyle.classic;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PrefKeys.uiStylePrefsKey, _style.name);
  }
}

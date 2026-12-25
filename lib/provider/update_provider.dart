import 'package:flutter/widgets.dart';

import 'package:shoppinglist/service/update_service.dart';

/// Knows whether there is a new release and controls its installation.
class UpdateProvider extends ChangeNotifier {
  UpdateProvider(this._service) {
    _lifecycleListener = AppLifecycleListener(onResume: check);
  }

  static const _checkInterval = Duration(hours: 1);

  final UpdateService _service;
  late final AppLifecycleListener _lifecycleListener;
  DateTime? _lastCheck;
  String? _dismissedVersion;

  AppUpdate? _available;
  int? _progress;
  bool _hasFailed = false;

  /// The new release or null if the app is up to date.
  AppUpdate? get available => _available;

  /// Download progress in percent or null if there is no download running.
  int? get progress => _progress;

  bool get hasFailed => _hasFailed;

  Future<void> check() async {
    final now = DateTime.now();
    if (_lastCheck != null && now.difference(_lastCheck!) < _checkInterval) return;
    _lastCheck = now;
    try {
      final update = await _service.findUpdate();
      // A running download must keep its version.
      if (_progress != null || (update != null && update.version == _dismissedVersion)) return;
      _available = update;
      notifyListeners();
    } catch (e) {
      // Probably offline, so try again the next time the app is resumed.
      _lastCheck = null;
      debugPrint('Failed to check for updates: $e');
    }
  }

  /// Hides the update until the app is started again.
  void dismiss() {
    _dismissedVersion = _available?.version;
    _available = null;
    _hasFailed = false;
    notifyListeners();
  }

  Future<void> install() async {
    _progress = 0;
    _hasFailed = false;
    notifyListeners();
    try {
      await _service.downloadAndInstall(_available!, (percent) {
        if (percent == _progress) return;
        _progress = percent;
        notifyListeners();
      });
    } catch (e) {
      _hasFailed = true;
      debugPrint('Failed to install the update: $e');
    }
    _progress = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }
}

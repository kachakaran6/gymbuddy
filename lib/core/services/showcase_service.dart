import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Coordinates the interactive ShowcaseView onboarding tours across Home and
/// Workout Logger so first-time users understand the entire app flow.
class ShowcaseTourService {
  ShowcaseTourService._();

  static const String homeScope = 'gymbuddy_home_tour';
  static const String loggerScope = 'gymbuddy_logger_tour';

  static const String _homeTourKey = 'has_seen_home_showcase_v1';
  static const String _loggerTourKey = 'has_seen_logger_showcase_v1';

  /// Incremented whenever the user manually requests to replay the Home tour.
  static final ValueNotifier<int> homeReplayNotifier = ValueNotifier<int>(0);

  /// Incremented whenever the user manually requests to replay the Logger tour.
  static final ValueNotifier<int> loggerReplayNotifier = ValueNotifier<int>(0);

  static bool get _isTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  static Future<bool> shouldShowHomeTour() async {
    if (_isTestBinding) return false;
    try {
      final sp = await SharedPreferences.getInstance();
      return !(sp.getBool(_homeTourKey) ?? false);
    } catch (_) {
      return false;
    }
  }

  static Future<void> markHomeTourSeen() async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool(_homeTourKey, true);
    } catch (_) {}
  }

  static Future<bool> shouldShowLoggerTour() async {
    if (_isTestBinding) return false;
    try {
      final sp = await SharedPreferences.getInstance();
      return !(sp.getBool(_loggerTourKey) ?? false);
    } catch (_) {
      return false;
    }
  }

  static Future<void> markLoggerTourSeen() async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool(_loggerTourKey, true);
    } catch (_) {}
  }

  static Future<void> requestHomeTourReplay() async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool(_homeTourKey, false);
    } catch (_) {}
    homeReplayNotifier.value++;
  }

  static Future<void> requestLoggerTourReplay() async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool(_loggerTourKey, false);
    } catch (_) {}
    loggerReplayNotifier.value++;
  }
}

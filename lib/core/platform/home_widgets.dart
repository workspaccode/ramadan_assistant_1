import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tawabti_widgets/tawabti_widgets.dart';

/// Data for the Android home-screen widgets.
///
/// Each widget reads one JSON string from the app's shared preferences
/// (`FlutterSharedPreferences`, key prefixed `flutter.`), already localized,
/// so the native side only lays it out. Writing goes through
/// [SharedPreferences], which works in the UI engine and in the background
/// engine that runs lock-screen actions; [TawabtiWidgets.refresh] then asks
/// the widgets to redraw.
class HomeWidgets {
  static const prayersKey = 'widget_prayers';
  static const umrahKey = 'widget_umrah';
  static const wirdKey = 'widget_wird';
  static const tasbihLabelsKey = 'widget_tasbih_labels';
  static const wearLabelsKey = 'widget_wear_labels';

  /// Last JSON written per key, so unchanged data is not rewritten.
  static final _last = <String, String>{};

  /// [prayers]: today's five prayers in order, with local times.
  static Future<void> publishPrayers({
    required List<({String name, DateTime at, String time, bool done})> prayers,
    required ({String name, DateTime at, String time}) tomorrowFajr,
    required String nextLabel,
    required String inLabel,
    required String staleLabel,
  }) => _publish(prayersKey, {
    'items': [
      for (final p in prayers)
        {
          'name': p.name,
          'at': p.at.millisecondsSinceEpoch,
          'time': p.time,
          'done': p.done,
        },
    ],
    'tomorrow': {
      'name': tomorrowFajr.name,
      'at': tomorrowFajr.at.millisecondsSinceEpoch,
      'time': tomorrowFajr.time,
    },
    'labels': {'next': nextLabel, 'in': inLabel, 'stale': staleLabel},
  });

  static Future<void> publishUmrah({
    required bool active,
    required String title,
    required String body,
    required double percent,
    required String idle,
  }) => _publish(umrahKey, {
    'active': active,
    'title': title,
    'body': body,
    'progress': percent.round().clamp(0, 100),
    'idle': idle,
  });

  /// [day] is the local `yyyy-MM-dd` the status belongs to; the widget treats
  /// a status from another day as not done yet.
  static Future<void> publishWird({
    required String day,
    required String title,
    required String range,
    required bool done,
    required String status,
    required String pendingStatus,
  }) => _publish(wirdKey, {
    'day': day,
    'title': title,
    'range': range,
    'done': done,
    'status': status,
    'pending': pendingStatus,
  });

  /// Display names for the dhikr keys the counter stores, plus button text.
  static Future<void> publishTasbihLabels({
    required String title,
    required String plus,
    required Map<String, String> names,
  }) =>
      _publish(tasbihLabelsKey, {'title': title, 'plus': plus, 'names': names});

  /// Screen and button text for the Wear OS watch, in the app's language.
  static Future<void> publishWearLabels({
    required String language,
    required Map<String, String> labels,
  }) => _publish(wearLabelsKey, {'lang': language, 'labels': labels});

  /// Redraw without new data (the tasbih count is stored by the counter).
  static Future<void> refresh() => TawabtiWidgets.refresh();

  static Future<void> _publish(String key, Map<String, Object?> data) async {
    final json = jsonEncode(data);
    if (_last[key] == json) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, json);
      _last[key] = json;
      await TawabtiWidgets.refresh();
    } catch (e) {
      debugPrint('Home widget publish failed ($key): $e');
    }
  }
}

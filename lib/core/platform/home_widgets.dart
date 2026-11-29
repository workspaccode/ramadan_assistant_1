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
  static const wearDayKey = 'widget_wear_day';

  /// Last JSON written per key, so unchanged data is not rewritten.
  static final _last = <String, String>{};

  /// [prayers]: today's five prayers in order, with local times.
  static Future<void> publishPrayers({
    required List<
      ({String key, String name, DateTime at, String time, bool done})
    >
    prayers,
    required ({String name, DateTime at, String time}) tomorrowFajr,
    required String nextLabel,
    required String inLabel,
    required String staleLabel,
  }) => _publish(prayersKey, {
    'items': [
      for (final p in prayers)
        {
          'key': p.key,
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
    String done = '',
  }) => _publish(tasbihLabelsKey, {
    'title': title,
    'plus': plus,
    'names': names,
    // "Done · {target} of {target}" for the native completion alert.
    'done': done,
  });

  /// Screen and button text for the Wear OS watch, in the app's language.
  static Future<void> publishWearLabels({
    required String language,
    required Map<String, String> labels,
  }) => _publish(wearLabelsKey, {'lang': language, 'labels': labels});

  /// The rest of "today" for the watch's dashboard, already formatted:
  /// [qada] is the remaining missed prayers (null before the ledger is set
  /// up), [tasbihSaved] the tasbih already saved today (the watch adds the
  /// live counter itself), [event] the next appointment.
  static Future<void> publishWearDay({
    required String? qada,
    required int tasbihSaved,
    required ({String title, String time})? event,
  }) => _publish(wearDayKey, {
    'qada': qada,
    'tasbihSaved': tasbihSaved,
    'event': event == null ? null : {'title': event.title, 'time': event.time},
  });

  /// Marks one of today's prayers as prayed in the widget data (watch and
  /// lock-screen actions do this without the home screen open).
  static Future<void> markPrayerDone(String key) => _patch(prayersKey, (data) {
    for (final item in (data['items'] as List? ?? const [])) {
      if (item is Map && item['key'] == key) item['done'] = true;
    }
  });

  /// Marks today's wird as done in the widget data.
  static Future<void> markWirdDone(String day) => _patch(wirdKey, (data) {
    data['done'] = true;
    data['day'] = day;
  });

  static Future<void> _patch(
    String key,
    void Function(Map<String, dynamic> data) change,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final raw = prefs.getString(key);
      if (raw == null) return;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      change(data);
      final json = jsonEncode(data);
      await prefs.setString(key, json);
      _last.remove(key);
      await TawabtiWidgets.refresh();
    } catch (e) {
      debugPrint('Home widget patch failed ($key): $e');
    }
  }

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

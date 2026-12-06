import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/di/service_locator.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/persistence/document_store.dart';
import '../../core/persistence/drift_document_store.dart';
import '../../core/services/prayer_service.dart';
import '../../core/theme/app_theme.dart';
import '../../data/local/database/app_database.dart';
import '../worship/data/worship_repository.dart';
import '../worship/domain/worship_models.dart';

/// Localized words the alerts need, saved by the app so the background
/// scheduler (no BuildContext there) can still write them.
class PrayerAlertTexts {
  const PrayerAlertTexts({
    required this.language,
    required this.names,
    required this.now,
    required this.prayed,
    required this.am,
    required this.pm,
  });

  final String language;
  final Map<ObligatoryPrayer, String> names;

  /// "حان الآن وقت {name}".
  final String now;
  final String prayed;
  final String am, pm;

  Map<String, Object> toJson() => {
    'language': language,
    'names': {for (final e in names.entries) e.key.name: e.value},
    'now': now,
    'prayed': prayed,
    'am': am,
    'pm': pm,
  };

  static PrayerAlertTexts? fromJson(String? raw) {
    if (raw == null) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final names = map['names'] as Map<String, dynamic>;
      return PrayerAlertTexts(
        language: map['language'] as String,
        names: {
          for (final p in ObligatoryPrayer.values)
            p: names[p.name] as String? ?? p.name,
        },
        // Texts saved by older versions also carry a 'soon' template; the
        // heads-up title is now resolved by [soonTitle] instead.
        now: map['now'] as String,
        prayed: map['prayed'] as String,
        am: map['am'] as String,
        pm: map['pm'] as String,
      );
    } catch (_) {
      return null;
    }
  }

  /// The heads-up title, «العصر بعد ١٠ دقائق»: an ICU plural resolved
  /// here, as a saved template with a `{minutes}` slot cannot agree with
  /// its number. Needs no BuildContext, so it works in the background task.
  String soonTitle(String name, int minutes) {
    final locale = AppLocalizations.supportedLocales.firstWhere(
      (l) => l.languageCode == language,
      orElse: () => const Locale('en'),
    );
    return digits(
      lookupAppLocalizations(locale).prayer_alert_soon(minutes, name),
    );
  }

  String time(DateTime t) {
    final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final text =
        '$hour:${t.minute.toString().padLeft(2, '0')} '
        '${t.hour < 12 ? am : pm}';
    return digits(text);
  }

  String digits(String text) => language == 'ar'
      ? text.replaceAllMapped(
          RegExp('[0-9]'),
          (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)],
        )
      : text;
}

/// A planned alert, before it becomes a notification.
@immutable
class PlannedPrayerAlert {
  const PlannedPrayerAlert({
    required this.id,
    required this.prayer,
    required this.at,
    required this.prayerTime,
    required this.early,
  });
  final int id;
  final ObligatoryPrayer prayer;
  final DateTime at;
  final DateTime prayerTime;

  /// The "{name} in N minutes" heads-up rather than the prayer time itself.
  final bool early;
}

/// Optional prayer alerts (off by default): a short notification with a
/// vibration when each prayer's time begins, and optionally a few minutes
/// before. Short on purpose so it reads on a watch: any watch that mirrors
/// the phone's notifications (Honor, Huawei, Xiaomi, Amazfit, Wear OS…)
/// shows and vibrates for it. No adhan audio.
///
/// Scheduled three days ahead from the last known place, and topped up by
/// the app and by the daily background task, so alerts keep coming even if
/// the app is not opened for a while.
class PrayerAlerts {
  static const channelKey = 'prayer_alerts';
  static const enabledKey = 'prayer_alerts_enabled';
  static const earlyKey = 'prayer_alerts_early_minutes';
  static const textsKey = 'prayer_alerts_texts';
  static const _idBase = 7800;
  static const _days = 3;
  static const _prayedPrefix = 'PRAYED|';

  /// Heads-up choices in minutes; 0 means "at the prayer time only".
  static const earlyChoices = [0, 10, 15, 30];

  static NotificationChannel channel() => NotificationChannel(
    channelKey: channelKey,
    channelName: 'Prayer alerts',
    channelDescription: 'A short alert when each prayer time begins',
    defaultColor: AppTheme.primaryColor,
    importance: NotificationImportance.High,
    defaultPrivacy: NotificationPrivacy.Public,
    enableVibration: true,
    playSound: true,
    channelShowBadge: false,
  );

  static Future<bool> isEnabled() async =>
      (await SharedPreferences.getInstance()).getBool(enabledKey) ?? false;

  static Future<int> earlyMinutes() async =>
      (await SharedPreferences.getInstance()).getInt(earlyKey) ?? 0;

  static Future<void> saveTexts(PrayerAlertTexts texts) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(textsKey, jsonEncode(texts.toJson()));
  }

  static Future<void> setEnabled(bool enabled, {int? early}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(enabledKey, enabled);
    if (early != null) await prefs.setInt(earlyKey, early);
    await reschedule();
  }

  /// The alerts for [days] days from [now], given each day's prayer times.
  @visibleForTesting
  static List<PlannedPrayerAlert> plan({
    required DateTime now,
    required List<Map<ObligatoryPrayer, DateTime>> days,
    required int early,
  }) => [
    for (final (d, times) in days.indexed)
      for (final prayer in ObligatoryPrayer.values)
        if (times[prayer] case final time?) ...[
          if (early > 0 && time.subtract(Duration(minutes: early)).isAfter(now))
            PlannedPrayerAlert(
              id: _idBase + d * 10 + prayer.index * 2 + 1,
              prayer: prayer,
              at: time.subtract(Duration(minutes: early)),
              prayerTime: time,
              early: true,
            ),
          if (time.isAfter(now))
            PlannedPrayerAlert(
              id: _idBase + d * 10 + prayer.index * 2,
              prayer: prayer,
              at: time,
              prayerTime: time,
              early: false,
            ),
        ],
  ];

  /// Clears and re-creates the scheduled alerts; a no-op apart from
  /// clearing when alerts are off or the place/texts are not known yet.
  static Future<void> reschedule() async {
    try {
      final notifications = AwesomeNotifications();
      await notifications.cancelSchedulesByChannelKey(channelKey);
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool(enabledKey) ?? false)) return;
      final lat = prefs.getDouble('prayer_place_lat');
      final lng = prefs.getDouble('prayer_place_lng');
      final texts = PrayerAlertTexts.fromJson(prefs.getString(textsKey));
      if (lat == null || lng == null || texts == null) return;

      final service = PrayerService();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final days = [
        for (var d = 0; d < _days; d++)
          () {
            final t = service.timesAt(
              lat,
              lng,
              date: today.add(Duration(days: d)),
              methodId: prefs.getString('calculation_method'),
              madhabId: prefs.getString('madhab'),
            );
            return {
              ObligatoryPrayer.fajr: t.fajr.toLocal(),
              ObligatoryPrayer.dhuhr: t.dhuhr.toLocal(),
              ObligatoryPrayer.asr: t.asr.toLocal(),
              ObligatoryPrayer.maghrib: t.maghrib.toLocal(),
              ObligatoryPrayer.isha: t.isha.toLocal(),
            };
          }(),
      ];
      final early = prefs.getInt(earlyKey) ?? 0;
      for (final alert in plan(now: now, days: days, early: early)) {
        final name = texts.names[alert.prayer]!;
        await notifications.createNotification(
          content: NotificationContent(
            id: alert.id,
            channelKey: channelKey,
            title: alert.early
                ? texts.soonTitle(name, early)
                : texts.now.replaceAll('{name}', name),
            body: texts.time(alert.prayerTime),
            category: NotificationCategory.Reminder,
            payload: {'type': 'prayer_alert', 'prayer': alert.prayer.name},
          ),
          actionButtons: alert.early
              ? null
              : [
                  NotificationActionButton(
                    key:
                        '$_prayedPrefix${alert.prayer.name}|'
                        '${worshipDay(alert.prayerTime)}',
                    label: texts.prayed,
                    actionType: ActionType.SilentBackgroundAction,
                  ),
                ],
          schedule: NotificationCalendar.fromDate(
            date: alert.at,
            allowWhileIdle: true,
            preciseAlarm: true,
          ),
        );
      }
    } catch (e) {
      debugPrint('Prayer alerts not scheduled: $e');
    }
  }

  /// «صلّيت» on an alert: records the prayer, even with the app closed.
  static Future<bool> handleAction(ReceivedAction action) async {
    final key = action.buttonKeyPressed;
    if (!key.startsWith(_prayedPrefix)) return false;
    final parts = key.substring(_prayedPrefix.length).split('|');
    if (parts.length != 2) return true;
    final prayer = ObligatoryPrayer.values
        .where((p) => p.name == parts[0])
        .firstOrNull;
    if (prayer == null) return true;
    try {
      await WorshipRepository(
        _store(),
      ).recordPrayer(prayer, PrayerStatus.completed, day: parts[1]);
    } catch (e) {
      debugPrint('Prayer not recorded from alert: $e');
    }
    return true;
  }

  static DocumentStore _store() => sl.isRegistered<DocumentStore>()
      ? sl<DocumentStore>()
      : DriftDocumentStore(AppDatabase());
}

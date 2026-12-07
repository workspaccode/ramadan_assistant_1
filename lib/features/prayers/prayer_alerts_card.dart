import 'dart:async';

import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:flutter/material.dart';
import 'package:ramadan_assistant/core/extensions/context_extensions.dart';
import 'package:ramadan_assistant/presentation/widgets/sakina_ui.dart';

import '../worship/domain/worship_models.dart';
import 'prayer_alerts.dart';

/// The words the alerts use, in the app's current language.
PrayerAlertTexts prayerAlertTextsOf(BuildContext context) {
  final loc = context.loc;
  return PrayerAlertTexts(
    language: context.locale.languageCode,
    names: {for (final p in ObligatoryPrayer.values) p: p.name.tr()},
    now: loc.prayer_alert_now('{name}'),
    soon: loc.prayer_alert_soon('{minutes}', '{name}'),
    prayed: loc.prayer_alert_prayed,
    am: loc.prayer_alert_am,
    pm: loc.prayer_alert_pm,
  );
}

/// «Prayer alerts»: off by default; on, with an optional heads-up.
class PrayerAlertsCard extends StatefulWidget {
  const PrayerAlertsCard({super.key, this.askPermission});

  /// Asks for notification permission; true when allowed. Faked in tests.
  final Future<bool> Function()? askPermission;

  @override
  State<PrayerAlertsCard> createState() => _PrayerAlertsCardState();
}

class _PrayerAlertsCardState extends State<PrayerAlertsCard> {
  bool _enabled = false;
  int _early = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Keep the saved wording in the app's current language.
    unawaited(
      PrayerAlerts.saveTexts(prayerAlertTextsOf(context)).catchError((_) {}),
    );
  }

  Future<void> _load() async {
    bool enabled;
    int early;
    try {
      enabled = await PrayerAlerts.isEnabled();
      early = await PrayerAlerts.earlyMinutes();
    } catch (_) {
      return; // No settings storage (e.g. a test host): stay off.
    }
    if (mounted) {
      setState(() {
        _enabled = enabled;
        _early = early;
      });
    }
  }

  Future<bool> _permission() async {
    final ask = widget.askPermission;
    if (ask != null) return ask();
    try {
      final plugin = AwesomeNotifications();
      if (await plugin.isNotificationAllowed()) return true;
      return await plugin.requestPermissionToSendNotifications(
        channelKey: PrayerAlerts.channelKey,
      );
    } catch (_) {
      return false;
    }
  }

  Future<void> _set({bool? enabled, int? early}) async {
    if (_busy) return;
    final turnOn = enabled ?? _enabled;
    final messenger = ScaffoldMessenger.of(context);
    final loc = context.loc;
    setState(() => _busy = true);
    try {
      if (turnOn && !_enabled && !await _permission()) {
        messenger.showSnackBar(
          SnackBar(content: Text(loc.prayer_alerts_blocked)),
        );
        return;
      }
      await PrayerAlerts.setEnabled(turnOn, early: early ?? _early);
      if (!mounted) return;
      if (turnOn && !_enabled) {
        messenger.showSnackBar(SnackBar(content: Text(loc.prayer_alerts_on)));
      }
      setState(() {
        _enabled = turnOn;
        _early = early ?? _early;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.loc;
    final scheme = Theme.of(context).colorScheme;
    String digits(int v) => context.locale.languageCode == 'ar'
        ? '$v'.split('').map((d) => '٠١٢٣٤٥٦٧٨٩'[int.parse(d)]).join()
        : '$v';
    return SakinaCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            secondary: Icon(
              Icons.watch_outlined,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: Text(loc.prayer_alerts_title),
            subtitle: Text(loc.prayer_alerts_subtitle),
            value: _enabled,
            onChanged: _busy ? null : (on) => _set(enabled: on),
          ),
          if (_enabled) ...[
            Text(loc.prayer_alerts_early, style: context.textTheme.bodySmall),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final minutes in PrayerAlerts.earlyChoices)
                  ChoiceChip(
                    label: Text(
                      minutes == 0
                          ? loc.prayer_alerts_at_time
                          : loc.prayer_alerts_minutes_before(digits(minutes)),
                    ),
                    selected: _early == minutes,
                    // Explicit colours: the theme's selected chip hid its
                    // label in dark mode.
                    selectedColor: scheme.primary,
                    checkmarkColor: scheme.onPrimary,
                    labelStyle: TextStyle(
                      color: _early == minutes
                          ? scheme.onPrimary
                          : scheme.onSurface,
                    ),
                    onSelected: _busy ? null : (_) => _set(early: minutes),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

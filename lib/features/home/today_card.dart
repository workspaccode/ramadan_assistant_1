import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/extensions/context_extensions.dart';
import '../../presentation/widgets/sakina_ui.dart';
import '../worship/domain/worship_models.dart';
import 'home_day_cubit.dart';

/// "Your day": the five prayers, today's appointments and the wird reminder
/// on one time line with a "now" marker, then three glance tiles. Tapping a
/// prayer marks it «صلّيت» — always a manual confirmation.
class TodayCard extends StatelessWidget {
  const TodayCard({
    super.key,
    required this.state,
    required this.now,
    required this.prayerTimes,
    required this.tasbihCurrent,
    required this.onTogglePrayer,
    required this.onOpenWird,
    required this.onOpenWorship,
    required this.onOpenPlanner,
    required this.onOpenTasbih,
    this.onRetry,
  });

  final HomeDayState state;
  final DateTime now;

  /// Local prayer times for today, or null while they are still loading.
  final Map<ObligatoryPrayer, DateTime>? prayerTimes;

  /// The in-progress tasbih count that is not yet in history.
  final int tasbihCurrent;
  final ValueChanged<ObligatoryPrayer> onTogglePrayer;
  final VoidCallback onOpenWird;
  final VoidCallback onOpenWorship;
  final VoidCallback onOpenPlanner;
  final VoidCallback onOpenTasbih;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final loc = context.loc;
    final entries = _entries(context)..sort((a, b) => a.at.compareTo(b.at));
    final nowIndex = entries.indexWhere((e) => e.at.isAfter(now));
    final rows = <Widget>[
      for (var i = 0; i < entries.length; i++) ...[
        if (i == nowIndex) _NowLine(now: now),
        _Row(entry: entries[i]),
      ],
      if (nowIndex == -1 && entries.isNotEmpty) _NowLine(now: now),
    ];
    final worship = state.worship;
    final plan = worship?.plan;
    final wirdDone = worship?.completion != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SakinaCard(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      loc.home_your_day,
                      style: context.textTheme.titleMedium,
                    ),
                  ),
                  SakinaBadge(
                    loc.home_prayed_today(_n(context, state.prayedCount)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (state.failed)
                _Failure(onRetry: onRetry)
              else
                Stack(
                  children: [
                    PositionedDirectional(
                      start: 9,
                      top: 18,
                      bottom: 18,
                      child: Container(
                        width: 2,
                        color: context.ramadanTheme.borderColor,
                      ),
                    ),
                    Column(children: rows),
                  ],
                ),
              if (state.saveFailed)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    loc.home_mark_failed,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: context.ramadanTheme.error,
                    ),
                  ),
                ),
              // Teach the gesture until it has been used today.
              if (state.prayedCount == 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    loc.home_tap_prayer,
                    style: context.textTheme.bodySmall,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            final tiles = [
              _Tile(
                icon: Icons.menu_book_outlined,
                value: plan == null
                    ? '—'
                    : wirdDone
                    ? loc.home_wird_done
                    : loc.home_wird_pages(_n(context, plan.dailyPages)),
                label: loc.home_wird,
                onTap: onOpenWird,
              ),
              _Tile(
                icon: Icons.layers_outlined,
                value: worship == null || !worship.ledgerInitialized
                    ? loc.home_qada_setup
                    : _n(context, worship.totalRemaining),
                label: loc.home_qada_left,
                onTap: onOpenWorship,
              ),
              _Tile(
                icon: Icons.touch_app_outlined,
                value: _n(context, state.tasbihSaved + tasbihCurrent),
                label: loc.home_tasbih_today,
                onTap: onOpenTasbih,
              ),
            ];
            // Large text on a narrow phone: stack the tiles.
            // (A 360dp phone leaves ~280dp here, enough for three.)
            if (box.maxWidth < 250 ||
                MediaQuery.textScalerOf(context).scale(16) > 22) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final tile in tiles) ...[
                    tile,
                    if (tile != tiles.last) const SizedBox(height: 8),
                  ],
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final tile in tiles) ...[
                  Expanded(child: tile),
                  if (tile != tiles.last) const SizedBox(width: 8),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  List<_Entry> _entries(BuildContext context) {
    final out = <_Entry>[];
    final times = prayerTimes;
    if (times != null) {
      // The next prayer is the first one still ahead of now.
      final next = ObligatoryPrayer.values
          .where((p) => times[p] != null && times[p]!.isAfter(now))
          .firstOrNull;
      for (final prayer in ObligatoryPrayer.values) {
        final at = times[prayer];
        if (at == null) continue;
        final done = state.status(prayer) == PrayerStatus.completed;
        out.add(
          _Entry(
            at: at,
            title: prayer.name.tr(),
            time: _time(context, at),
            kind: done
                ? _Kind.prayed
                : prayer == next
                ? _Kind.next
                : _Kind.prayer,
            onTap: () => onTogglePrayer(prayer),
            semanticsChecked: done,
          ),
        );
      }
    }
    for (final event in state.events) {
      final at = event.startUtc.toLocal();
      out.add(
        _Entry(
          at: at,
          title: event.title,
          time: _time(context, at),
          kind: _Kind.event,
          trailingIcon: event.meetUrl == null ? null : Icons.videocam_outlined,
          onTap: onOpenPlanner,
        ),
      );
    }
    final plan = state.worship?.plan;
    final reminder = plan?.reminderMinute;
    if (plan != null && reminder != null) {
      final at = DateTime(
        now.year,
        now.month,
        now.day,
        reminder ~/ 60,
        reminder % 60,
      );
      final done = state.worship?.completion != null;
      out.add(
        _Entry(
          at: at,
          title: context.loc.home_wird,
          time: _time(context, at),
          kind: done ? _Kind.wirdDone : _Kind.wird,
          trailing: done
              ? context.loc.home_wird_done
              : context.loc.home_wird_pages(_n(context, plan.dailyPages)),
          onTap: onOpenWird,
        ),
      );
    }
    return out;
  }

  static String _time(BuildContext context, DateTime at) =>
      DateFormat.jm(context.locale.languageCode).format(at);

  /// Arabic-Indic digits in Arabic, matching the prayer times on the line.
  static String _n(BuildContext context, int value) {
    final text = NumberFormat.decimalPattern(
      context.locale.languageCode,
    ).format(value);
    if (context.locale.languageCode != 'ar') return text;
    return text.replaceAllMapped(
      RegExp('[0-9]'),
      (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)],
    );
  }
}

enum _Kind { prayer, next, prayed, event, wird, wirdDone }

class _Entry {
  const _Entry({
    required this.at,
    required this.title,
    required this.time,
    required this.kind,
    required this.onTap,
    this.trailing,
    this.trailingIcon,
    this.semanticsChecked,
  });
  final DateTime at;
  final String title;
  final String time;
  final _Kind kind;
  final VoidCallback onTap;
  final String? trailing;
  final IconData? trailingIcon;
  final bool? semanticsChecked;
}

class _Row extends StatelessWidget {
  const _Row({required this.entry});
  final _Entry entry;

  @override
  Widget build(BuildContext context) {
    final theme = context.ramadanTheme;
    final primary = context.primaryColor;
    final isPrayer =
        entry.kind == _Kind.prayer ||
        entry.kind == _Kind.next ||
        entry.kind == _Kind.prayed;
    // Filled = done or a fixed appointment; a ring = still ahead.
    final dot = switch (entry.kind) {
      _Kind.prayed || _Kind.wirdDone => primary,
      _Kind.next => theme.accent,
      _Kind.event => theme.info,
      _Kind.wird => theme.secondary,
      _Kind.prayer => theme.textDim,
    };
    final hollow = entry.kind == _Kind.prayer || entry.kind == _Kind.wird;
    final emphasized = entry.kind == _Kind.next;
    return Semantics(
      button: true,
      checked: entry.semanticsChecked,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: entry.onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              SizedBox(
                width: 20,
                child: Center(
                  child: Container(
                    width: emphasized ? 14 : 11,
                    height: emphasized ? 14 : 11,
                    decoration: BoxDecoration(
                      color: hollow ? theme.cardSurface : dot,
                      shape: BoxShape.circle,
                      border: emphasized
                          ? Border.all(
                              color: theme.accent.withValues(alpha: .3),
                              width: 3,
                              strokeAlign: BorderSide.strokeAlignOutside,
                            )
                          : hollow
                          ? Border.all(color: dot, width: 2)
                          : null,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  entry.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style:
                      (emphasized
                              ? context.textTheme.titleMedium
                              : context.textTheme.bodyLarge)
                          ?.copyWith(
                            fontWeight: emphasized ? FontWeight.w700 : null,
                          ),
                ),
              ),
              if (entry.kind == _Kind.prayed)
                _Pill(
                  text: context.loc.home_prayed,
                  color: primary,
                  check: true,
                )
              else if (entry.trailingIcon != null)
                Icon(
                  entry.trailingIcon,
                  size: 18,
                  color: theme.info,
                  semanticLabel: 'Meet',
                )
              else if (entry.trailing != null)
                _Pill(
                  text: entry.trailing!,
                  color: entry.kind == _Kind.wirdDone
                      ? primary
                      : theme.textSecondary,
                  check: entry.kind == _Kind.wirdDone,
                ),
              const SizedBox(width: 8),
              Text(
                entry.time,
                style: context.textTheme.bodySmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontWeight: isPrayer && emphasized ? FontWeight.w700 : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.color, this.check = false});
  final String text;
  final Color color;
  final bool check;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          text,
          style: context.textTheme.labelSmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (check) ...[
          const SizedBox(width: 3),
          Icon(Icons.check_rounded, size: 13, color: color),
        ],
      ],
    ),
  );
}

class _NowLine extends StatelessWidget {
  const _NowLine({required this.now});
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final red = context.ramadanTheme.error;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 20,
            child: Center(
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: red, shape: BoxShape.circle),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '${context.loc.home_now} ${DateFormat.jm(context.locale.languageCode).format(now)}',
            style: context.textTheme.labelSmall?.copyWith(
              color: red,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Container(height: 1.5, color: red.withValues(alpha: .6)),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.value,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String value;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: context.ramadanTheme.cardSurface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: context.ramadanTheme.borderColor),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Column(
          children: [
            SakinaIconChip(icon),
            const SizedBox(height: 8),
            Text(
              value,
              textAlign: TextAlign.center,
              style: context.textTheme.titleLarge,
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: context.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    ),
  );
}

class _Failure extends StatelessWidget {
  const _Failure({this.onRetry});
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(context.loc.home_day_failed)),
      if (onRetry != null)
        TextButton(onPressed: onRetry, child: Text('retry'.tr())),
    ],
  );
}

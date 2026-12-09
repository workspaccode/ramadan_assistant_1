import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ramadan_assistant/core/extensions/context_extensions.dart';
import 'package:ramadan_assistant/presentation/widgets/sakina_ui.dart';

import '../domain/umrah_live.dart';
import '../domain/umrah_models.dart';
import 'sai_motion_view.dart';
import 'umrah_cubit.dart';
import 'umrah_strings.dart';

/// Opens on the saved stage and round; nothing here keeps progress in widget
/// state, so leaving the app and returning always lands on the same card.
class UmrahScreen extends StatelessWidget {
  const UmrahScreen({super.key});

  @override
  Widget build(BuildContext context) {
    String t(String key) => umrahText(context, key);
    return BlocBuilder<UmrahCubit, UmrahState>(
      builder: (context, state) {
        final cubit = context.read<UmrahCubit>();
        final progress = state.progress;
        return Scaffold(
          appBar: AppBar(
            title: Text(t('title')),
            actions: [
              if (progress.isLive)
                IconButton(
                  tooltip: t(
                    state.liveEnabled ? 'live_toggle_off' : 'live_toggle_on',
                  ),
                  isSelected: state.liveEnabled,
                  icon: const Icon(Icons.screen_lock_portrait_outlined),
                  selectedIcon: const Icon(Icons.screen_lock_portrait_rounded),
                  onPressed: () => _toggleLive(context, cubit, state),
                ),
              if (progress.isStarted)
                IconButton(
                  tooltip: t('restart'),
                  icon: const Icon(Icons.restart_alt_rounded),
                  onPressed: () => _confirmRestart(context, cubit),
                ),
            ],
          ),
          body: SafeArea(
            child: state.loading
                ? const Center(child: CircularProgressIndicator())
                : state.loadFailed
                ? _Failure(onRetry: cubit.load)
                : Column(
                    children: [
                      _StageBar(stage: progress.stage),
                      if (state.saveFailed)
                        MaterialBanner(
                          content: Text(t('save_failed')),
                          actions: [
                            TextButton(
                              onPressed: cubit.retry,
                              child: Text(t('retry')),
                            ),
                          ],
                        ),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: KeyedSubtree(
                            key: ValueKey(
                              '${progress.stage.name}-${progress.activeCount}',
                            ),
                            child: _StageBody(progress: progress, cubit: cubit),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Future<void> _toggleLive(
    BuildContext context,
    UmrahCubit cubit,
    UmrahState state,
  ) async {
    final enable = !state.liveEnabled;
    final messenger = ScaffoldMessenger.of(context);
    final message = umrahText(context, enable ? 'live_shown' : 'live_hidden');
    await cubit.setLiveEnabled(enable);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmRestart(BuildContext context, UmrahCubit cubit) async {
    String t(String key) => umrahText(context, key);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(t('restart_title')),
        content: Text(t('restart_body')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(t('cancel')),
          ),
          // Erases the current progress: a destructive confirm.
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.colorScheme.error,
              foregroundColor: context.colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(t('confirm')),
          ),
        ],
      ),
    );
    if (ok == true) await cubit.restart();
  }
}

class _StageBody extends StatelessWidget {
  const _StageBody({required this.progress, required this.cubit});
  final UmrahProgress progress;
  final UmrahCubit cubit;

  @override
  Widget build(BuildContext context) => switch (progress.stage) {
    UmrahStage.conditions => _ConditionsView(onStart: cubit.start),
    UmrahStage.tawaf => _RoundView(
      sai: false,
      done: progress.tawafRounds,
      card: _tawafCard(context, progress.tawafRounds + 1),
      onComplete: cubit.completeRound,
      onUndo: progress.tawafRounds > 0 ? cubit.undoRound : null,
    ),
    UmrahStage.afterTawaf => _StepView(
      card: _afterTawafCard(context),
      action: umrahText(context, 'go_sai'),
      onAction: cubit.finishStage,
      onUndo: cubit.undoRound,
      // Turned on here, it is already running when Sa'i begins.
      extra: const SaiMotionToggle(),
    ),
    UmrahStage.sai => _RoundView(
      sai: true,
      done: progress.saiLaps,
      card: _saiCard(context, progress.saiLaps + 1),
      onComplete: cubit.completeRound,
      onUndo: progress.saiLaps > 0 ? cubit.undoRound : null,
    ),
    UmrahStage.closing => _StepView(
      card: _closingCard(context),
      action: umrahText(context, 'finish'),
      onAction: cubit.finishStage,
      onUndo: cubit.undoRound,
    ),
    UmrahStage.done => const _DoneView(),
  };
}

// ---------------------------------------------------------------- cards

class _GuideSection {
  const _GuideSection(this.title, this.lines, {this.dua, this.source});
  final String title;
  final List<String> lines;
  final String? dua;
  final String? source;
}

class _GuideCard {
  const _GuideCard(this.title, this.sections, {this.subtitle});
  final String title;
  final String? subtitle;
  final List<_GuideSection> sections;
}

_GuideCard _tawafCard(BuildContext context, int round) {
  String t(String key) => umrahText(context, key);
  return _GuideCard(
    umrahText(context, 'round_of', args: {'n': round}),
    subtitle: t('stage_tawaf'),
    [
      _GuideSection(t('tw_start_title'), [
        round == 1 ? t('tw_start_first') : t('tw_start'),
        if (round == 1) t('tw_stop_talbiyah'),
      ]),
      _GuideSection(t('tw_walk_title'), [
        round <= 3 ? t('tw_raml') : t('tw_normal'),
        t('tw_left'),
        t('tw_free'),
      ]),
      _GuideSection(t('tw_yamani_title'), [t('tw_yamani')]),
      _GuideSection(
        t('tw_between_title'),
        [if (round == 7) t('tw_last')],
        dua: UmrahDuas.rukn,
        source: 'أبو داود',
      ),
    ],
  );
}

_GuideCard _afterTawafCard(BuildContext context) {
  String t(String key) => umrahText(context, key);
  return _GuideCard(t('at_title'), [
    _GuideSection(
      t('stage_after_tawaf'),
      [t('at_1'), t('at_2'), t('at_3'), t('at_4'), t('at_5')],
      dua: UmrahDuas.maqam,
      source: 'البقرة: 125',
    ),
  ]);
}

_GuideCard _saiCard(BuildContext context, int lap) {
  String t(String key) => umrahText(context, key);
  final towardMarwa = lap.isOdd;
  final hill = t(towardMarwa ? 'hill_marwa' : 'hill_safa');
  return _GuideCard(
    umrahText(context, 'round_of', args: {'n': lap}),
    subtitle: t(towardMarwa ? 'sa_dir_safa_marwa' : 'sa_dir_marwa_safa'),
    [
      if (lap == 1) ...[
        _GuideSection(
          t('sa_before_title'),
          [t('sa_before_1')],
          dua: UmrahDuas.safaVerse,
          source: 'البقرة: 158، مسلم',
        ),
        _GuideSection(
          '',
          [t('sa_before_2')],
          dua: UmrahDuas.hillDhikr,
          source: 'مسلم',
        ),
      ],
      _GuideSection(
        t('sa_walk_title'),
        [t('sa_green'), t('sa_free')],
        dua: UmrahDuas.saiDua,
        source: 'ابن أبي شيبة',
      ),
      if (lap < 7)
        _GuideSection(
          umrahText(context, 'sa_arrive_title', args: {'hill': hill}),
          [t('sa_arrive')],
          dua: UmrahDuas.hillDhikr,
          source: 'مسلم',
        )
      else
        _GuideSection(
          umrahText(context, 'sa_arrive_title', args: {'hill': hill}),
          [t('sa_last')],
        ),
    ],
  );
}

_GuideCard _closingCard(BuildContext context) {
  String t(String key) => umrahText(context, key);
  return _GuideCard(t('cl_title'), [
    _GuideSection(t('stage_closing'), [t('cl_1'), t('cl_2'), t('cl_3')]),
  ]);
}

// ---------------------------------------------------------------- views

class _StageBar extends StatelessWidget {
  const _StageBar({required this.stage});
  final UmrahStage stage;

  static const _shown = [
    UmrahStage.conditions,
    UmrahStage.tawaf,
    UmrahStage.afterTawaf,
    UmrahStage.sai,
    UmrahStage.closing,
  ];

  String _label(BuildContext context, UmrahStage s) =>
      umrahText(context, switch (s) {
        UmrahStage.conditions => 'stage_conditions',
        UmrahStage.tawaf => 'stage_tawaf',
        UmrahStage.afterTawaf => 'stage_after_tawaf',
        UmrahStage.sai => 'stage_sai',
        UmrahStage.closing => 'stage_closing',
        UmrahStage.done => 'stage_done',
      });

  @override
  Widget build(BuildContext context) {
    final current = stage.index;
    return Semantics(
      label: '${umrahText(context, 'you_are_here')}: ${_label(context, stage)}',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(
            children: [
              for (final s in _shown)
                Expanded(
                  child: Column(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        height: 6,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        // Progress takes the tint; the track stays the
                        // neutral fill.
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(3),
                          color: s.index <= current
                              ? context.primaryColor
                              : context.colorScheme.surfaceContainerHighest,
                        ),
                      ),
                      const SizedBox(height: 4),
                      // The current stage stands out by weight and the
                      // label colour, not by a hue.
                      Text(
                        _label(context, s),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.labelSmall?.copyWith(
                          fontWeight: s == stage ? FontWeight.w700 : null,
                          color: s == stage
                              ? context.ramadanTheme.textPrimary
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConditionsView extends StatelessWidget {
  const _ConditionsView({required this.onStart});
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    String t(String key) => umrahText(context, key);
    final cards = [
      _GuideCard(t('cond_ihram_title'), [
        _GuideSection(
          '',
          [t('cond_ihram_1'), t('cond_ihram_2')],
          dua: UmrahDuas.talbiyah,
          source: 'البخاري ومسلم',
        ),
      ]),
      _GuideCard(t('cond_forbidden_title'), [
        _GuideSection('', [
          t('cond_forbidden_1'),
          t('cond_forbidden_2'),
          t('cond_forbidden_3'),
        ]),
      ]),
      _GuideCard(t('cond_tawaf_title'), [
        _GuideSection('', [
          t('cond_tawaf_1'),
          t('cond_tawaf_2'),
          t('cond_tawaf_3'),
          t('cond_tawaf_4'),
          t('cond_tawaf_5'),
        ]),
      ]),
      _GuideCard(t('cond_sai_title'), [
        _GuideSection('', [t('cond_sai_1'), t('cond_sai_2'), t('cond_sai_3')]),
      ]),
      _GuideCard(t('cond_men_title'), [
        _GuideSection('', [t('cond_men_1'), t('cond_men_2')]),
      ]),
    ];
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(t('cond_intro'), style: context.textTheme.bodyMedium),
              const SizedBox(height: 12),
              for (final card in cards) ...[
                _GuideCardView(card: card),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
        _BottomAction(label: t('start_tawaf'), onPressed: onStart),
      ],
    );
  }
}

/// One counted rite (tawaf or sa'i): a glanceable map on top, the guidance
/// for this round below it, and one large thumb-reachable button at the
/// bottom — the pilgrim is walking in a crowd with one free hand.
class _RoundView extends StatelessWidget {
  const _RoundView({
    required this.sai,
    required this.done,
    required this.card,
    required this.onComplete,
    required this.onUndo,
  });
  final bool sai;
  final int done;
  final _GuideCard card;
  final VoidCallback onComplete;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final current = done + 1;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            children: [
              Text(card.title, style: context.textTheme.headlineMedium),
              if (card.subtitle != null)
                Text(
                  card.subtitle!,
                  style: context.textTheme.titleSmall?.copyWith(
                    color: context.ramadanTheme.textSecondary,
                  ),
                ),
              const SizedBox(height: 12),
              _RoundDots(done: done),
              const SizedBox(height: 12),
              if (sai) _SaiTrack(done: done) else _TawafRing(done: done),
              const SizedBox(height: 12),
              _GuideCardView(card: card, highlight: true, showHeading: false),
              if (sai) ...[const SizedBox(height: 12), const SaiMotionToggle()],
            ],
          ),
        ),
        if (sai) SaiCueCard(round: current),
        _BottomAction(
          label: umrahText(context, 'complete_round', args: {'n': current}),
          onPressed: onComplete,
          onUndo: onUndo,
          lastOfRite: current == UmrahProgress.rounds,
        ),
      ],
    );
  }
}

/// Top-down mataf: seven segments around the Kaaba, filled as rounds are
/// completed, counter-clockwise from the Black Stone corner.
class _TawafRing extends StatelessWidget {
  const _TawafRing({required this.done});
  final int done;

  @override
  Widget build(BuildContext context) => Semantics(
    label: umrahText(context, 'done_of', args: {'n': done}),
    child: ExcludeSemantics(
      child: Column(
        children: [
          SizedBox.square(
            dimension: 200,
            child: CustomPaint(
              painter: _TawafRingPainter(
                done: done,
                track: context.ramadanTheme.borderColor,
                marker: context.primaryColor,
                surface: Theme.of(context).colorScheme.surface,
                // Progress takes the one tint, like every other progress.
                lap: context.primaryColor,
                // Near-black in light mode; a dark grey in dark mode, where
                // near-black would vanish into the background.
                kaaba: context.isDark
                    ? const Color(0xFF3A3A3C)
                    : const Color(0xFF111111),
                band: context.ramadanTheme.textSecondary,
                stone: context.ramadanTheme.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${umrahText(context, 'kaaba_left')} · ${umrahText(context, 'start_black_stone')}',
            style: context.textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
}

class _TawafRingPainter extends CustomPainter {
  _TawafRingPainter({
    required this.done,
    required this.track,
    required this.marker,
    required this.surface,
    required this.lap,
    required this.kaaba,
    required this.band,
    required this.stone,
  });
  final int done;
  final Color track;
  final Color marker;
  final Color surface;
  final Color lap;
  final Color kaaba;
  final Color band;
  final Color stone;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 14;
    const stroke = 18.0;
    const step = 2 * math.pi / UmrahProgress.rounds;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    // Rounds run counter-clockwise (seen from above) from the top.
    for (var i = 0; i < done; i++) {
      canvas.drawArc(
        rect,
        -math.pi / 2 - i * step,
        -step,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = lap,
      );
    }
    final gap = Paint()
      ..color = surface
      ..strokeWidth = 3;
    for (var i = 0; i < UmrahProgress.rounds; i++) {
      final a = -math.pi / 2 - i * step;
      final dir = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(
        c + dir * (r - stroke / 2),
        c + dir * (r + stroke / 2),
        gap,
      );
    }
    // The Kaaba with its band, and the Black Stone corner: told apart by
    // shape (a ringed dot), not by colour.
    final body = Rect.fromCenter(center: c, width: 54, height: 62);
    canvas.drawRRect(
      RRect.fromRectAndRadius(body, const Radius.circular(4)),
      Paint()..color = kaaba,
    );
    canvas.drawRect(
      Rect.fromLTWH(body.left, body.top + 13, body.width, 7),
      Paint()..color = band,
    );
    canvas.drawCircle(body.bottomLeft, 6.5, Paint()..color = surface);
    canvas.drawCircle(body.bottomLeft, 4.5, Paint()..color = stone);
    // Where the pilgrim is now.
    final a = -math.pi / 2 - done * step;
    final at = c + Offset(math.cos(a), math.sin(a)) * r;
    canvas.drawCircle(at, 12, Paint()..color = surface);
    canvas.drawCircle(at, 9, Paint()..color = marker);
  }

  @override
  bool shouldRepaint(_TawafRingPainter old) =>
      old.done != done ||
      old.track != track ||
      old.marker != marker ||
      old.surface != surface ||
      old.lap != lap ||
      old.kaaba != kaaba ||
      old.band != band ||
      old.stone != stone;
}

/// Safa at the top, Marwa at the bottom; odd laps walk down to Marwa.
class _SaiTrack extends StatelessWidget {
  const _SaiTrack({required this.done});
  final int done;

  @override
  Widget build(BuildContext context) {
    String t(String key) => umrahText(context, key);
    final towardMarwa = (done + 1).isOdd;
    final primary = context.primaryColor;
    return SakinaCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 56,
            child: Column(
              children: [
                Text(t('hill_safa'), style: context.textTheme.labelLarge),
                const SizedBox(height: 6),
                SizedBox(
                  height: 220,
                  width: 26,
                  child: Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      Container(
                        width: 8,
                        decoration: BoxDecoration(
                          color: context.ramadanTheme.borderColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      // The green-lights stretch: a wider, darker segment
                      // of the track (the caption names it), not a hue.
                      Positioned(
                        top: 220 * .42,
                        child: Container(
                          width: 14,
                          height: 220 * .16,
                          decoration: BoxDecoration(
                            color: context.ramadanTheme.textSecondary,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 350),
                        top: towardMarwa ? 0 : 220 - 24,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: primary,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Theme.of(context).colorScheme.surface,
                              width: 3,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(t('hill_marwa'), style: context.textTheme.labelLarge),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < UmrahProgress.rounds; i++)
                  Container(
                    margin: const EdgeInsets.only(bottom: 3),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    // The current lap sits on the neutral fill.
                    decoration: BoxDecoration(
                      color: i == done
                          ? context.colorScheme.surfaceContainerHighest
                          : null,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${context.digits(i + 1)} · ${t(i.isEven ? 'sa_dir_safa_marwa' : 'sa_dir_marwa_safa')}',
                            style: TextStyle(
                              fontWeight: i == done ? FontWeight.w700 : null,
                              color: i > done
                                  ? context.ramadanTheme.textSecondary
                                  : null,
                            ),
                          ),
                        ),
                        if (i < done)
                          Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: context.ramadanTheme.textPrimary,
                          ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    t('sa_green'),
                    style: context.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepView extends StatelessWidget {
  const _StepView({
    required this.card,
    required this.action,
    required this.onAction,
    required this.onUndo,
    this.extra,
  });
  final _GuideCard card;
  final String action;
  final VoidCallback onAction;
  final VoidCallback onUndo;

  /// Shown under the guide card.
  final Widget? extra;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _GuideCardView(card: card, highlight: true),
            if (extra case final extra?) ...[const SizedBox(height: 12), extra],
          ],
        ),
      ),
      _BottomAction(label: action, onPressed: onAction, onUndo: onUndo),
    ],
  );
}

class _DoneView extends StatelessWidget {
  const _DoneView();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.verified_rounded,
            size: 72,
            color: context.ramadanTheme.textSecondary,
          ),
          const SizedBox(height: 16),
          Text(
            umrahText(context, 'done_title'),
            textAlign: TextAlign.center,
            style: context.textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(umrahText(context, 'done_body'), textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

class _RoundDots extends StatelessWidget {
  const _RoundDots({required this.done});
  final int done;

  @override
  Widget build(BuildContext context) => Semantics(
    label: umrahText(context, 'round_of', args: {'n': done + 1}),
    child: ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) {
          // Seven dots must fit a 320 px phone with large text.
          final size = ((box.maxWidth / UmrahProgress.rounds) - 6).clamp(
            24.0,
            36.0,
          );
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < UmrahProgress.rounds; i++)
                Container(
                  width: size,
                  height: size,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  alignment: Alignment.center,
                  // Done rounds are progress and take the tint; the current
                  // one is the neutral fill with a label-coloured ring.
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < done
                        ? context.primaryColor
                        : i == done
                        ? context.colorScheme.surfaceContainerHighest
                        : Colors.transparent,
                    border: Border.all(
                      color: i < done
                          ? context.primaryColor
                          : i == done
                          ? context.ramadanTheme.textPrimary
                          : context.ramadanTheme.borderColor,
                      width: i == done ? 2 : 1,
                    ),
                  ),
                  child: i < done
                      ? Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: context.onPrimaryColor,
                        )
                      : Text(
                          context.digits(i + 1),
                          style: TextStyle(
                            fontWeight: i == done ? FontWeight.w700 : null,
                          ),
                        ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

class _GuideCardView extends StatelessWidget {
  const _GuideCardView({
    required this.card,
    this.highlight = false,
    this.showHeading = true,
  });
  final _GuideCard card;
  final bool highlight;

  /// False when the screen already shows the title above the card.
  final bool showHeading;

  @override
  Widget build(BuildContext context) => SakinaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeading && card.subtitle != null)
          Text(
            card.subtitle!,
            style: context.textTheme.titleSmall?.copyWith(
              color: context.ramadanTheme.textSecondary,
            ),
          ),
        if (showHeading)
          Text(
            card.title,
            style: highlight
                ? context.textTheme.headlineSmall
                : context.textTheme.titleMedium,
          ),
        for (final (i, section) in card.sections.indexed) ...[
          if (showHeading || i > 0) const SizedBox(height: 14),
          if (section.title.isNotEmpty)
            Text(section.title, style: context.textTheme.titleSmall),
          for (final line in section.lines)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 7, end: 8),
                    child: Icon(
                      Icons.circle,
                      size: 6,
                      color: context.ramadanTheme.textSecondary,
                    ),
                  ),
                  Expanded(child: Text(line)),
                ],
              ),
            ),
          if (section.dua != null) ...[
            const SizedBox(height: 10),
            _DuaBox(text: section.dua!, source: section.source),
          ],
        ],
      ],
    ),
  );
}

class _DuaBox extends StatelessWidget {
  const _DuaBox({required this.text, this.source});
  final String text;
  final String? source;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    // The neutral fill, never a tinted box.
    decoration: BoxDecoration(
      color: context.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          text,
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.center,
          style: context.textTheme.titleMedium?.copyWith(height: 1.9),
        ),
        if (source != null) ...[
          const SizedBox(height: 6),
          Text(
            umrahText(context, 'source', args: {'s': source!}),
            textAlign: TextAlign.center,
            style: context.textTheme.bodySmall,
          ),
        ],
      ],
    ),
  );
}

/// The one action of each step: a large tinted button in the thumb zone with
/// a haptic tick, plus undo and a quiet «محفوظ» reassurance.
class _BottomAction extends StatelessWidget {
  const _BottomAction({
    required this.label,
    required this.onPressed,
    this.onUndo,
    this.lastOfRite = false,
  });
  final String label;
  final VoidCallback onPressed;
  final VoidCallback? onUndo;
  final bool lastOfRite;

  void _press() {
    lastOfRite ? HapticFeedback.heavyImpact() : HapticFeedback.mediumImpact();
    onPressed();
  }

  @override
  // No slab: the tinted capsule floats on the page background, like an iOS
  // bottom toolbar.
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).scaffoldBackgroundColor,
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              label: label,
              child: Material(
                shape: const StadiumBorder(),
                clipBehavior: Clip.antiAlias,
                // The screen's one prominent action: the tint, as every
                // primary button in the app.
                child: Ink(
                  height: 80,
                  color: context.primaryColor,
                  child: InkWell(
                    onTap: _press,
                    child: Center(
                      child: ExcludeSemantics(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: context.textTheme.headlineLarge?.copyWith(
                            color: context.onPrimaryColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: onUndo == null
                        ? null
                        : TextButton.icon(
                            onPressed: onUndo,
                            icon: const Icon(Icons.undo_rounded),
                            label: Text(
                              umrahText(context, 'undo'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                  ),
                ),
                Icon(
                  Icons.lock_outline_rounded,
                  size: 14,
                  color: context.ramadanTheme.textSecondary,
                ),
                const SizedBox(width: 4),
                Text(
                  umrahText(context, 'saved'),
                  style: context.textTheme.bodySmall,
                ),
                const SizedBox(width: 8),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _Failure extends StatelessWidget {
  const _Failure({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(umrahText(context, 'load_failed')),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: onRetry,
          child: Text(umrahText(context, 'retry')),
        ),
      ],
    ),
  );
}

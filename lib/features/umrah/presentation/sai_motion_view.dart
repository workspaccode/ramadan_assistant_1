import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tawabti_motion/tawabti_motion.dart';
import 'package:vibration/vibration.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../presentation/widgets/sakina_ui.dart';
import 'sai_motion_cubit.dart';
import 'umrah_strings.dart';

/// The opt-in row for lap hints, with what they are doing now. Nothing when
/// the screen was built without step tracking (other platforms, tests).
class SaiMotionToggle extends StatelessWidget {
  const SaiMotionToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SaiMotionCubit?>();
    if (cubit == null) return const SizedBox.shrink();
    return BlocBuilder<SaiMotionCubit, SaiMotionState>(
      bloc: cubit,
      builder: (context, state) {
        final note = switch (state.status) {
          SaiMotionStatus.off => umrahText(context, 'motion_off'),
          SaiMotionStatus.waiting => umrahText(context, 'motion_waiting'),
          SaiMotionStatus.denied => umrahText(context, 'motion_denied'),
          SaiMotionStatus.unsupported => umrahText(
            context,
            'motion_unsupported',
          ),
          SaiMotionStatus.active when state.calibrated => umrahText(
            context,
            'motion_progress',
            args: {'p': context.percent(state.progress)},
          ),
          SaiMotionStatus.active => umrahText(
            context,
            state.learning ? 'motion_learning' : 'motion_first',
          ),
        };
        return SakinaCard(
          padding: EdgeInsets.zero,
          child: SakinaSettingsTile(
            title: Text(umrahText(context, 'motion_title')),
            subtitle: Text(note),
            trailing: Switch.adaptive(
              value: state.on,
              onChanged: state.status == SaiMotionStatus.unsupported
                  ? null
                  : cubit.setEnabled,
            ),
          ),
        );
      },
    );
  }
}

/// "Reached Marwa? Is round 3 done?", right above the big button, which is
/// the answer: the card itself only offers "not yet", so there is one button
/// that counts a lap. It buzzes when it appears, since the phone may be in a
/// pocket.
class SaiCueCard extends StatelessWidget {
  const SaiCueCard({super.key, required this.round});

  /// The round in progress, 1 to 7.
  final int round;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SaiMotionCubit?>();
    if (cubit == null) return const SizedBox.shrink();
    return BlocConsumer<SaiMotionCubit, SaiMotionState>(
      bloc: cubit,
      listenWhen: (before, now) => before.cue == null && now.cue != null,
      listener: (_, _) => unawaited(_buzz()),
      buildWhen: (before, now) => before.cue != now.cue,
      builder: (context, state) {
        final cue = state.cue;
        if (cue == null) return const SizedBox.shrink();
        // Odd rounds run Safa to Marwa, so they end on Marwa.
        final hill = umrahText(
          context,
          round.isOdd ? 'hill_marwa' : 'hill_safa',
        );
        final question = switch (cue) {
          LapCue.arrived => umrahText(
            context,
            'cue_arrived',
            args: {'hill': hill, 'n': round},
          ),
          LapCue.passed => umrahText(context, 'cue_passed', args: {'n': round}),
        };
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Semantics(
            liveRegion: true,
            child: SakinaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(question, style: context.textTheme.titleLarge),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: cubit.dismissCue,
                    child: Text(umrahText(context, 'cue_not_yet')),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Two long pulses: a single haptic tick is lost in a pocket, and Android
  /// drops it when touch feedback is off.
  static Future<void> _buzz() async {
    try {
      await Vibration.vibrate(pattern: [0, 250, 120, 250]);
    } on PlatformException catch (error) {
      debugPrint("Sa'i cue vibration unavailable: $error");
    } on MissingPluginException catch (error) {
      debugPrint("Sa'i cue vibration unavailable: $error");
    }
  }
}

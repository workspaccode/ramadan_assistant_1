import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ramadan_assistant/core/extensions/context_extensions.dart';
import 'package:ramadan_assistant/presentation/screens/tasbih_screen/bloc/tasbih_bloc.dart';

/// Pure-black counter for the night: no glare on OLED screens, the whole
/// screen counts, and the number is dim enough to keep the eyes rested.
class TasbihNightView extends StatelessWidget {
  const TasbihNightView({super.key});

  // Dim greys, yet readable on black: the large count at 4:1, small text
  // at 5:1. No hue, as everywhere else.
  static const _dim = Color(0xFF6D6D71);
  static const _dimmer = Color(0xFF7D7D82);

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light.copyWith(
      statusBarColor: Colors.black,
      systemNavigationBarColor: Colors.black,
    ),
    child: Scaffold(
      backgroundColor: Colors.black,
      body: BlocBuilder<TasbihBloc, TasbihState>(
        builder: (context, state) => Semantics(
          button: true,
          label: 'tap_to_count'.tr(),
          value: '${state.count} / ${state.target}',
          onTap: () => context.read<TasbihBloc>().add(IncrementCounter()),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => context.read<TasbihBloc>().add(IncrementCounter()),
            child: SafeArea(
              child: Column(
                children: [
                  const Spacer(),
                  ExcludeSemantics(
                    child: Text(
                      '${state.currentDhikr.tr()} · ${context.digits(state.target)}',
                      textAlign: TextAlign.center,
                      style: context.textTheme.bodyMedium?.copyWith(
                        color: _dimmer,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ExcludeSemantics(
                    child: FittedBox(
                      child: Text(
                        context.digits(state.count),
                        style: const TextStyle(
                          color: _dim,
                          fontSize: 150,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ExcludeSemantics(
                    child: Text(
                      context.loc.tasbih_night_hint,
                      textAlign: TextAlign.center,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: _dimmer,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: _dimmer),
                        onPressed: state.count > 0
                            ? () => context.read<TasbihBloc>().add(
                                DecrementCounter(),
                              )
                            : null,
                        icon: const Icon(Icons.undo_rounded),
                        label: Text(context.loc.tasbih_undo_one),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: _dimmer),
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                        label: Text(context.loc.tasbih_night_exit),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

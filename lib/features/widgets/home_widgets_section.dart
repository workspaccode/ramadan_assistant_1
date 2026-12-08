import 'dart:async';

import 'package:flutter/material.dart';
import 'package:ramadan_assistant/core/extensions/context_extensions.dart';
import 'package:ramadan_assistant/features/umrah/presentation/umrah_strings.dart';
import 'package:ramadan_assistant/presentation/widgets/sakina_ui.dart';
import 'package:tawabti_widgets/tawabti_widgets.dart';

import 'widget_pin.dart';

/// «Home screen widgets»: a preview of each widget with «Add». Adds from
/// inside the app where the launcher allows it; otherwise (or when the
/// launcher silently ignores the request) shows the steps for this phone.
class HomeWidgetsSection extends StatefulWidget {
  const HomeWidgetsSection({super.key, this.flow});

  final WidgetPinFlow? flow;

  @override
  State<HomeWidgetsSection> createState() => _HomeWidgetsSectionState();
}

class _HomeWidgetsSectionState extends State<HomeWidgetsSection> {
  late final WidgetPinFlow _flow = widget.flow ?? WidgetPinFlow();
  final Map<HomeWidgetKind, WidgetInfo?> _info = {};
  WidgetDevice? _device;
  HomeWidgetKind? _busy;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final device = await _flow.port.device();
    final info = {
      for (final kind in HomeWidgetKind.values)
        kind: await _flow.port.info(kind),
    };
    if (!mounted) return;
    setState(() {
      _device = device;
      _info
        ..clear()
        ..addAll(info);
    });
  }

  Future<void> _add(HomeWidgetKind kind) async {
    if (_busy != null) return;
    setState(() => _busy = kind);
    final outcome = await _flow.add(kind);
    if (!mounted) return;
    setState(() => _busy = null);
    unawaited(_load());
    if (outcome == PinOutcome.added) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.loc.widgets_added)));
    } else {
      await showWidgetGuide(
        context,
        route: PickerRoute.of(_device),
        name: _info[kind]?.label ?? _title(context, kind),
        onOpenSettings: _flow.port.openAppSettings,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Widgets exist only on Android; elsewhere the plugin reports nothing,
    // and the section takes no room at all (its bottom gap included).
    if (_device == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.loc.widgets_title, style: context.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(context.loc.widgets_intro, style: context.textTheme.bodySmall),
        const SizedBox(height: 12),
        for (final kind in HomeWidgetKind.values) ...[
          _WidgetRow(
            kind: kind,
            title: _title(context, kind),
            placed: (_info[kind]?.placed ?? 0) > 0,
            busy: _busy == kind,
            onAdd: _busy == null ? () => _add(kind) : null,
          ),
          const SizedBox(height: 10),
        ],
        // With the last row's 10, a 24 gap before what follows.
        const SizedBox(height: 14),
      ],
    );
  }
}

String _title(BuildContext context, HomeWidgetKind kind) => switch (kind) {
  HomeWidgetKind.prayer => context.loc.next_prayer,
  HomeWidgetKind.tasbih => context.loc.tasbih,
  HomeWidgetKind.umrah => umrahText(context, 'title'),
  HomeWidgetKind.wird => context.loc.home_wird,
};

class _WidgetRow extends StatelessWidget {
  const _WidgetRow({
    required this.kind,
    required this.title,
    required this.placed,
    required this.busy,
    required this.onAdd,
  });

  final HomeWidgetKind kind;
  final String title;
  final bool placed;
  final bool busy;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => SakinaCard(
    padding: const EdgeInsets.all(12),
    child: Row(
      children: [
        SizedBox(width: 132, child: HomeWidgetPreview(kind: kind)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.textTheme.titleSmall),
              if (placed) ...[
                const SizedBox(height: 2),
                Text(
                  context.loc.widgets_placed,
                  style: context.textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                onPressed: onAdd,
                icon: busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add_to_home_screen_outlined),
                label: Text(context.loc.widgets_add),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A drawing of the Android widget with example content, using the same
/// colors as res/values(-night)/colors_widgets.xml.
class HomeWidgetPreview extends StatelessWidget {
  const HomeWidgetPreview({super.key, required this.kind, this.dark});

  final HomeWidgetKind kind;

  /// Defaults to the app's current brightness.
  final bool? dark;

  @override
  Widget build(BuildContext context) {
    final isDark = dark ?? Theme.of(context).brightness == Brightness.dark;
    final c = _WidgetColors(isDark);
    final arabic = context.locale.languageCode == 'ar';
    String n(int v) => arabic
        ? v.toString().split('').map((d) => '٠١٢٣٤٥٦٧٨٩'[int.parse(d)]).join()
        : '$v';
    final text = TextStyle(color: c.text, fontWeight: FontWeight.w700);
    final dim = TextStyle(color: c.dim, fontSize: 11);
    Widget bar(double value) => ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: LinearProgressIndicator(
        value: value,
        minHeight: 5,
        color: c.accent,
        backgroundColor: c.track,
      ),
    );
    final Widget body = switch (kind) {
      HomeWidgetKind.prayer => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.loc.next_prayer, style: dim),
          Text(context.loc.asr, style: text.copyWith(fontSize: 18)),
          Text(
            '${context.loc.widget_in} ${n(2)}:${n(14)}',
            style: TextStyle(color: c.gold, fontSize: 12),
          ),
        ],
      ),
      HomeWidgetKind.tasbih => Column(
        children: [
          Text(
            context.loc.subhanAllah,
            style: TextStyle(color: c.accent, fontWeight: FontWeight.w700),
          ),
          Text('${n(12)} / ${n(33)}', style: text.copyWith(fontSize: 18)),
          const SizedBox(height: 4),
          bar(12 / 33),
          const SizedBox(height: 6),
          Container(
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.accent,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Text(
              context.loc.tasbih_live_plus,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      HomeWidgetKind.umrah => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(umrahText(context, 'title'), style: dim),
          Text(
            umrahText(context, 'stage_tawaf'),
            style: text.copyWith(fontSize: 16),
          ),
          const SizedBox(height: 6),
          bar(3 / 7),
        ],
      ),
      HomeWidgetKind.wird => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.loc.home_wird, style: dim),
          Text(
            context.loc.home_wird_pages(n(2)),
            style: text.copyWith(fontSize: 16),
          ),
        ],
      ),
    };
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: c.bg,
          borderRadius: BorderRadius.circular(18),
          // Lifted off the card by a shadow rather than outlined.
          boxShadow: const [
            BoxShadow(
              color: Color(0x1F000000),
              blurRadius: 10,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: DefaultTextStyle.merge(
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          child: body,
        ),
      ),
    );
  }
}

class _WidgetColors {
  _WidgetColors(bool dark)
    : bg = dark ? const Color(0xFF141A17) : const Color(0xFFFFFFFF),
      text = dark ? const Color(0xFFEEF3EF) : const Color(0xFF16211B),
      dim = dark ? const Color(0xFF93A39A) : const Color(0xFF66766D),
      accent = dark ? const Color(0xFF2E9E6B) : const Color(0xFF1F8A5B),
      gold = dark ? const Color(0xFFE0BB55) : const Color(0xFFA8822B),
      track = dark ? const Color(0xFF26302B) : const Color(0xFFE3EAE5);
  final Color bg, text, dim, accent, gold, track;
}

/// The manual steps for this phone's launcher.
Future<void> showWidgetGuide(
  BuildContext context, {
  required PickerRoute route,
  required String name,
  required Future<void> Function() onOpenSettings,
}) {
  final loc = context.loc;
  final steps = [
    switch (route) {
      PickerRoute.cards => loc.widgets_step_open_honor,
      PickerRoute.pinch => loc.widgets_step_open_pinch,
      PickerRoute.longPress || PickerRoute.xiaomi => loc.widgets_step_open,
    },
    loc.widgets_step_find(name),
    loc.widgets_step_drag,
  ];
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(loc.widgets_guide_title, style: sheet.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(loc.widgets_guide_intro, style: sheet.textTheme.bodyMedium),
            const SizedBox(height: 16),
            for (final (i, step) in steps.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 14,
                      child: Text(
                        context.locale.languageCode == 'ar'
                            ? '٠١٢٣٤٥٦٧٨٩'[i + 1]
                            : '${i + 1}',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(step)),
                  ],
                ),
              ),
            if (route == PickerRoute.xiaomi) ...[
              const SizedBox(height: 4),
              Text(loc.widgets_xiaomi_note, style: sheet.textTheme.bodySmall),
              TextButton(
                onPressed: () => unawaited(onOpenSettings()),
                child: Text(loc.widgets_open_settings),
              ),
            ],
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => Navigator.pop(sheet),
              child: Text(loc.widgets_got_it),
            ),
          ],
        ),
      ),
    ),
  );
}

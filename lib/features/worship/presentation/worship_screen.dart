import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../presentation/widgets/sakina_ui.dart';
import '../domain/worship_models.dart';
import '../domain/worship_ports.dart';
import 'worship_cubit.dart';
import 'worship_strings.dart';

int? parseWorshipNumber(String value) {
  const eastern = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  var normalized = value.trim().replaceAll('−', '-');
  for (var digit = 0; digit < 10; digit++) {
    normalized = normalized
        .replaceAll(eastern[digit], '$digit')
        .replaceAll(persian[digit], '$digit');
  }
  return RegExp(r'^[+-]?\d+$').hasMatch(normalized)
      ? int.tryParse(normalized)
      : null;
}

class WorshipScreen extends StatefulWidget {
  const WorshipScreen({super.key, required this.cubit});
  final WorshipCubit cubit;
  @override
  State<WorshipScreen> createState() => _WorshipScreenState();
}

class _WorshipScreenState extends State<WorshipScreen>
    with WidgetsBindingObserver {
  Timer? _rollover;
  StreamSubscription<void>? _confirmSub;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _confirmSub = widget.cubit.confirmRequests.listen(
      (_) => _confirmFromOverlay(),
    );
    widget.cubit.load();
    _rollover = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted &&
          widget.cubit.followsToday &&
          widget.cubit.state.snapshot?.day !=
              worshipDay(widget.cubit.repository.clock())) {
        widget.cubit.load();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.cubit.load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _rollover?.cancel();
    _confirmSub?.cancel();
    super.dispose();
  }

  void _sheet(Widget child) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => child,
  );
  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: widget.cubit,
    child: BlocConsumer<WorshipCubit, WorshipState>(
      listener: (context, state) {
        final message = state.errorKey ?? state.noticeKey;
        if (!state.busy && message != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(worshipText(context, message)),
              action:
                  message == 'worship_refresh_failed' ||
                      message == 'worship_load_failed'
                  ? SnackBarAction(
                      label: worshipText(context, 'worship_retry'),
                      onPressed: widget.cubit.load,
                    )
                  : null,
            ),
          );
        }
      },
      builder: (context, state) => DefaultTabController(
        length: 4,
        child: Scaffold(
          appBar: AppBar(title: Text(worshipText(context, 'worship_title'))),
          body: Column(
            children: [
              TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                // Keeps the capsule indicator off the screen edge and
                // shorter than the tab's touch area.
                padding: const EdgeInsets.symmetric(horizontal: 12),
                indicatorPadding: const EdgeInsets.symmetric(vertical: 6),
                tabs: [
                  Tab(text: worshipText(context, 'worship_today')),
                  Tab(text: worshipText(context, 'worship_wird')),
                  Tab(text: worshipText(context, 'worship_nawafil')),
                  Tab(text: worshipText(context, 'worship_qada')),
                ],
              ),
              if (state.snapshot != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          context.digits(
                            DateFormat.yMMMMEEEEd(
                              context.locale.languageCode,
                            ).format(DateTime.parse(state.snapshot!.day)),
                          ),
                          style: context.textTheme.titleSmall,
                        ),
                      ),
                      IconButton(
                        tooltip: worshipText(context, 'worship_choose_date'),
                        onPressed: state.busy
                            ? null
                            : () async {
                                final today = DateUtils.dateOnly(
                                  widget.cubit.repository.clock(),
                                );
                                final selected = await showDatePicker(
                                  context: context,
                                  initialDate: DateTime.parse(
                                    state.snapshot!.day,
                                  ),
                                  firstDate: DateTime(1),
                                  lastDate: today,
                                );
                                if (mounted && selected != null) {
                                  await widget.cubit.load(
                                    day: worshipDay(selected),
                                  );
                                }
                              },
                        icon: const Icon(Icons.calendar_month_outlined),
                      ),
                    ],
                  ),
                ),

              if (state.busy) const LinearProgressIndicator(),
              Expanded(
                child: state.snapshot == null
                    ? Center(
                        child: state.busy
                            ? const CircularProgressIndicator()
                            : Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      worshipText(
                                        context,
                                        'worship_load_failed',
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 16),
                                    FilledButton.icon(
                                      onPressed: widget.cubit.load,
                                      icon: const Icon(Icons.refresh),
                                      label: Text(
                                        worshipText(context, 'worship_retry'),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                      )
                    : TabBarView(
                        children: [
                          _today(state),
                          _wird(state),
                          _voluntary(state),
                          _ledger(state),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  String? _rangeText(int? start, int? end) => start == null || end == null
      ? null
      : end < start
      ? worshipText(
          context,
          'worship_pages_wrap_range',
          args: {
            'first': '\u2066${start == 604 ? '604' : '$start–604'}\u2069',
            'second': '\u2066${end == 1 ? '1' : '1–$end'}\u2069',
          },
        )
      : worshipText(
          context,
          'worship_pages_range',
          args: {'start': '\u2066$start', 'end': '$end\u2069'},
        );

  Future<void> _confirmFromOverlay() async {
    final snapshot = widget.cubit.state.snapshot;
    final today = worshipDay(widget.cubit.repository.clock());
    if (!mounted ||
        snapshot == null ||
        snapshot.plan == null ||
        snapshot.completion != null ||
        snapshot.day != today) {
      return;
    }
    final range = _rangeText(snapshot.plan!.nextPage, snapshot.plan!.endPage);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(worshipText(context, 'worship_overlay_confirm_title')),
        content: Text(
          worshipText(
            context,
            'worship_overlay_confirm_body',
            args: {'range': range ?? ''},
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(worshipText(context, 'worship_overlay_confirm_no')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(worshipText(context, 'worship_overlay_confirm_yes')),
          ),
        ],
      ),
    );
    if (yes == true && mounted) await widget.cubit.completeWird();
  }

  void _openReader(String? range) => widget.cubit.openReader(
    overlayCopy: ReaderOverlayCopy(
      title: worshipText(context, 'worship_overlay_title'),
      body: range ?? '',
      doneLabel: worshipText(context, 'worship_overlay_done'),
      closeLabel: worshipText(context, 'worship_overlay_close'),
    ),
  );

  Widget _list(List<Widget> children) => ListView(
    padding: const EdgeInsets.all(16),
    children: children
        .expand((child) => [child, const SizedBox(height: 16)])
        .toList(),
  );

  /// One row per item inside a single card, split by hairlines: the shared
  /// list shape of the worship tabs, instead of a card per item.
  Widget _rows(List<Widget> rows) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < rows.length; i++) ...[
        if (i > 0) const Divider(height: 1, indent: 0),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: rows[i],
        ),
      ],
    ],
  );

  Widget _today(WorshipState state) {
    final snapshot = state.snapshot!;
    final theme = context.ramadanTheme;
    // «Not recorded» is the absence of an answer, so it is shown as no
    // selection; tapping the chosen answer again clears it. The control is
    // a selector, not an action: neutral, so five rows of it stay calm.
    return _list([
      SakinaCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              // «0 of 5» reads poorly (the Arabic zero is a dot); say it.
              snapshot.completedPrayers == 0
                  ? worshipText(context, 'worship_today_none')
                  : worshipText(
                      context,
                      'worship_today_progress',
                      args: {'count': snapshot.completedPrayers},
                    ),
              style: context.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: snapshot.completedPrayers / 5,
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
            ),
            const SizedBox(height: 8),
            _rows([
              for (final prayer in ObligatoryPrayer.values)
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // The state at a glance; the control below carries
                        // it for screen readers.
                        ExcludeSemantics(
                          child: switch (snapshot.status(prayer)) {
                            // A status glyph, not a control: no tint.
                            PrayerStatus.completed => Icon(
                              Icons.check_circle_rounded,
                              color: theme.textPrimary,
                              size: 22,
                            ),
                            PrayerStatus.missed => Icon(
                              Icons.cancel_outlined,
                              color: theme.textSecondary,
                              size: 22,
                            ),
                            PrayerStatus.pending => Icon(
                              Icons.circle_outlined,
                              color: theme.textSecondary,
                              size: 22,
                            ),
                          },
                        ),
                        const SizedBox(width: 10),
                        Text(
                          worshipText(context, 'worship_${prayer.name}'),
                          style: context.textTheme.titleMedium,
                        ),
                      ],
                    ),
                    SakinaSegmentedControl<PrayerStatus>(
                      segments: [
                        for (final status in [
                          PrayerStatus.completed,
                          PrayerStatus.missed,
                        ])
                          (
                            status,
                            worshipText(context, 'worship_${status.name}'),
                          ),
                      ],
                      selected: snapshot.status(prayer) == PrayerStatus.pending
                          ? null
                          : snapshot.status(prayer),
                      onChanged: state.busy
                          ? null
                          : (selected) => widget.cubit.recordPrayer(
                              prayer,
                              selected ?? PrayerStatus.pending,
                            ),
                    ),
                  ],
                ),
            ]),
          ],
        ),
      ),
    ]);
  }

  Widget _wird(WorshipState state) {
    final snapshot = state.snapshot!;
    final plan = snapshot.plan;
    final completion = snapshot.completion;
    final start = completion?.startPage ?? plan?.nextPage;
    final end = completion?.endPage ?? plan?.endPage;
    final range = _rangeText(start, end);
    final done = completion != null;
    final pageCount = completion?.pages ?? plan?.dailyPages ?? 0;
    // Where the reader stands in the 604-page mushaf.
    final reached = completion?.endPage ?? ((plan?.nextPage ?? 1) - 1);
    return _list([
      SakinaCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.menu_book_rounded,
                  size: 32,
                  color: context.ramadanTheme.textSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    worshipText(context, 'worship_today_pages'),
                    style: context.textTheme.titleMedium,
                  ),
                ),
                if (done)
                  SakinaBadge(
                    worshipText(context, 'worship_completed'),
                    icon: Icons.check_rounded,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              plan == null
                  ? worshipText(context, 'worship_plan_empty')
                  : range!,
              style: plan == null
                  ? context.textTheme.bodyLarge
                  : context.textTheme.headlineSmall,
            ),
            if (start != null && end != null && end < start) ...[
              const SizedBox(height: 8),
              Text(worshipText(context, 'worship_wrap_hint')),
            ],
            if (start != null && pageCount > 0) ...[
              const SizedBox(height: 14),
              _PageCells(start: start, count: pageCount, done: done),
            ],
            if (plan != null) ...[
              const SizedBox(height: 16),
              // The natural order: open the reader, then confirm by hand.
              FilledButton.icon(
                onPressed: state.busy ? null : () => _openReader(range),
                icon: const Icon(Icons.open_in_new),
                label: Text(worshipText(context, 'worship_open_reader')),
              ),
              // Once done, the «done» badge above says so; no disabled twin.
              if (completion == null) ...[
                const SizedBox(height: 10),
                FilledButton.tonalIcon(
                  onPressed:
                      state.busy ||
                          snapshot.day !=
                              worshipDay(widget.cubit.repository.clock())
                      ? null
                      : widget.cubit.completeWird,
                  icon: const Icon(Icons.check_rounded),
                  label: Text(worshipText(context, 'worship_confirm_reading')),
                ),
              ],
              if (plan.reminderMinute != null) ...[
                const SizedBox(height: 12),
                Text(
                  '${worshipText(context, 'worship_reminder')}: ${TimeOfDay(hour: plan.reminderMinute! ~/ 60, minute: plan.reminderMinute! % 60).format(context)}',
                ),
              ],
            ],
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: state.busy
                  ? null
                  : () => _sheet(_PlanSheet(cubit: widget.cubit)),
              icon: const Icon(Icons.tune),
              label: Text(worshipText(context, 'worship_edit_plan')),
            ),
          ],
        ),
      ),
      if (plan != null) _KhatmaCard(reached: reached.clamp(0, 604)),
      Text(
        worshipText(context, 'worship_manual_hint'),
        style: context.textTheme.bodySmall,
      ),
    ]);
  }

  Widget _voluntary(WorshipState state) => _list([
    FilledButton.icon(
      onPressed: state.busy
          ? null
          : () => _sheet(_VoluntarySheet(cubit: widget.cubit)),
      icon: const Icon(Icons.add),
      label: Text(worshipText(context, 'worship_add_voluntary')),
    ),
    if (state.snapshot!.voluntary.isEmpty)
      SakinaCard(child: Text(worshipText(context, 'worship_no_logs')))
    else
      // The logs are the selected day's, already named in the header.
      SakinaCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: _rows([
          for (final log in state.snapshot!.voluntary)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  worshipText(context, 'worship_${log.kind.name}'),
                  style: context.textTheme.titleMedium,
                ),
                if (log.kind != VoluntaryWorship.fasting)
                  Text(
                    worshipText(
                      context,
                      'worship_units_value',
                      args: {'count': log.units},
                    ),
                    style: context.textTheme.bodyMedium?.copyWith(
                      color: context.ramadanTheme.textSecondary,
                    ),
                  ),
                if (log.note.isNotEmpty) Text(log.note),
              ],
            ),
        ]),
      ),
  ]);

  Widget _ledger(WorshipState state) {
    final snapshot = state.snapshot!;
    return _list([
      SakinaCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          // Before setup the hint is the instruction; after it, the total
          // leads and the hint stays below as the disclaimer it is.
          children: snapshot.ledgerInitialized
              ? [
                  Text(
                    worshipText(
                      context,
                      'worship_remaining',
                      args: {'count': snapshot.totalRemaining},
                    ),
                    style: context.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    worshipText(context, 'worship_qada_hint'),
                    style: context.textTheme.bodySmall,
                  ),
                ]
              : [
                  Text(worshipText(context, 'worship_qada_hint')),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: state.busy
                        ? null
                        : () => _sheet(_OpeningSheet(cubit: widget.cubit)),
                    icon: const Icon(Icons.edit_note),
                    label: Text(worshipText(context, 'worship_opening')),
                  ),
                ],
        ),
      ),
      if (snapshot.ledgerInitialized)
        SakinaCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: _rows([
            for (final prayer in ObligatoryPrayer.values)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The prayer leads; its count is the quieter detail.
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    children: [
                      Text(
                        worshipText(context, 'worship_${prayer.name}'),
                        style: context.textTheme.titleMedium,
                      ),
                      Text(
                        worshipText(
                          context,
                          'worship_remaining',
                          args: {'count': snapshot.remaining(prayer)},
                        ),
                        style: context.textTheme.bodyMedium?.copyWith(
                          color: context.ramadanTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: state.busy || snapshot.remaining(prayer) == 0
                            ? null
                            : () => _sheet(
                                _LedgerSheet(
                                  cubit: widget.cubit,
                                  prayer: prayer,
                                  adjustment: false,
                                ),
                              ),
                        icon: const Icon(Icons.done),
                        label: Text(worshipText(context, 'worship_pay')),
                      ),
                      TextButton.icon(
                        onPressed: state.busy
                            ? null
                            : () => _sheet(
                                _LedgerSheet(
                                  cubit: widget.cubit,
                                  prayer: prayer,
                                  adjustment: true,
                                ),
                              ),
                        icon: const Icon(Icons.edit_outlined),
                        label: Text(worshipText(context, 'worship_adjust')),
                      ),
                    ],
                  ),
                ],
              ),
          ]),
        ),
      if (snapshot.ledger.isNotEmpty) ...[
        SakinaSectionTitle(worshipText(context, 'worship_history')),
        SakinaCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: _rows([
            for (final event in snapshot.ledger)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${worshipText(context, 'worship_${event.prayer.name}')} · ${worshipText(context, switch (event.kind) {
                      LedgerKind.opening => 'worship_opening_event',
                      LedgerKind.payment => 'worship_payment',
                      LedgerKind.adjustment => 'worship_adjustment',
                    })}',
                    style: context.textTheme.titleSmall,
                  ),
                  Text(
                    context.digits(
                      // Isolated left to right, so the sign stays before
                      // the number inside right-to-left text.
                      '\u2066${event.delta > 0 ? '+' : ''}${event.delta}\u2069 · '
                      '${DateFormat.yMMMd(context.locale.languageCode).format(event.createdAt.toLocal())}',
                    ),
                    style: context.textTheme.bodySmall?.copyWith(
                      color: context.ramadanTheme.textSecondary,
                    ),
                  ),
                  if (event.note.isNotEmpty) Text(event.note),
                ],
              ),
          ]),
        ),
      ],
    ]);
  }
}

abstract class _EditorState<T extends StatefulWidget> extends State<T> {
  bool saving = false;
  String? error;
  Future<void> submit(
    Future<bool> Function() action,
    WorshipCubit cubit,
  ) async {
    if (saving) return;
    setState(() {
      saving = true;
      error = null;
    });
    final saved = await action();
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() {
        saving = false;
        error = cubit.state.errorKey ?? 'worship_save_failed';
      });
    }
  }

  Widget editor(String title, List<Widget> fields, VoidCallback save) =>
      Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          24,
          16,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                worshipText(context, title),
                style: context.textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              ...fields.expand((field) => [field, const SizedBox(height: 16)]),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    worshipText(context, error!),
                    style: TextStyle(color: context.errorColor),
                  ),
                ),
              FilledButton(
                onPressed: saving ? null : save,
                child: Text(worshipText(context, 'worship_save')),
              ),
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(context),
                child: Text(worshipText(context, 'worship_cancel')),
              ),
            ],
          ),
        ),
      );
  Widget numberField(
    TextEditingController controller,
    String key, {
    bool signed = false,
  }) => TextField(
    controller: controller,
    keyboardType: TextInputType.numberWithOptions(signed: signed),
    decoration: InputDecoration(labelText: worshipText(context, key)),
    enabled: !saving,
  );
}

/// Today's pages as numbered cells, filled once the reading is confirmed.
class _PageCells extends StatelessWidget {
  const _PageCells({
    required this.start,
    required this.count,
    required this.done,
  });
  final int start;
  final int count;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final primary = context.primaryColor;
    // Long plans stay readable: at most 20 cells, then «…».
    final shown = count > 20 ? 20 : count;
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (var i = 0; i < shown; i++)
          Container(
            width: 44,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              // Not buttons: a read page is filled with the tint (done, like
              // a counted bead), the rest sit on the neutral fill.
              color: done ? primary : SakinaColors.fill(context),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              context.digits(((start - 1 + i) % 604) + 1),
              style: context.textTheme.labelSmall?.copyWith(
                color: done
                    ? context.onPrimaryColor
                    : context.ramadanTheme.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        if (count > shown)
          const SizedBox(
            width: 44,
            height: 34,
            child: Center(child: Text('…')),
          ),
      ],
    );
  }
}

/// Progress through the 604-page mushaf.
class _KhatmaCard extends StatelessWidget {
  const _KhatmaCard({required this.reached});
  final int reached;

  @override
  Widget build(BuildContext context) {
    final fraction = reached / 604;
    return SakinaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  worshipText(context, 'worship_khatma'),
                  style: context.textTheme.titleSmall,
                ),
              ),
              Text(
                context.percent(fraction),
                style: context.textTheme.titleSmall,
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 8,
              backgroundColor: SakinaColors.fill(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            worshipText(
              context,
              'worship_khatma_page',
              args: {'page': reached},
            ),
            style: context.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _PlanSheet extends StatefulWidget {
  const _PlanSheet({required this.cubit});
  final WorshipCubit cubit;
  @override
  State<_PlanSheet> createState() => _PlanSheetState();
}

class _PlanSheetState extends _EditorState<_PlanSheet> {
  late final TextEditingController pages = TextEditingController(
    text: '${widget.cubit.state.snapshot?.plan?.dailyPages ?? 2}',
  );
  late final TextEditingController start = TextEditingController(
    text: '${widget.cubit.state.snapshot?.plan?.nextPage ?? 1}',
  );
  TimeOfDay? reminder;
  String? appId;
  bool overlay = false;
  bool autoHide = false;
  @override
  void initState() {
    super.initState();
    final plan = widget.cubit.state.snapshot?.plan;
    overlay = plan?.overlayEnabled ?? false;
    autoHide = plan?.overlayAutoHide ?? false;
    if (plan?.reminderMinute != null) {
      reminder = TimeOfDay(
        hour: plan!.reminderMinute! ~/ 60,
        minute: plan.reminderMinute! % 60,
      );
    }
    final apps = widget.cubit.state.readerApps;
    appId = apps.any((app) => app.id == plan?.readerAppId)
        ? plan?.readerAppId
        : apps.firstOrNull?.id;
  }

  @override
  void dispose() {
    pages.dispose();
    start.dispose();
    super.dispose();
  }

  Future<bool> _explain(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(worshipText(context, title)),
          content: Text(worshipText(context, body)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(worshipText(context, 'worship_cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(worshipText(context, action)),
            ),
          ],
        ),
      ) ??
      false;

  /// Explains first; only an explicit "continue" sends the user to Android settings.
  Future<void> _toggleOverlay(bool enabled) async {
    if (!enabled) {
      setState(() {
        overlay = false;
        autoHide = false;
      });
      return;
    }
    final status = await widget.cubit.overlayStatus();
    if (!status.canDraw) {
      if (!mounted ||
          !await _explain(
            'worship_overlay_why_title',
            'worship_overlay_why_body',
            'worship_overlay_continue',
          )) {
        return;
      }
      await widget.cubit.openOverlaySettings();
    }
    if (mounted) setState(() => overlay = true);
  }

  Future<void> _toggleAutoHide(bool enabled) async {
    if (enabled && !(await widget.cubit.overlayStatus()).usageAccess) {
      if (!mounted ||
          !await _explain(
            'worship_overlay_usage_title',
            'worship_overlay_usage_body',
            'worship_overlay_continue',
          )) {
        return;
      }
      await widget.cubit.openUsageSettings();
    }
    if (mounted) setState(() => autoHide = enabled);
  }

  @override
  Widget build(BuildContext context) => editor(
    'worship_edit_plan',
    [
      numberField(pages, 'worship_daily_pages'),
      numberField(start, 'worship_start_page'),
      DropdownButtonFormField<String>(
        initialValue: appId,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: worshipText(context, 'worship_reader'),
          helperText: widget.cubit.state.readerApps.isEmpty
              ? worshipText(context, 'worship_no_reader')
              : null,
        ),
        items: widget.cubit.state.readerApps
            .map(
              (app) => DropdownMenuItem(
                value: app.id,
                child: Text(app.label, overflow: TextOverflow.ellipsis),
              ),
            )
            .toList(),
        onChanged: saving ? null : (value) => setState(() => appId = value),
      ),
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(worshipText(context, 'worship_overlay')),
        subtitle: Text(worshipText(context, 'worship_overlay_hint')),
        value: overlay,
        onChanged: saving ? null : _toggleOverlay,
      ),
      if (overlay)
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(worshipText(context, 'worship_overlay_autohide')),
          subtitle: Text(worshipText(context, 'worship_overlay_autohide_hint')),
          value: autoHide,
          onChanged: saving ? null : _toggleAutoHide,
        ),
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(worshipText(context, 'worship_reminder')),
        value: reminder != null,
        onChanged: saving
            ? null
            : (enabled) async {
                if (!enabled) {
                  setState(() => reminder = null);
                  return;
                }
                final selected = await showTimePicker(
                  context: context,
                  initialTime: reminder ?? const TimeOfDay(hour: 20, minute: 0),
                );
                if (mounted && selected != null) {
                  setState(() => reminder = selected);
                }
              },
      ),
      if (reminder != null)
        OutlinedButton(
          onPressed: saving
              ? null
              : () async {
                  final selected = await showTimePicker(
                    context: context,
                    initialTime: reminder!,
                  );
                  if (mounted && selected != null) {
                    setState(() => reminder = selected);
                  }
                },
          child: Text(reminder!.format(context)),
        ),
    ],
    () {
      final count = parseWorshipNumber(pages.text);
      final next = parseWorshipNumber(start.text);
      if (count == null || next == null) {
        setState(() => error = 'worship_invalid_plan');
        return;
      }
      submit(
        () => widget.cubit.savePlan(
          WirdPlan(
            dailyPages: count,
            nextPage: next,
            readerAppId: appId,
            overlayEnabled: overlay,
            overlayAutoHide: overlay && autoHide,
            reminderMinute: reminder == null
                ? null
                : reminder!.hour * 60 + reminder!.minute,
          ),
          reminderTitle: worshipText(context, 'worship_wird'),
          reminderBody: worshipText(context, 'worship_reminder_body'),
        ),
        widget.cubit,
      );
    },
  );
}

class _OpeningSheet extends StatefulWidget {
  const _OpeningSheet({required this.cubit});
  final WorshipCubit cubit;
  @override
  State<_OpeningSheet> createState() => _OpeningSheetState();
}

class _OpeningSheetState extends _EditorState<_OpeningSheet> {
  final counts = {
    for (final prayer in ObligatoryPrayer.values)
      prayer: TextEditingController(text: '0'),
  };
  @override
  void dispose() {
    for (final controller in counts.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => editor(
    'worship_opening',
    [
      Text(worshipText(context, 'worship_opening_hint')),
      for (final prayer in ObligatoryPrayer.values)
        numberField(counts[prayer]!, 'worship_${prayer.name}'),
    ],
    () {
      final parsed = <ObligatoryPrayer, int>{};
      for (final entry in counts.entries) {
        final value = parseWorshipNumber(entry.value.text);
        if (value == null) {
          setState(() => error = 'worship_invalid_count');
          return;
        }
        parsed[entry.key] = value;
      }
      submit(() => widget.cubit.initializeLedger(parsed), widget.cubit);
    },
  );
}

class _LedgerSheet extends StatefulWidget {
  const _LedgerSheet({
    required this.cubit,
    required this.prayer,
    required this.adjustment,
  });
  final WorshipCubit cubit;
  final ObligatoryPrayer prayer;
  final bool adjustment;
  @override
  State<_LedgerSheet> createState() => _LedgerSheetState();
}

class _LedgerSheetState extends _EditorState<_LedgerSheet> {
  final count = TextEditingController(text: '1');
  final note = TextEditingController();
  @override
  void dispose() {
    count.dispose();
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => editor(
    widget.adjustment ? 'worship_adjust' : 'worship_pay',
    [
      Text(
        worshipText(context, 'worship_${widget.prayer.name}'),
        style: context.textTheme.titleLarge,
      ),
      numberField(
        count,
        widget.adjustment ? 'worship_adjust_delta' : 'worship_count',
        signed: widget.adjustment,
      ),
      TextField(
        controller: note,
        maxLength: 500,
        minLines: 1,
        maxLines: 3,
        enabled: !saving,
        decoration: InputDecoration(
          labelText: worshipText(
            context,
            widget.adjustment ? 'worship_reason' : 'worship_note',
          ),
        ),
      ),
    ],
    () {
      final value = parseWorshipNumber(count.text);
      if (value == null) {
        setState(() => error = 'worship_invalid_count');
        return;
      }
      submit(
        () => widget.adjustment
            ? widget.cubit.adjustLedger(widget.prayer, value, note: note.text)
            : widget.cubit.payQada(widget.prayer, value, note: note.text),
        widget.cubit,
      );
    },
  );
}

class _VoluntarySheet extends StatefulWidget {
  const _VoluntarySheet({required this.cubit});
  final WorshipCubit cubit;
  @override
  State<_VoluntarySheet> createState() => _VoluntarySheetState();
}

class _VoluntarySheetState extends _EditorState<_VoluntarySheet> {
  VoluntaryWorship kind = VoluntaryWorship.duha;
  final units = TextEditingController(text: '2');
  final note = TextEditingController();
  @override
  void dispose() {
    units.dispose();
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => editor(
    'worship_add_voluntary',
    [
      DropdownButtonFormField<VoluntaryWorship>(
        initialValue: kind,
        isExpanded: true,
        items: VoluntaryWorship.values
            .map(
              (value) => DropdownMenuItem(
                value: value,
                child: Text(worshipText(context, 'worship_${value.name}')),
              ),
            )
            .toList(),
        onChanged: saving
            ? null
            : (value) => setState(() {
                kind = value!;
                units.text = kind == VoluntaryWorship.fasting ? '1' : '2';
              }),
      ),
      if (kind != VoluntaryWorship.fasting) numberField(units, 'worship_units'),
      TextField(
        controller: note,
        maxLength: 500,
        minLines: 1,
        maxLines: 3,
        enabled: !saving,
        decoration: InputDecoration(
          labelText: worshipText(context, 'worship_note'),
        ),
      ),
    ],
    () {
      final count = parseWorshipNumber(units.text);
      if (count == null) {
        setState(() => error = 'worship_invalid_units');
        return;
      }
      submit(
        () => widget.cubit.addVoluntary(kind, count, note: note.text),
        widget.cubit,
      );
    },
  );
}

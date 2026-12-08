import 'package:adhan_dart/adhan_dart.dart';
import 'package:ramadan_assistant/core/navigation/feature_routes.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:ramadan_assistant/presentation/widgets/sakina_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart';
import 'package:ramadan_assistant/core/extensions/context_extensions.dart';
import 'package:ramadan_assistant/core/services/preferences_service.dart';
import 'package:ramadan_assistant/core/theme/ramadan_theme_extension.dart';
import 'package:ramadan_assistant/core/utils/permission_flow.dart';
import 'package:ramadan_assistant/presentation/screens/prayer_times_screen/bloc/prayer_times_event.dart';
import 'package:ramadan_assistant/presentation/screens/main_screen/widgets/rotating_hadith_card.dart';
import 'package:ramadan_assistant/presentation/screens/notifications_screen/notifications_screen.dart';
import 'package:ramadan_assistant/presentation/screens/prayer_times_screen/bloc/prayer_times_bloc.dart';
import 'package:ramadan_assistant/presentation/screens/prayer_times_screen/bloc/prayer_times_state.dart';
import 'package:ramadan_assistant/presentation/screens/settings_screen/settings_screen.dart';
import 'package:ramadan_assistant/features/umrah/presentation/umrah_strings.dart';
import 'package:ramadan_assistant/core/platform/home_widgets.dart';
import 'package:ramadan_assistant/features/home/home_day_cubit.dart';
import 'package:ramadan_assistant/features/home/today_card.dart';
import 'package:ramadan_assistant/features/wear/wear_actions.dart';
import 'package:ramadan_assistant/features/worship/domain/worship_models.dart';
import 'package:ramadan_assistant/presentation/screens/tasbih_screen/bloc/tasbih_bloc.dart';

class NormalHomeContent extends StatefulWidget {
  const NormalHomeContent({super.key, this.isRamadan = false, this.day});

  final bool isRamadan;

  /// The "your day" source; created from the app services when omitted.
  final HomeDayCubit? day;

  @override
  State<NormalHomeContent> createState() => _NormalHomeContentState();
}

class _NormalHomeContentState extends State<NormalHomeContent> {
  Timer? _clock;
  StreamSubscription<String>? _watch;
  HomeDayCubit? _day;
  bool _ownsDay = false;

  @override
  void initState() {
    super.initState();
    _day = widget.day;
    if (_day == null) {
      _day = FeatureRoutes.homeDay();
      _ownsDay = _day != null;
    }
    unawaited(_day?.load());
    // Prayers can be ticked on the prayers tab too; catch up on return.
    AppTabNavigation.index.addListener(_onTabChanged);
    // «صلّيت» / wird done from the watch.
    _watch = WearActions.changes.stream.listen((_) {
      if (mounted) unawaited(_day?.load());
    });
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && AppShellScope.isActive(context, 0)) setState(() {});
    });
    // Request permissions in-context after the first frame —
    // never trigger system prompts at cold start (Play UX guidance).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_requestPermissions());
    });
  }

  Future<void> _requestPermissions() async {
    final locationGranted = await PermissionFlow.requestCorePermissions(
      context,
    );
    if (mounted && locationGranted) {
      final bloc = context.read<PrayerTimesBloc>();
      if (bloc.state is PrayerTimesInitial || bloc.state is PrayerTimesError) {
        bloc.add(LoadPrayerTimes(locale: context.locale.languageCode));
      }
    }
  }

  void _onTabChanged() {
    if (mounted && AppTabNavigation.index.value == 0) unawaited(_day?.load());
  }

  @override
  void dispose() {
    AppTabNavigation.index.removeListener(_onTabChanged);
    unawaited(_watch?.cancel());
    _clock?.cancel();
    if (_ownsDay) unawaited(_day?.close());
    super.dispose();
  }

  /// Opens [screen] and refreshes the day line when the user comes back,
  /// since prayers, wird and qada may have changed there.
  Future<void> _openAndRefresh(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) unawaited(_day?.load());
  }

  /// Feeds the Android home-screen widgets (prayer, wird, tasbih names).
  /// Unchanged data is not rewritten, so calling this on every build is cheap.
  void _publishWidgets(
    Map<ObligatoryPrayer, DateTime> times,
    DateTime tomorrowFajr,
    HomeDayState day,
  ) {
    if (!mounted) return;
    final loc = context.loc;
    final arabic = context.locale.languageCode == 'ar';
    final clock = DateFormat.jm(context.locale.languageCode);
    String n(int v) => arabic
        ? '$v'.replaceAllMapped(
            RegExp('[0-9]'),
            (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)],
          )
        : '$v';
    unawaited(
      HomeWidgets.publishPrayers(
        prayers: [
          for (final p in ObligatoryPrayer.values)
            (
              key: p.name,
              name: p.name.tr(),
              at: times[p]!,
              time: clock.format(times[p]!),
              done: day.status(p) == PrayerStatus.completed,
            ),
        ],
        tomorrowFajr: (
          name: 'fajr'.tr(),
          at: tomorrowFajr,
          time: clock.format(tomorrowFajr),
        ),
        nextLabel: 'next_prayer'.tr(),
        inLabel: loc.widget_in,
        staleLabel: loc.widget_stale,
      ),
    );
    final plan = day.worship?.plan;
    final completion = day.worship?.completion;
    if (plan != null) {
      final start = completion?.startPage ?? plan.nextPage;
      final end = completion?.endPage ?? plan.endPage;
      unawaited(
        HomeWidgets.publishWird(
          day: worshipDay(DateTime.now()),
          title: loc.home_wird,
          range: '${n(start)}–${n(end)}',
          done: completion != null,
          status: loc.home_wird_done,
          pendingStatus: loc.home_wird_pages(n(plan.dailyPages)),
        ),
      );
    }
    unawaited(
      HomeWidgets.publishWearLabels(
        language: context.locale.languageCode,
        labels: {
          'app': loc.ui_brand,
          'tasbih': loc.tasbih,
          'umrah': umrahText(context, 'title'),
          'next': 'next_prayer'.tr(),
          'in': loc.widget_in,
          'round': umrahText(context, 'live_btn_round'),
          'undo': loc.tasbih_live_undo,
          'noPhone': loc.wear_open_phone,
          'today': 'today'.tr(),
          'wird': loc.home_wird,
          'qada': loc.home_qada_left,
          'tasbihToday': loc.home_tasbih_today,
          'noEvent': loc.home_no_events,
          'prayed': loc.prayer_alert_prayed,
          'wirdDone': loc.home_wird_done,
          'done': loc.home_wird_done,
        },
      ),
    );
    final now = DateTime.now();
    final upcoming =
        day.events.where((e) => e.endUtc.toLocal().isAfter(now)).toList()
          ..sort((a, b) => a.startUtc.compareTo(b.startUtc));
    final worship = day.worship;
    unawaited(
      HomeWidgets.publishWearDay(
        qada: worship == null || !worship.ledgerInitialized
            ? null
            : n(worship.totalRemaining),
        tasbihSaved: day.tasbihSaved,
        event: upcoming.isEmpty
            ? null
            : (
                title: upcoming.first.title,
                time: clock.format(upcoming.first.startUtc.toLocal()),
              ),
      ),
    );
    unawaited(
      HomeWidgets.publishTasbihLabels(
        title: context.loc.tasbih,
        plus: loc.tasbih_live_plus,
        done: loc.tasbih_live_done('{target}', '{target}'),
        names: {for (final key in TasbihBloc.defaultDhikrs) key: key.tr()},
      ),
    );
  }

  Widget _buildToday(BuildContext context) {
    final day = _day;
    if (day == null) return const SizedBox.shrink();
    return BlocBuilder<HomeDayCubit, HomeDayState>(
      bloc: day,
      builder: (context, dayState) =>
          BlocBuilder<PrayerTimesBloc, PrayerTimesState>(
            builder: (context, prayerState) {
              final times = prayerState is PrayerTimesLoaded
                  ? {
                      ObligatoryPrayer.fajr: prayerState.prayerTimes.fajr
                          .toLocal(),
                      ObligatoryPrayer.dhuhr: prayerState.prayerTimes.dhuhr
                          .toLocal(),
                      ObligatoryPrayer.asr: prayerState.prayerTimes.asr
                          .toLocal(),
                      ObligatoryPrayer.maghrib: prayerState.prayerTimes.maghrib
                          .toLocal(),
                      ObligatoryPrayer.isha: prayerState.prayerTimes.isha
                          .toLocal(),
                    }
                  : null;
              // Rebuilt on every tap; only the unsaved taps are added to
              // the saved total.
              final tasbih = context.watch<TasbihBloc>();
              if (prayerState is PrayerTimesLoaded && times != null) {
                final tomorrow = prayerState.prayerTimes.fajrAfter.toLocal();
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => _publishWidgets(times, tomorrow, dayState),
                );
              }
              return TodayCard(
                state: dayState,
                now: DateTime.now(),
                prayerTimes: times,
                tasbihCurrent: tasbih.pendingCount,
                onTogglePrayer: (prayer) {
                  HapticFeedback.selectionClick();
                  day.togglePrayer(prayer);
                },
                onOpenWird: () => _openAndRefresh(FeatureRoutes.worship()),
                onOpenWorship: () => _openAndRefresh(FeatureRoutes.worship()),
                onOpenPlanner: () => _openAndRefresh(FeatureRoutes.planner()),
                onOpenTasbih: () => AppTabNavigation.select(context, 3),
                onRetry: day.load,
              );
            },
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.ramadanTheme;
    final today = HijriCalendar.now();
    final gregorian = DateTime.now();

    return Scaffold(
      backgroundColor: context.backgroundColor,
      extendBody: true,
      bottomNavigationBar: SakinaBottomBar.standalone(context),
      // Keeps scrolled content out from under the status bar.
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            _buildSliverAppBar(context, theme, today, gregorian),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  const SizedBox(height: 16),
                  if (widget.isRamadan) ...[
                    Text(
                      'ramadan_kareem'.tr(),
                      style: context.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                  ],
                  _buildHeroSection(context),
                  const SizedBox(height: 16),
                  _buildToday(context),
                  const SizedBox(height: 24),

                  SakinaSectionTitle(context.loc.ui_daily_tools),
                  const SizedBox(height: 12),
                  _buildFeaturesGrid(context),
                  const SizedBox(height: 24),
                  const RotatingHadithCard(),
                  SizedBox(height: 32 + MediaQuery.paddingOf(context).bottom),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSliverAppBar(
    BuildContext context,
    RamadanThemeExtension theme,
    HijriCalendar today,
    DateTime gregorian,
  ) {
    final locale = context.locale.languageCode;

    return SliverAppBar(
      floating: true,
      pinned: false,
      toolbarHeight: 56,
      centerTitle: true,
      backgroundColor: theme.background,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: context.isDark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      automaticallyImplyLeading: false,
      titleSpacing: 20,
      title: Text(context.loc.ui_brand, style: context.textTheme.titleLarge),
      actions: [
        FutureBuilder<int>(
          future: PreferencesService.getInstance().then(
            (p) => p.getPendingUpdateCount(),
          ),
          builder: (context, snapshot) => IconButton(
            tooltip: 'notifications'.tr(),
            icon: Badge(
              isLabelVisible: (snapshot.data ?? 0) > 0,
              label: Text('${snapshot.data ?? 0}'),
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            ),
          ),
        ),
        IconButton(
          tooltip: 'settings_title'.tr(),
          icon: const Icon(Icons.settings_outlined),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SettingsScreen()),
          ),
        ),
        const SizedBox(width: 8),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(32),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 12),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  DateFormat('EEEE، d MMMM', locale).format(gregorian),
                  style: context.textTheme.bodySmall,
                ),
                Text(
                  hijriDateLabel(context, today),
                  style: context.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroSection(BuildContext context) {
    final theme = context.ramadanTheme;

    return BlocBuilder<PrayerTimesBloc, PrayerTimesState>(
      builder: (context, state) {
        if (state is PrayerTimesLoaded) {
          final nextPrayer = _getNextPrayer(state.prayerTimes);
          final progress = _calculateProgress(state.prayerTimes);

          final remaining = nextPrayer.time.difference(DateTime.now());
          final timeLeft = context.digits(
            '${remaining.inHours.toString().padLeft(2, '0')}:${(remaining.inMinutes % 60).toString().padLeft(2, '0')}',
          );
          return Material(
            color: SakinaColors.hero(context),
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              // The prayers tab, not a second copy of it.
              onTap: () => AppTabNavigation.select(context, 1),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'next_prayer'.tr(),
                            style: context.textTheme.bodySmall?.copyWith(
                              color: SakinaColors.onHeroMuted,
                            ),
                          ),
                        ),
                        // The same icon the prayers list uses for it.
                        Icon(
                          switch (nextPrayer.name) {
                            'dhuhr' => Icons.wb_sunny_outlined,
                            'asr' => Icons.wb_sunny_rounded,
                            'maghrib' => Icons.nightlight_outlined,
                            'isha' => Icons.bedtime_outlined,
                            _ => Icons.wb_twilight_rounded,
                          },
                          color: SakinaColors.onHeroMuted,
                          size: 24,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 24,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          nextPrayer.name.tr(),
                          style: context.textTheme.displayMedium?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          DateFormat.jm(
                            context.locale.languageCode,
                          ).format(nextPrayer.time),
                          style: context.textTheme.headlineLarge?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 16,
                          color: SakinaColors.onHeroMuted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            state.locationName,
                            style: context.textTheme.bodySmall?.copyWith(
                              color: SakinaColors.onHeroMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: progress,
                        backgroundColor: Colors.white.withValues(alpha: .12),
                        valueColor: AlwaysStoppedAnimation(theme.accent),
                        minHeight: 5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${context.loc.ui_remaining}  $timeLeft',
                      // The progress bar is the hero's one gold element.
                      style: context.textTheme.bodySmall?.copyWith(
                        color: SakinaColors.onHeroMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        if (state is PrayerTimesError) {
          return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: theme.cardSurface,
              borderRadius: BorderRadius.circular(kSakinaCardRadius),
              boxShadow: sakinaCardShadow(context),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('prayer_times'.tr(), style: context.textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(
                  'location_error_title'.tr(),
                  style: context.textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => context.read<PrayerTimesBloc>().add(
                        LoadPrayerTimes(
                          locale: context.locale.languageCode,
                          requestPermission: true,
                        ),
                      ),
                      icon: const Icon(Icons.refresh),
                      label: Text('retry'.tr()),
                    ),
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SettingsScreen(),
                        ),
                      ),
                      child: Text('settings_title'.tr()),
                    ),
                  ],
                ),
              ],
            ),
          );
        }
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: theme.cardSurface,
            borderRadius: BorderRadius.circular(kSakinaCardRadius),
            boxShadow: sakinaCardShadow(context),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('prayer_times'.tr(), style: context.textTheme.titleLarge),
              const SizedBox(height: 24),
              LinearProgressIndicator(semanticsLabel: 'prayer_times'.tr()),
            ],
          ),
        );
      },
    );
  }

  /// The tools that are not tabs: one grouped list, the same shape as
  /// settings, so labels wrap freely on small phones and large text.
  Widget _buildFeaturesGrid(BuildContext context) {
    final tools = <(String, IconData, Widget Function())>[
      (
        context.loc.features_worship,
        Icons.menu_book_outlined,
        FeatureRoutes.worship,
      ),
      (
        context.loc.features_planner,
        Icons.calendar_month_outlined,
        FeatureRoutes.planner,
      ),
      (umrahText(context, 'title'), Icons.mosque_outlined, FeatureRoutes.umrah),
      (
        context.loc.features_library,
        Icons.local_library_outlined,
        FeatureRoutes.library,
      ),
    ];
    return SakinaCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < tools.length; i++) ...[
            SakinaSettingsTile(
              leading: SakinaIconChip(tools[i].$2),
              title: Text(tools[i].$1, style: context.textTheme.titleMedium),
              trailing: Icon(
                Icons.chevron_right,
                textDirection: Directionality.of(context),
                color: SakinaColors.chevron(context),
                size: 20,
              ),
              onTap: () => _openAndRefresh(tools[i].$3()),
            ),
            if (i < tools.length - 1)
              Divider(
                height: 1,
                indent: 64,
                endIndent: 16,
                color: context.ramadanTheme.borderColor,
              ),
          ],
        ],
      ),
    );
  }

  ({String name, DateTime time}) _getNextPrayer(PrayerTimes prayerTimes) {
    final now = DateTime.now();

    final prayers = [
      {'name': 'fajr', 'time': prayerTimes.fajr.toLocal()},
      {'name': 'dhuhr', 'time': prayerTimes.dhuhr.toLocal()},
      {'name': 'asr', 'time': prayerTimes.asr.toLocal()},
      {'name': 'maghrib', 'time': prayerTimes.maghrib.toLocal()},
      {'name': 'isha', 'time': prayerTimes.isha.toLocal()},
    ];

    for (final prayer in prayers) {
      if (now.isBefore(prayer['time'] as DateTime)) {
        return (
          name: prayer['name'] as String,
          time: prayer['time'] as DateTime,
        );
      }
    }

    final tomorrowFajr = prayerTimes.fajrAfter.toLocal();
    return (name: 'fajr', time: tomorrowFajr);
  }

  double _calculateProgress(PrayerTimes prayerTimes) {
    final now = DateTime.now();

    final fajr = prayerTimes.fajr.toLocal();
    final dhuhr = prayerTimes.dhuhr.toLocal();
    final asr = prayerTimes.asr.toLocal();
    final maghrib = prayerTimes.maghrib.toLocal();
    final isha = prayerTimes.isha.toLocal();

    DateTime startTime;
    DateTime endTime;

    if (now.isBefore(fajr)) {
      startTime = prayerTimes.ishaBefore.toLocal();
      endTime = fajr;
    } else if (now.isBefore(dhuhr)) {
      startTime = fajr;
      endTime = dhuhr;
    } else if (now.isBefore(asr)) {
      startTime = dhuhr;
      endTime = asr;
    } else if (now.isBefore(maghrib)) {
      startTime = asr;
      endTime = maghrib;
    } else if (now.isBefore(isha)) {
      startTime = maghrib;
      endTime = isha;
    } else {
      startTime = isha;
      endTime = prayerTimes.fajrAfter.toLocal();
    }

    final totalDuration = endTime.difference(startTime).inSeconds;
    final elapsedDuration = now.difference(startTime).inSeconds;

    if (totalDuration <= 0) {
      return 0;
    }
    return (elapsedDuration / totalDuration).clamp(0.0, 1.0);
  }
}

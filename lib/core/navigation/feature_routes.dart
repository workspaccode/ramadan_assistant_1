import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:drift/drift.dart' show ComparableExpr;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:ramadan_assistant/data/local/database/app_database.dart';
import 'package:ramadan_assistant/features/home/home_day_cubit.dart';
import 'package:ramadan_assistant/core/di/service_locator.dart';
import 'package:ramadan_assistant/core/persistence/auto_sync_service.dart';
import 'package:ramadan_assistant/core/persistence/document_store.dart';
import 'package:ramadan_assistant/core/persistence/prefs_sync_endpoint.dart';
import 'package:ramadan_assistant/core/platform/feature_platform.dart';
import 'package:ramadan_assistant/features/library/library_cubit.dart';
import 'package:ramadan_assistant/features/library/library_repository.dart';
import 'package:ramadan_assistant/features/library/library_screen.dart';
import 'package:ramadan_assistant/features/planner/data/document_planner_repository.dart';
import 'package:ramadan_assistant/features/planner/data/planner_platform_adapters.dart';
import 'package:ramadan_assistant/features/planner/presentation/planner_screen.dart';
import 'package:ramadan_assistant/features/shortcuts/presentation/shortcuts_screen.dart';
import 'package:ramadan_assistant/features/shortcuts/presentation/local_data_screen.dart';
import 'package:ramadan_assistant/features/umrah/data/umrah_live_notification.dart';
import 'package:ramadan_assistant/features/umrah/data/sai_motion_data.dart';
import 'package:ramadan_assistant/features/umrah/data/umrah_repository.dart';
import 'package:ramadan_assistant/features/umrah/presentation/sai_motion_cubit.dart';
import 'package:ramadan_assistant/features/umrah/presentation/umrah_cubit.dart';
import 'package:ramadan_assistant/features/umrah/presentation/umrah_screen.dart';
import 'package:ramadan_assistant/features/worship/data/android_worship_adapters.dart';
import 'package:ramadan_assistant/features/worship/data/worship_repository.dart';
import 'package:ramadan_assistant/features/worship/presentation/worship_cubit.dart';
import 'package:ramadan_assistant/features/worship/presentation/worship_screen.dart';
import 'package:ramadan_assistant/presentation/widgets/sakina_ui.dart';

/// The composition boundary keeps service lookup out of feature widgets.
class FeatureRoutes {
  static Widget planner() => PlannerScreen(
    repository: DocumentPlannerRepository(sl<DocumentStore>()),
    reminders: const AwesomePlannerReminders(),
    calendar: const AndroidDeviceCalendarPort(),
  );
  static Widget worship() => BlocProvider<WorshipCubit>(
    create: (_) => WorshipCubit(
      WorshipRepository(sl<DocumentStore>()),
      readers: const AndroidQuranReader(),
      overlays: AndroidReaderOverlay(),
      reminders: AwesomeWorshipReminder(),
    ),
    child: Builder(
      builder: (context) => WorshipScreen(cubit: context.read<WorshipCubit>()),
    ),
  );
  static Widget library() => BlocProvider<LibraryCubit>(
    create: (_) => LibraryCubit(LibraryRepository(sl<DocumentStore>()))..load(),
    child: const LibraryScreen(),
  );
  static Widget umrah() => BlocProvider<UmrahCubit>(
    create: (_) => UmrahCubit(
      UmrahRepository(sl<DocumentStore>()),
      live: UmrahLiveNotification(),
    )..load(),
    // Sa'i lap hints read the Android step counter; elsewhere the screen
    // simply has no hints row.
    child: defaultTargetPlatform == TargetPlatform.android
        ? BlocProvider<SaiMotionCubit>(
            // At once, not on first read: hints must follow every step.
            lazy: false,
            create: (context) => SaiMotionCubit(
              umrah: context.read<UmrahCubit>(),
              steps: const PlatformStepSource(),
              store: const PrefsSaiMotionStore(),
              requestPermission: _activityPermission,
            )..load(),
            child: const UmrahScreen(),
          )
        : const UmrahScreen(),
  );

  /// Asks for the physical-activity permission; once refused for good, the
  /// system settings are the only way back, so they open instead.
  static Future<bool> _activityPermission() async {
    final status = await Permission.activityRecognition.request();
    if (status.isPermanentlyDenied) await openAppSettings();
    return status.isGranted;
  }

  /// The home "your day" source, or null where app services are not set up
  /// (widget tests that render the home screen alone).
  static HomeDayCubit? homeDay() {
    if (!sl.isRegistered<DocumentStore>() || !sl.isRegistered<AppDatabase>()) {
      return null;
    }
    final database = sl<AppDatabase>();
    return HomeDayCubit(
      worship: WorshipRepository(sl<DocumentStore>()),
      planner: DocumentPlannerRepository(sl<DocumentStore>()),
      tasbihToday: (day) async {
        final rows = await (database.select(
          database.tasbihSessions,
        )..where((row) => row.createdAt.isBiggerOrEqualValue(day))).get();
        return rows.fold<int>(0, (total, row) => total + row.count);
      },
      tasbihWatch: (day) =>
          (database.select(database.tasbihSessions)
                ..where((row) => row.createdAt.isBiggerOrEqualValue(day)))
              .watch()
              .map(
                (rows) => rows.fold<int>(0, (total, row) => total + row.count),
              ),
    );
  }

  static Widget shortcuts() => ShortcutsScreen(platform: sl<FeaturePlatform>());
  static Widget localData() => LocalDataScreen(
    store: sl<DocumentStore>(),
    endpoint: sl<PrefsSyncEndpointSource>(),
    sync: sl<AutoSyncService>(),
  );

  static Future<void> openShortcut(
    BuildContext context,
    AppShortcut shortcut,
  ) async {
    if (!context.mounted) return;
    if (shortcut == AppShortcut.tasbih || shortcut == AppShortcut.prayers) {
      AppTabNavigation.select(context, shortcut == AppShortcut.tasbih ? 3 : 1);
      return;
    }
    Navigator.of(context).popUntil((route) => route.isFirst);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => switch (shortcut) {
          AppShortcut.worship => worship(),
          AppShortcut.planner => planner(),
          AppShortcut.library => library(),
          AppShortcut.umrah => umrah(),
          _ => const SizedBox.shrink(),
        },
      ),
    );
  }
}

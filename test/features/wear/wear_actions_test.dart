import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramadan_assistant/core/di/service_locator.dart';
import 'package:ramadan_assistant/core/persistence/document_store.dart';
import 'package:ramadan_assistant/core/persistence/drift_document_store.dart';
import 'package:ramadan_assistant/core/platform/home_widgets.dart';
import 'package:ramadan_assistant/data/local/database/app_database.dart';
import 'package:ramadan_assistant/features/wear/wear_actions.dart';
import 'package:ramadan_assistant/features/worship/data/worship_repository.dart';
import 'package:ramadan_assistant/features/worship/domain/worship_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A step taken on the watch must land exactly where the phone's own
/// buttons write, so both devices show the same result.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase database;
  late WorshipRepository worship;
  final today = worshipDay(DateTime.now());

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await sl.reset();
    database = AppDatabase.forTesting(NativeDatabase.memory());
    final store = DriftDocumentStore(database);
    sl.registerSingleton<DocumentStore>(store);
    worship = WorshipRepository(store);
  });
  tearDown(() async {
    await sl.reset();
    await database.close();
  });

  Future<Map<String, dynamic>> widget(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
  }

  test('«صلّيت» from the watch = the phone\'s record and widget', () async {
    await HomeWidgets.publishPrayers(
      prayers: [
        for (final p in ObligatoryPrayer.values)
          (
            key: p.name,
            name: p.name,
            at: DateTime.now().subtract(const Duration(hours: 1)),
            time: '',
            done: false,
          ),
      ],
      tomorrowFajr: (name: 'fajr', at: DateTime.now(), time: ''),
      nextLabel: '',
      inLabel: '',
      staleLabel: '',
    );
    final changed = WearActions.changes.stream.first;
    await WearActions.apply('prayer.done|asr|$today');
    await changed;

    final saved = await worship.load(day: today);
    expect(saved.status(ObligatoryPrayer.asr), PrayerStatus.completed);
    expect(saved.status(ObligatoryPrayer.fajr), PrayerStatus.pending);
    final items = (await widget(HomeWidgets.prayersKey))['items'] as List;
    expect(items.where((i) => i['done'] == true).map((i) => i['key']), ['asr']);
  });

  test('wird done from the watch = the phone\'s completion', () async {
    await worship.savePlan(
      const WirdPlan(dailyPages: 2, nextPage: 10, reminderMinute: 20 * 60),
    );
    await HomeWidgets.publishWird(
      day: today,
      title: 'ورد اليوم',
      range: '١٠–١١',
      done: false,
      status: 'أتممت',
      pendingStatus: 'صفحتان',
    );
    await WearActions.apply('wird.done|$today');

    final saved = await worship.load(day: today);
    expect(saved.completion, isNotNull);
    expect((await widget(HomeWidgets.wirdKey))['done'], isTrue);
  });

  test('a refused step changes nothing', () async {
    // No wird plan yet: the phone would refuse too.
    await WearActions.apply('wird.done|$today');
    expect((await worship.load(day: today)).completion, isNull);
    await WearActions.apply('prayer.done|nonsense|$today');
    await WearActions.apply('unknown');
  });

  test('watch day data for the dashboard', () async {
    await HomeWidgets.publishWearDay(
      qada: '٤٨',
      tasbihSaved: 300,
      event: (title: 'اجتماع', time: '٥:٠٠ م'),
    );
    final day = await widget(HomeWidgets.wearDayKey);
    expect(day['qada'], '٤٨');
    expect(day['tasbihSaved'], 300);
    expect((day['event'] as Map)['title'], 'اجتماع');
  });
}

import 'dart:async';

import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart' show Locale;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramadan_assistant/core/l10n/app_localizations.dart';
import 'package:ramadan_assistant/data/local/database/app_database.dart';
import 'package:ramadan_assistant/features/tasbih/tasbih_live.dart';
import 'package:ramadan_assistant/presentation/screens/tasbih_screen/bloc/tasbih_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Store implements TasbihCounterStore {
  _Store([this.saved]);
  TasbihSnapshot? saved;
  @override
  Future<TasbihSnapshot?> load() async => saved;
  @override
  Future<void> save(TasbihSnapshot snapshot) async => saved = snapshot;
}

class _Surface implements TasbihLiveSurface {
  bool enabled = true;
  final shown = <TasbihSnapshot>[];
  int clears = 0;
  final controller = StreamController<TasbihLiveAction>.broadcast();
  @override
  Stream<TasbihLiveAction> get actions => controller.stream;
  @override
  Future<bool> isEnabled() async => enabled;
  @override
  Future<void> setEnabled(bool value) async => enabled = value;
  @override
  Future<void> show(TasbihSnapshot snapshot) async => shown.add(snapshot);
  @override
  Future<void> clear() async => clears++;
}

const _subhan = TasbihSnapshot(dhikr: 'SubhanAllah', target: 33, count: 21);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase database;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    database = AppDatabase.forTesting(NativeDatabase.memory());
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('vibration'),
          (_) async => null,
        );
  });
  tearDown(() => database.close());

  Future<TasbihState> next(TasbihBloc bloc, bool Function(TasbihState) when) =>
      bloc.stream.firstWhere(when).timeout(const Duration(seconds: 2));

  test('restores the count saved before the app was closed', () async {
    final bloc = TasbihBloc(database, counterStore: _Store(_subhan));
    addTearDown(bloc.close);
    final restored = next(bloc, (s) => s.count == 21);
    bloc.add(RestoreTasbih());
    final state = await restored;
    expect(state.currentDhikr, 'SubhanAllah');
    expect(state.target, 33);
  });

  test('a set finished from the lock screen is saved to history', () async {
    final bloc = TasbihBloc(
      database,
      counterStore: _Store(_subhan.withCount(33)),
    );
    addTearDown(bloc.close);
    final restored = next(bloc, (s) => s is TasbihCompleted);
    bloc.add(RestoreTasbih());
    await restored;
    await pumpEventQueue();
    final rows = await database.select(database.tasbihSessions).get();
    expect(rows.single.count, 33);
    expect(rows.single.completedAt, isNotNull);
  });

  test('every tap is stored, mirrored, and can be undone', () async {
    final store = _Store();
    final live = _Surface();
    final bloc = TasbihBloc(database, counterStore: store, live: live);
    addTearDown(bloc.close);
    final two = next(bloc, (s) => s.count == 2);
    bloc
      ..add(IncrementCounter())
      ..add(IncrementCounter());
    await two;
    await pumpEventQueue();
    expect(store.saved?.count, 2);
    expect(live.shown.last.count, 2);

    final one = next(bloc, (s) => s.count == 1);
    bloc.add(DecrementCounter());
    await one;
    await pumpEventQueue();
    expect(store.saved?.count, 1);
    expect(live.shown.last.count, 1);
  });

  test('undo never goes below zero', () async {
    final bloc = TasbihBloc(database);
    addTearDown(bloc.close);
    bloc.add(DecrementCounter());
    await pumpEventQueue();
    expect(bloc.state.count, 0);
  });

  test('+1 and undo pressed on the watch reach the open counter', () async {
    final live = _Surface();
    final bloc = TasbihBloc(database, live: live);
    addTearDown(bloc.close);
    final up = next(bloc, (s) => s.count == 2);
    live.controller
      ..add(TasbihLiveAction.increment)
      ..add(TasbihLiveAction.increment);
    await up;
    final down = next(bloc, (s) => s.count == 1);
    live.controller.add(TasbihLiveAction.undo);
    await down;
  });

  test('switching the surface off clears it', () async {
    final live = _Surface();
    final bloc = TasbihBloc(database, live: live);
    addTearDown(bloc.close);
    await bloc.setLiveEnabled(false);
    expect(live.enabled, isFalse);
    expect(live.clears, 1);
    await bloc.setLiveEnabled(true);
    expect(live.shown.last.count, 0);
  });

  test(
    'with the app closed, a lock-screen +1 changes the saved count',
    () async {
      final store = _Store(_subhan);
      final handled = await TasbihLiveNotification.handleAction(
        ReceivedAction().fromMap({
          'payload': {'type': TasbihLiveNotification.payloadType},
          'buttonKeyPressed': TasbihLiveNotification.plusKey,
        }),
        store: store,
      );
      expect(handled, isTrue);
      expect(store.saved?.count, 22);
    },
  );

  test('other notifications are left alone', () async {
    final store = _Store(_subhan);
    final handled = await TasbihLiveNotification.handleAction(
      ReceivedAction().fromMap({
        'payload': {'type': 'planner'},
      }),
      store: store,
    );
    expect(handled, isFalse);
    expect(store.saved?.count, 21);
  });

  test('damaged saved data is ignored, never negative', () {
    expect(TasbihSnapshot.fromJson({'dhikr': '', 'target': 33}), isNull);
    expect(TasbihSnapshot.fromJson('oops'), isNull);
    expect(
      TasbihSnapshot.fromJson({
        'dhikr': 'SubhanAllah',
        'target': 33,
        'count': -4,
      })?.count,
      0,
    );
  });

  test('notification text: Arabic digits and remaining count', () {
    final l = lookupAppLocalizations(const Locale('ar'));
    final c = TasbihLiveNotification.liveContent(_subhan, l);
    expect(c.title, contains('٢١ / ٣٣'));
    expect(c.body, contains('١٢'));
    expect(c.plus, '+١');
    expect(c.percent, closeTo(21 / 33 * 100, .001));
    final done = TasbihLiveNotification.liveContent(_subhan.withCount(33), l);
    expect(done.percent, 100);
  });

  group('completion alert', () {
    TasbihSnapshot at(int count, {int target = 33}) =>
        TasbihSnapshot(dhikr: 'SubhanAllah', target: target, count: count);

    test('fires on each full round, once', () {
      expect(TasbihLiveNotification.isNewMilestone(at(33), null), isTrue);
      expect(
        TasbihLiveNotification.isNewMilestone(at(66), 'SubhanAllah|33'),
        isTrue,
      );
      // Counting back and forth over 33 does not repeat it.
      expect(
        TasbihLiveNotification.isNewMilestone(at(33), 'SubhanAllah|33'),
        isFalse,
      );
    });

    test('not between rounds or at zero', () {
      expect(TasbihLiveNotification.isNewMilestone(at(32), null), isFalse);
      expect(TasbihLiveNotification.isNewMilestone(at(0), null), isFalse);
      expect(
        TasbihLiveNotification.isNewMilestone(at(100, target: 100), null),
        isTrue,
      );
    });
  });
}

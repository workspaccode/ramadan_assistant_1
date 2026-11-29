import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ramadan_assistant/core/platform/home_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The JSON written here is the contract with the native widgets
/// (android/.../widgets/Widgets.kt); field names must not drift.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<Map<String, dynamic>> read(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
  }

  test(
    'prayers: items with epoch, time text, done; tomorrow; labels',
    () async {
      final fajr = DateTime(2026, 11, 28, 4, 52);
      await HomeWidgets.publishPrayers(
        prayers: [
          (key: 'fajr', name: 'الفجر', at: fajr, time: '٤:٥٢ ص', done: true),
        ],
        tomorrowFajr: (
          name: 'الفجر',
          at: fajr.add(const Duration(days: 1)),
          time: '٤:٥٣ ص',
        ),
        nextLabel: 'الصلاة القادمة',
        inLabel: 'بعد',
        staleLabel: 'افتح التطبيق',
      );
      final data = await read(HomeWidgets.prayersKey);
      final item = (data['items'] as List).single as Map;
      expect(item['at'], fajr.millisecondsSinceEpoch);
      expect(item['time'], '٤:٥٢ ص');
      expect(item['done'], isTrue);
      expect((data['tomorrow'] as Map)['time'], '٤:٥٣ ص');
      expect((data['labels'] as Map)['in'], 'بعد');
    },
  );

  test('umrah: progress is a whole percentage within 0–100', () async {
    await HomeWidgets.publishUmrah(
      active: true,
      title: 'الطواف · الشوط ٤ من ٧',
      body: 'دعاء',
      percent: 3 / 7 * 100,
      idle: 'لا عمرة جارية',
    );
    final data = await read(HomeWidgets.umrahKey);
    expect(data['active'], isTrue);
    expect(data['progress'], 43);
  });

  test('wird carries its day so another day reads as not done', () async {
    await HomeWidgets.publishWird(
      day: '2026-11-28',
      title: 'ورد اليوم',
      range: '٢٤٢–٢٥١',
      done: true,
      status: 'تم',
      pendingStatus: '١٠ صفحات',
    );
    final data = await read(HomeWidgets.wirdKey);
    expect(data['day'], '2026-11-28');
    expect(data['done'], isTrue);
    expect(data['pending'], '١٠ صفحات');
  });

  test('tasbih labels map the stored dhikr keys to names', () async {
    await HomeWidgets.publishTasbihLabels(
      title: 'التسبيح',
      plus: '+١',
      names: {'SubhanAllah': 'سبحان الله'},
    );
    final data = await read(HomeWidgets.tasbihLabelsKey);
    expect((data['names'] as Map)['SubhanAllah'], 'سبحان الله');
    expect(data['plus'], '+١');
  });
}

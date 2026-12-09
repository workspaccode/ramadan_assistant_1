import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tawabti_motion/tawabti_motion.dart';

/// The phone's step counter as [StepReading]s.
abstract interface class StepSource {
  /// Fails with a [PlatformException] coded `no_step_counter` on a phone
  /// without one.
  Stream<StepReading> readings();
}

/// Android's step counter, through `StepCounterBridge.kt`. Readings carry
/// the wall-clock time of each step in milliseconds.
class PlatformStepSource implements StepSource {
  const PlatformStepSource();

  static const _channel = EventChannel('app.tawabti/steps');

  @override
  Stream<StepReading> readings() =>
      _channel.receiveBroadcastStream().map((event) {
        final map = event as Map;
        return StepReading(
          Duration(milliseconds: (map['atMs'] as num).toInt()),
          (map['total'] as num).toInt(),
        );
      });
}

/// Where the Sa'i step state is kept between launches.
abstract interface class SaiMotionStore {
  Future<Map<String, Object?>?> load();
  Future<void> save(Map<String, Object?> data);
}

/// Kept in SharedPreferences on purpose, not the document store: documents
/// are queued for the optional sync, and step data never leaves the phone.
class PrefsSaiMotionStore implements SaiMotionStore {
  const PrefsSaiMotionStore();

  static const _key = 'umrah.sai_motion';

  @override
  Future<Map<String, Object?>?> load() async {
    final text = (await SharedPreferences.getInstance()).getString(_key);
    if (text == null) return null;
    try {
      return (jsonDecode(text) as Map).cast<String, Object?>();
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> save(Map<String, Object?> data) async =>
      (await SharedPreferences.getInstance()).setString(_key, jsonEncode(data));
}

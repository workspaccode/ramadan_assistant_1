import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramadan_assistant/core/extensions/context_extensions.dart';
import 'package:ramadan_assistant/core/l10n/app_localizations.dart';
import 'package:ramadan_assistant/core/l10n/arabic_material_localizations.dart';
import 'package:ramadan_assistant/core/theme/app_theme.dart';
import 'package:ramadan_assistant/data/local/database/app_database.dart';
import 'package:ramadan_assistant/presentation/screens/tasbih_screen/bloc/tasbih_bloc.dart';
import 'package:ramadan_assistant/presentation/screens/tasbih_screen/widgets/tasbih_night_view.dart';
import '../../support/real_shadows.dart';

void main() {
  testWidgets('night mode: any tap counts, undo takes one back', (
    tester,
  ) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('vibration'),
          (_) async => null,
        );
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final font = FontLoader('Cairo')
      ..addFont(rootBundle.load('assets/fonts/Cairo.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final bloc = TasbihBloc(database);
    addTearDown(() async {
      await bloc.close();
      await database.close();
    });
    final boundary = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: AppTheme.getDarkTheme(const Locale('ar')),
        home: Builder(
          builder: (context) {
            AppLocalizationsLookup.init(context);
            return RepaintBoundary(
              key: boundary,
              child: BlocProvider.value(
                value: bloc,
                child: const TasbihNightView(),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Taps far from the number still count.
    await tester.tapAt(const Offset(40, 120));
    await tester.tapAt(const Offset(350, 600));
    await tester.tapAt(const Offset(200, 400));
    await tester.pumpAndSettle();
    expect(bloc.state.count, 3);
    expect(find.text('٣'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.undo_rounded));
    await tester.pumpAndSettle();
    expect(bloc.state.count, 2);
    expect(tester.takeException(), isNull);

    if (const bool.fromEnvironment('CAPTURE_UI')) {
      await showRealShadows(tester);
      await tester.runAsync(() async {
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await render.toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('report/ui/tasbih/tasbih-night.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(png!.buffer.asUint8List());
        image.dispose();
      });
      await hideRealShadows(tester);
    }
  });
}

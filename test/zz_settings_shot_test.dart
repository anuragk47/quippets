import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quippets/core/app.dart';
import 'package:quippets/core/registry.dart';
import 'package:quippets/core/state.dart';
import 'package:quippets/core/tokens.dart';
import 'package:quippets/ui/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Temporary: renders Settings on Android and iOS for a screenshot.
void main() {
  final out = Platform.environment['SHARE_SHOTS'];
  for (final plat in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('settings shot $plat', (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('quippets/widget'), (c) async => null);
      await tester.runAsync(() async {
        final l = FontLoader('Pixelify')..addFont(rootBundle.load('assets/fonts/PixelifySans.ttf'));
        await l.load();
        final d = FontLoader('QuippetsDigits')..addFont(rootBundle.load('assets/fonts/QuippetsDigits-Regular.ttf'));
        await d.load();
        final b = FontLoader('QuippetsDigitsBold')..addFont(rootBundle.load('assets/fonts/QuippetsDigits-Bold.ttf'));
        await b.load();
        SharedPreferences.setMockInitialValues({});
        Pp.state = await AppState.load();
        Pp.reg = await PetRegistry.load();
      });
      debugDefaultTargetPlatformOverride = plat;
      tester.view.physicalSize = const Size(412 * 2.0, 2600 * 2.0);
      tester.view.devicePixelRatio = 2.0;
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          key: key,
          child: Scaffold(backgroundColor: C.bg, body: SettingsScreen(onChangePets: () {})),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 500));
      if (out != null) {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final img = await b.toImage(pixelRatio: 2.0);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory(out).createSync(recursive: true);
          File('$out/settings-${plat.name}.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }
      debugDefaultTargetPlatformOverride = null;
      tester.view.reset();
    });
  }
}

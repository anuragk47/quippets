import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show LicenseEntryWithLineBreaks, LicenseRegistry, kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show SystemChrome, SystemUiMode, SystemUiOverlayStyle, rootBundle;

import 'core/app.dart';
import 'core/lines.dart';
import 'core/registry.dart';
import 'core/sfx.dart';
import 'core/state.dart';
import 'core/tokens.dart';
import 'core/web_ready.dart';
import 'core/widget_bridge.dart';
import 'core/widget_sync.dart';
import 'games/day.dart';
import 'games/packs.dart';
import 'ui/frame_hud.dart';
import 'ui/onboarding.dart';
import 'ui/shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  _registerLicences();
  // A pet's habitat runs behind the status bar and the gesture bar.
  if (!kIsWeb) unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  runApp(const PixelPetsApp());
}

/// Clear system bars with light icons, on every page.
const _systemBars = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarDividerColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.light,
  systemNavigationBarContrastEnforced: false,
);

/// Adds the bundled art and font licences to Flutter's licence page
/// (Settings > Open-source licences), so the notices ship with every copy of the app.
void _registerLicences() {
  LicenseRegistry.addLicense(() async* {
    const bundled = {
      'Pixbits (pet art, Jahanvi Singh)': 'THIRD_PARTY_LICENSE_PIXBITS.txt',
      'Pixelify Sans (font)': 'assets/fonts/OFL.txt',
      'Silkscreen (Quippets Digits and Letters fonts)': 'assets/fonts/OFL-Silkscreen.txt',
    };
    for (final e in bundled.entries) {
      yield LicenseEntryWithLineBreaks([e.key], await rootBundle.loadString(e.value));
    }
  });
}

class PixelPetsApp extends StatelessWidget {
  const PixelPetsApp({super.key});

  @override
  Widget build(BuildContext context) {
    final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
    return MaterialApp(
      title: 'Quippets',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        scaffoldBackgroundColor: C.bg,
        colorScheme: base.colorScheme.copyWith(primary: C.accent, secondary: C.sky, surface: C.bg, onSurface: C.ink),
        textTheme: base.textTheme.apply(fontFamily: 'QuippetsDigits', fontFamilyFallback: const ['Pixelify'], bodyColor: C.ink, displayColor: C.ink),
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        hoverColor: const Color(0x14FFFFFF),
        dividerColor: C.raised,
        snackBarTheme: const SnackBarThemeData(backgroundColor: C.bubble),
      ),
      home: const Boot(),
      builder: (context, child) {
        final page = FrameHud.enabled ? Stack(children: [if (child != null) child, const FrameHud()]) : child ?? const SizedBox.shrink();
        return kIsWeb ? page : AnnotatedRegion<SystemUiOverlayStyle>(value: _systemBars, child: page);
      },
    );
  }
}

/// Loads everything, showing a playful loader meanwhile.
class Boot extends StatefulWidget {
  const Boot({super.key});

  @override
  State<Boot> createState() => _BootState();
}

class _BootState extends State<Boot> {
  late final Future<void> _ready = _load();

  Future<void> _load() async {
    // Start all three loads at once.
    final stateF = AppState.load();
    final regF = PetRegistry.load();
    final libF = LineLibrary.load();
    Pp.state = await stateF;
    Pp.reg = await regF;
    Pp.lib = await libF;
    Pp.state.dropMissing((id) => Pp.reg.byId(id) != null);
    Pp.picker = LinePicker(Pp.lib, Pp.state, petById: Pp.reg.byId)..secretWords = (forWidget) => Packs.answersAhead(forWidget ? 21 : 2);
    Sfx.i.init();
    // Web: decode your pets' sounds right after the first tap.
    Sfx.i.warmUp = () => Pp.state.adopted.map((id) => Pp.reg.byId(id)?.sound).whereType<String>();
    void sync() {
      Sfx.i.enabled = Pp.state.sound;
      Sfx.i.haptics = Pp.state.haptics;
      Sfx.i.phoneSound = WidgetBridge.phoneQuiet.value.sound;
      Sfx.i.phoneHaptics = WidgetBridge.phoneQuiet.value.haptics;
    }

    sync();
    Pp.state.addListener(sync);
    WidgetBridge.phoneQuiet.addListener(sync);
    // Android: feed the home-screen widgets (no-op on web).
    unawaited(WidgetSync.i.start());
    // Hide the web page's pixel loader once the first real screen has drawn.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      signalReady();
      Today.i.watch();
      unawaited(Packs.loadWords());
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _ready,
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('The pets got stuck in the loading screen.\n${snap.error}', textAlign: TextAlign.center, style: px(15, color: C.mute)),
              ),
            ),
          );
        }
        if (snap.connectionState != ConnectionState.done) return const LoadingScreen();
        return AnimatedBuilder(
          animation: Pp.state,
          builder: (context, _) {
            final s = Pp.state;
            if (!s.pickedPets) return const PickScreen();
            if (!s.sawGetApp) return const GetAppScreen();
            return const Shell();
          },
        );
      },
    );
  }
}

/// The in-app half of the loader (the HTML loader in web/index.html covers
/// the time before Flutter starts). Three pixel blobs hop in turn.
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  static const _msgs = ['Waking up the pets...', 'Fluffing the frog...', 'Counting whale bubbles...', 'Untangling the snake...', 'Polishing pixels...'];
  final int _start = Random().nextInt(_msgs.length);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const colors = [Color(0xFFF28C28), Color(0xFF4CB848), Color(0xFF5AA9E6)];
    return Scaffold(
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final step = (_c.value * 3).floor();
              return Row(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < 3; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Transform.translate(
                      offset: Offset(0, step == i ? -14 : 0),
                      child: Container(width: 28, height: 28, color: colors[i]),
                    ),
                  ),
              ]);
            },
          ),
          const SizedBox(height: 22),
          Text('Quippets', style: titleStyle(30)),
          const SizedBox(height: 8),
          AnimatedBuilder(
            animation: _c,
            builder: (context, _) => Text(
              _msgs[(_start + DateTime.now().millisecondsSinceEpoch ~/ 1100) % _msgs.length],
              style: px(14, color: C.mute),
            ),
          ),
        ]),
      ),
    );
  }
}

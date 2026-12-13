import 'dart:math';

import 'package:flutter/material.dart';

import 'core/app.dart';
import 'core/lines.dart';
import 'core/registry.dart';
import 'core/sfx.dart';
import 'core/state.dart';
import 'core/tokens.dart';
import 'ui/onboarding.dart';
import 'ui/shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PixelPetsApp());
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
        textTheme: base.textTheme.apply(fontFamily: 'Pixelify', bodyColor: C.ink, displayColor: C.ink),
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        hoverColor: const Color(0x14FFFFFF),
        dividerColor: C.raised,
        snackBarTheme: const SnackBarThemeData(backgroundColor: C.bubble),
      ),
      home: const Boot(),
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
    final started = DateTime.now();
    Pp.state = await AppState.load();
    Pp.reg = await PetRegistry.load();
    Pp.lib = await LineLibrary.load();
    Pp.picker = LinePicker(Pp.lib, Pp.state);
    await Sfx.i.init();
    void sync() {
      Sfx.i.enabled = Pp.state.sound;
      Sfx.i.haptics = Pp.state.haptics;
    }

    sync();
    Pp.state.addListener(sync);
    // Keep the loader up long enough to be seen, never so long it annoys.
    final spent = DateTime.now().difference(started).inMilliseconds;
    if (spent < 500) await Future<void>.delayed(Duration(milliseconds: 500 - spent));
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
  late final String _msg = _msgs[Random().nextInt(_msgs.length)];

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
          Text(_msg, style: px(14, color: C.mute)),
        ]),
      ),
    );
  }
}

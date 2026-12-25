import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app.dart';
import '../core/backup_file.dart';
import '../core/config.dart';
import '../core/tokens.dart';
import '../core/widget_bridge.dart';
import 'kit.dart';
import 'widget_ui.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;

/// The same on Android, iOS and the web. Change it with
/// `tools/version.sh set <version>`, which also updates pubspec.yaml.
const appVersion = '0.2.0';

String get _platformName => kIsWeb
    ? 'web'
    : defaultTargetPlatform == TargetPlatform.iOS
        ? 'iOS'
        : 'Android';

class SettingsScreen extends StatelessWidget {
  final VoidCallback onChangePets;
  final bool wide;

  /// Space after the last line, to clear the navigation pill.
  final double bottom;
  const SettingsScreen({super.key, required this.onChangePets, this.wide = false, this.bottom = 24});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Pp.state,
      builder: (context, _) {
        final s = Pp.state;
        Widget card(List<Widget> children) => Container(
              decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(16)),
              clipBehavior: Clip.antiAlias,
              child: Material(color: Colors.transparent, child: Column(children: children)),
            );
        Widget link(String label, VoidCallback onTap) => InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                child: Row(children: [
                  Expanded(child: Text(label, style: px(16))),
                  const PxIcon('chevron', size: 12, color: C.mute),
                ]),
              ),
            );
        const div = Divider(height: 1, thickness: 1, color: C.raised);
        return ListView(
          padding: EdgeInsets.fromLTRB(wide ? 32 : 20, 8, wide ? 32 : 20, bottom),
          children: [
            Text('Settings', style: pageTitleStyle()),
            const SizedBox(height: 18),
            card([
              // Android: a grid with an App and a Widgets column. Elsewhere
              // (web, iOS) widgets can't play sounds, so two plain switches.
              if (WidgetBridge.supported && !WidgetBridge.isIOS)
                const _SoundGrid()
              else ...[
                SwitchRow(label: 'Sound', help: 'Every boop, purr and fanfare', value: s.sound, onChanged: s.setSound),
                div,
                SwitchRow(label: 'Haptics', help: 'A light tick on every boop, where supported', value: s.haptics, onChanged: s.setHaptics),
              ],
              div,
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Animations', style: px(16)),
                  Text(kIsWeb ? 'Follow your device or browser\'s reduce-motion setting.' : 'Follow your phone\'s reduce-motion setting.', style: px(13, color: C.mute)),
                ]),
              ),
            ]),
            const SizedBox(height: 18),
            card([
              link('Change my pets', onChangePets),
              div,
              kIsWeb ? link('Get the app (widgets!)', () => showGetApp(context)) : link('Add a widget', () => addAWidget(context)),
            ]),
            const SizedBox(height: 22),
            Text('Your data', style: px(14, color: C.ink)),
            const SizedBox(height: 8),
            card([
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
                child: Text.rich(
                  TextSpan(style: px(15, color: C.mute, height: 1.4), children: [
                    const TextSpan(text: 'You have booped '),
                    TextSpan(text: '${s.petsBooped} ${s.petsBooped == 1 ? 'pet' : 'pets'}', style: px(15, w: 700, color: C.ink)),
                    const TextSpan(text: ' '),
                    TextSpan(text: '${s.totalBoops} ${s.totalBoops == 1 ? 'time' : 'times'}', style: px(15, w: 700, color: C.accent)),
                    const TextSpan(text: '.'),
                  ]),
                ),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: Text('Save a backup file to keep your pets, names and boops safe, or to move them to another device or the app.',
                    style: px(13, color: C.mute, height: 1.4)),
              ),
              div,
              link('Save my data', () => _save(context)),
              div,
              link('Load from a backup file', () => _load(context)),
              div,
              InkWell(
                onTap: () => _confirmReset(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                  child: Row(children: [
                    const PxIcon('restart', size: 14, color: Color(0xFFFF8FB1)),
                    const SizedBox(width: 10),
                    Expanded(child: Text('Start over', style: px(16, color: const Color(0xFFFF8FB1)))),
                  ]),
                ),
              ),
            ]),
            const SizedBox(height: 22),
            Text('About', style: px(14, color: C.ink)),
            const SizedBox(height: 8),
            card([
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    if (Pp.reg.byId('cat') != null) PetSprite(Pp.reg.byId('cat')!, size: 28),
                    const SizedBox(width: 10),
                    Text('About the app', style: px(16)),
                  ]),
                  const SizedBox(height: 8),
                  Text(
                    'Quippets are tiny pixel pets with big opinions. Boop one and it says something: '
                    'a pun, a fortune, a fun fact, a riddle, or a roast you probably earned. '
                    'Pick up to three, give them silly names, and visit when your day needs a little nonsense. '
                    'No feeding, no guilt. They just like being booped.',
                    style: px(14, color: C.mute, height: 1.5),
                  ),
                  if (_RateButton.shown) ...[
                    const SizedBox(height: 14),
                    const _RateButton(),
                  ],
                ]),
              ),
              div,
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Free and open source', style: px(16)),
                  const SizedBox(height: 6),
                  Text(
                    'Quippets is free, with no ads and no tracking. The whole thing is open source: '
                    'peek at the code, add a pet, write funnier lines, or make your own version.',
                    style: px(14, color: C.mute, height: 1.5),
                  ),
                  const SizedBox(height: 12),
                  const _LinkChip('View source on GitHub', 'https://github.com/anuragk47/quippets'),
                ]),
              ),
            ]),
            const SizedBox(height: 22),
            Text('Credits', style: px(14, color: C.ink)),
            const SizedBox(height: 8),
            card([
              const _Credit(
                title: 'Pet art: Pixbits',
                body: 'Every pet is drawn from Pixbits, a set of pixel icons by Jahanvi Singh. '
                    'Her pixel icon generator makes new ones, if you want to add your own pets.',
                links: [
                  _LinkChip('Pixbits', 'https://pixbits.iamjahanvi.com'),
                  _LinkChip('Icon generator', 'https://github.com/iamjahanvi/pixel-icon-generator'),
                  _LinkChip('MIT licence', 'https://github.com/anuragk47/quippets/blob/main/THIRD_PARTY_LICENSE_PIXBITS.txt'),
                ],
              ),
              div,
              const _Credit(
                title: 'Font: Pixelify Sans',
                body: 'All the text, from the speech bubbles to this page, is set in Pixelify Sans by Stefie Justprince.',
                links: [
                  _LinkChip('Pixelify Sans', 'https://fonts.google.com/specimen/Pixelify+Sans'),
                  _LinkChip('SIL Open Font Licence', 'https://github.com/anuragk47/quippets/blob/main/assets/fonts/OFL.txt'),
                ],
              ),
              div,
              const _Credit(
                title: 'Numbers: Silkscreen',
                body: 'Boop counts and other numbers use the digits from Silkscreen by Jason Kottke.',
                links: [
                  _LinkChip('Silkscreen', 'https://fonts.google.com/specimen/Silkscreen'),
                  _LinkChip('SIL Open Font Licence', 'https://github.com/anuragk47/quippets/blob/main/assets/fonts/OFL-Silkscreen.txt'),
                ],
              ),
              div,
              link('Open-source licences', () => showLicensePage(
                    context: context,
                    applicationName: 'Quippets',
                    applicationVersion: appVersion,
                  )),
            ]),
            // About the developer comes last, after the credits.
            const SizedBox(height: 22),
            card([
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('About the developer', style: px(16)),
                  const SizedBox(height: 6),
                  Text(
                    'Hi! I\'m Anurag, a product designer in Bangalore. I built Quippets, the website and the apps, '
                    'for fun, and to give these pixel critters something to say. Come say hi, the pets would approve.',
                    style: px(14, color: C.mute, height: 1.5),
                  ),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: const [
                    _LinkChip('Twitter / X', 'https://x.com/anurag_kumar380'),
                    _LinkChip('LinkedIn', 'https://www.linkedin.com/in/anuragkumac3e9/'),
                    _LinkChip('Portfolio', 'https://anuragk.framer.website'),
                  ]),
                ]),
              ),
            ]),
            const SizedBox(height: 28),
            const Divider(height: 1, thickness: 1, color: C.raised),
            const SizedBox(height: 14),
            Semantics(
              label: 'Made with love and Claude',
              excludeSemantics: true,
              child: Row(children: [
                Text('Made with', style: px(13, color: C.mute)),
                const SizedBox(width: 6),
                const PxIcon('heart', size: 13, color: Color(0xFFFF5C8A)),
                const SizedBox(width: 6),
                Text('and', style: px(13, color: C.mute)),
                const SizedBox(width: 6),
                const PxIcon('claude', size: 12, color: Color(0xFFD97757)),
              ]),
            ),
            const SizedBox(height: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Quippets  \u00b7  Version $appVersion ($_platformName)', style: px(12, w: 600, color: C.mute)),
              const SizedBox(height: 2),
              Text('Your pets are saved ${kIsWeb ? 'in this browser' : 'on this phone'}. Save a backup to keep them safe.', style: px(11, color: C.mute)),
            ]),
          ],
        );
      },
    );
  }

  Future<void> _save(BuildContext context) async {
    if (!backupSupported) {
      toast(context, 'Backups work on the web for now. Coming to the app soon.');
      return;
    }
    final d = DateTime.now();
    final name = 'quippets-backup-${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}.json';
    try {
      final saved = await saveTextFile(name, Pp.state.exportJson());
      if (saved && context.mounted) toast(context, 'Saved $name');
    } catch (_) {
      if (context.mounted) toast(context, 'Couldn\'t save the file. Try again?');
    }
  }

  Future<void> _load(BuildContext context) async {
    if (!backupSupported) {
      toast(context, 'Backups work on the web for now. Coming to the app soon.');
      return;
    }
    String? text;
    try {
      text = await pickTextFile();
    } catch (_) {
      if (context.mounted) toast(context, 'Couldn\'t read that file.');
      return;
    }
    if (text == null || !context.mounted) return;
    final file = text;
    showPxSheet<void>(
      context,
      title: 'Load this backup?',
      body: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Your pets, nicknames, boops and settings here will be replaced with the ones in the file.',
            style: px(15, color: C.mute, height: 1.4)),
        const SizedBox(height: 16),
        PrimaryButton('Load backup', onTap: () {
          Navigator.of(ctx).pop();
          try {
            Pp.state.importJson(file);
            Pp.state.dropMissing((id) => Pp.reg.byId(id) != null);
            final n = Pp.state.adopted.length;
            toast(context, 'Welcome back! $n ${n == 1 ? 'pet is' : 'pets are'} home.');
          } on FormatException catch (e) {
            toast(context, e.message);
          }
        }),
        const SizedBox(height: 10),
        SecondaryButton('Cancel', onTap: () => Navigator.of(ctx).pop()),
      ]),
    );
  }

  void _confirmReset(BuildContext context) {
    showPxSheet<void>(
      context,
      title: 'Start over?',
      body: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('This clears your pets, nicknames and boops from ${kIsWeb ? 'this browser' : 'this phone'}. It can\'t be undone.', style: px(15, color: C.mute, height: 1.4)),
        const SizedBox(height: 16),
        PrimaryButton('Start over', onTap: () {
          Navigator.of(ctx).pop();
          Pp.state.reset();
        }),
        const SizedBox(height: 10),
        SecondaryButton('Keep my pets', onTap: () => Navigator.of(ctx).pop()),
      ]),
    );
  }
}

void _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

/// "Rate on Play Store" (Android) or "Rate on App Store" (iOS, once the App
/// Store link is in [StoreLinks.ios]). Not shown on the web.
class _RateButton extends StatelessWidget {
  const _RateButton();

  static bool get shown => WidgetBridge.supported && (!WidgetBridge.isIOS || StoreLinks.iosRate != null);

  Future<void> _rate(BuildContext context) async {
    Future<bool> go(String url) async {
      try {
        return await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      } catch (_) {
        return false;
      }
    }

    // Android: the Play Store app first, then the listing in the browser.
    final ok = WidgetBridge.isIOS
        ? await go(StoreLinks.iosRate!)
        : (await go(StoreLinks.androidRate) || await go(StoreLinks.android));
    if (!ok && context.mounted) toast(context, 'Couldn\'t open the store.');
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: SecondaryButton(
          WidgetBridge.isIOS ? 'Rate on App Store' : 'Rate on Play Store',
          radius: 14,
          icon: const PxIcon('star', size: 14, color: C.accent),
          onTap: () => _rate(context),
        ),
      );
}


/// One credit in Settings: a title, a line about it, and its links.
/// Settings > Sound & feel on Android: sound and haptics, each on or off in
/// the app and on home-screen widgets.
///
///                App   Widgets
///   Sound        [x]    [x]
///   Haptics      [x]    [ ]
class _SoundGrid extends StatelessWidget {
  const _SoundGrid();

  @override
  Widget build(BuildContext context) {
    final s = Pp.state;
    Widget head(String t) => SizedBox(width: 64, child: Text(t, textAlign: TextAlign.center, style: px(13, color: C.mute)));
    Widget row(String label, String help, bool app, bool widget, ValueChanged<bool> setApp, ValueChanged<bool> setWidget) {
      return Padding(
        padding: const EdgeInsets.only(left: 14, right: 4),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: px(16)),
              Text(help, style: px(13, color: C.mute)),
            ]),
          ),
          SizedBox(width: 64, child: PxCheck(value: app, label: '$label in the app', onChanged: setApp)),
          SizedBox(width: 64, child: PxCheck(value: widget, label: '$label on widgets', onChanged: setWidget)),
        ]),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.only(left: 14, right: 4),
          child: Row(children: [
            Expanded(child: Text('Sound & feel', style: px(14, color: C.mute))),
            ExcludeSemantics(child: head('App')),
            ExcludeSemantics(child: head('Widgets')),
          ]),
        ),
        row('Sound', 'Boops, purrs and fanfares', s.sound, s.widgetSound, s.setSound, s.setWidgetSound),
        row('Haptics', 'A buzz on every boop', s.haptics, s.widgetHaptics, s.setHaptics, s.setWidgetHaptics),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
          child: Text('Sounds play at your media volume and go quiet on vibrate, silent or Do Not Disturb.', style: px(13, color: C.mute, height: 1.35)),
        ),
      ]),
    );
  }
}

class _Credit extends StatelessWidget {
  final String title;
  final String body;
  final List<Widget> links;
  const _Credit({required this.title, required this.body, required this.links});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: px(16)),
        const SizedBox(height: 6),
        Text(body, style: px(14, color: C.mute, height: 1.5)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: links),
      ]),
    );
  }
}

class _LinkChip extends StatelessWidget {
  final String label;
  final String url;
  const _LinkChip(this.label, this.url);

  @override
  Widget build(BuildContext context) => Semantics(
        link: true,
        child: Material(
          color: C.raised,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            onTap: () => _open(url),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(label, style: px(13, w: 600)),
                const SizedBox(width: 6),
                const PxIcon('chevron', size: 10, color: C.mute),
              ]),
            ),
          ),
        ),
      );
}

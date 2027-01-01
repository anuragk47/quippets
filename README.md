<p align="center">
  <img src="docs/readme/icon.png" alt="Quippets app icon: a pixel-art ginger cat on a dark navy square" width="160" height="160">
</p>

<h1 align="center">Quippets</h1>

<p align="center"><b>Tiny pixel pets that never stop talking. Boop one for a pun, a fortune, a riddle or a gentle roast you probably earned.</b></p>

<p align="center">
  <a href="https://anuragk47.github.io/quippets/"><img src="docs/readme/btn-web.svg" alt="Play now on Web" width="252" height="84"></a>&nbsp;
  <a href="https://play.google.com/store/apps/details?id=com.anuragk.quippets"><img src="docs/readme/btn-android.svg" alt="Download for Android on Google Play" width="252" height="84"></a>&nbsp;
  <a href="https://apps.apple.com/app/id6852423617"><img src="docs/readme/btn-ios.svg" alt="Download for iOS on the App Store" width="252" height="84"></a>
</p>

<p align="center">Free · open source · no ads · <a href="https://anuragk47.github.io/quippets/">Web</a>, <a href="https://play.google.com/store/apps/details?id=com.anuragk.quippets">Android</a>, <a href="https://apps.apple.com/app/id6852423617">iPhone and iPad</a> · <a href="https://anuragk47.github.io/quippets/guide/">guide</a></p>

<p align="center">
  <img src="docs/readme/shot-cat.png" alt="Ginger cat laughing in a meadow after a boop, saying 'That boop was purr-fect.'" width="195">
  <img src="docs/readme/shot-play.png" alt="The Play sheet: four daily puzzles, each marked New today, and a Quiz" width="195">
  <img src="docs/readme/shot-walk.png" alt="One long walk: a cat follows a winding path through a garden, eating treats on the way home" width="195">
  <img src="docs/readme/shot-all.png" alt="All pets: a grid of pixel pets, from Elf and Reindeer to Ginger cat, Frog and Bee" width="195">
</p>

<p align="center">
  <img src="docs/readme/shot-widget.png" alt="A home-screen widget: a goldfish under the sea saying 'Blub! I'm small, shiny and full of opinions.'" width="400">
</p>

**New here?** The [guide](https://anuragk47.github.io/quippets/guide/) shows how to get Quippets on [Android](https://anuragk47.github.io/quippets/guide/#android), [iOS](https://anuragk47.github.io/quippets/guide/#ios) and the [web](https://anuragk47.github.io/quippets/guide/#web).

## What your pets do

- **Talk.** Boop one for a line. Pick from seven personalities (Goofball, Sassy, Sweetheart, Mystic, Corporate buddy, Rapper, Brainy), mix your own, or leave it on Random.
- **Dress the part.** Shades, crowns, wizard hats and a face to match the line.
- **Play.** Four little games with a new puzzle every midnight, the same for everyone, plus a Quiz that never runs out:
  - **Secret line-up:** work out which four pets are hiding, and where each one stands.
  - **One long walk:** find the one route home that eats every treat.
  - **Seating plan:** seat six fussy pets so they're all happy.
  - **Chewed word:** your pet ate some of the letters. Use the clue to fill them in.
- **Live on your home screen.** Boop your pet from a widget on Android, iPhone or iPad. Leave it alone and it nods off in a nightcap.

There are 35 pets to adopt, with more coming. Have up to three at a time. The five Christmas ones stay all year.

One Flutter codebase makes the website, the Android app and the iOS app, with a native home-screen widget on Android and iOS. Early design decisions are in [docs/implementation-plan.md](docs/implementation-plan.md).

## Repo layout

| Path | What |
|---|---|
| `lib/`, `assets/`, `web/` | The Flutter app, shared by web, Android and iOS |
| `android/`, `ios/` | Platform projects. The home-screen widget is native: Kotlin in `android/app/src/main/kotlin/`, Swift in `ios/QuippetsWidget/` and `ios/WidgetShared/` |
| `tools/` | Scripts that rebuild pet files, faces, sounds, widget art and the README buttons, and check lines and puzzles; `tools/games/` makes the daily puzzles; `tools/bench/` has the web benchmark and preview screenshots; `tools/android_ci.sh` and `tools/ios_ci.sh` drive the Android emulator and iOS simulator in CI |
| `docs/readme/` | Buttons and screenshots for this README (`tools/build_readme_buttons.py`, `tools/readme_shots.py`) |
| `docs/` | Implementation plan |
| `.github/workflows/` | `deploy-web.yml` publishes the site, `android.yml` builds the Android app and `ios.yml` builds the iOS app on every push to `main`; `preview.yml` screenshots other branches; `perf.yml` runs the web benchmark on demand |

## Testing switches

Add these to the site's address: `?time=day`, `dusk` or `night` (habitat lighting), `?mood=<name>` (hold a facial expression, e.g. `happy`), `?day=12` (the daily games' puzzles for day 12; only on `localhost`), `?dpr=2` (web: draw at 2x instead of the screen's own sharpness), `?hud=1` (frame meter: fps, worst gap, late frames; tap to reset).

## Run it

You need Flutter 3.50 (CI is pinned to 3.50.3).

```bash
git clone https://github.com/anuragk47/quippets.git
cd quippets
flutter create . --platforms=web,android,ios --project-name quippets --org com.anuragk   # adds missing platform files only
flutter pub get
flutter run -d chrome
```

## Deploy

Every push to `main` runs `.github/workflows/deploy-web.yml`: check lines and puzzles, analyze, test, `flutter build web --base-href /quippets/`, then publish to GitHub Pages. Nothing to do by hand.

## Test builds

Every push to `main` also puts an APK on the [android-latest release](https://github.com/anuragk47/quippets/releases/tag/android-latest), for trying changes before they reach Google Play. It can't update the Google Play version, and uninstalling that one deletes your pets, so most people should get Quippets from the stores.

## Version

Android, iOS and web share one version. `tools/version.sh set 1.2.3` changes it everywhere, and CI checks that it matches. The build number is the number of commits, so never force-push `main`.

## What's in the app

- **Onboarding:** pick up to 3 pets, then add one to your home screen (in the app) or get the app (on the web). Quick tips show new pet parents around.
- **Navigation pill** floating over every page with each adopted pet, All pets and Settings: icons on phones, with names on iPad and desktop, and on the right edge on iPhone Duo and phones held sideways.
- **Pet pages fill the screen** with the pet's habitat. One card holds its name, boops, share, Personality, Play and, in the app, Add to home screen (`lib/ui/pet_layout.dart` decides where everything goes for each screen size).
- **Pet pages** with every interaction:
  - tap to boop: move, particles, sound and a line with its category tag
  - tap 5 times fast: the pet bursts into its own pixels and reassembles
  - boop quickly to build a combo (a celebration every 10)
  - hold to pet: hearts, purring, then a cheesy line about you
  - drag to pick it up, let go to toss it: it bounces off the walls and floor, then waddles back
  - hover (desktop): it leans towards your pointer
  - leave it alone: it fidgets, gets bored, then sad, and falls asleep after 30 seconds (tap to wake it)
  - keyboard: Tab to the stage, Enter or Space to boop
- **Personality:** Random (default), or any mix of 14 kinds of lines grouped into seven personalities: Goofball (Puns, Riddles: two taps, question then answer), Sassy (Gentle roasts, Hot takes), Sweetheart (Cheesy lines, Pep talks), Mystic (Fortune cookie, Quotes), Corporate buddy (Office memes), Rapper (Rap verses, shown on two lines) and Brainy (Fun facts, Quiz: general-knowledge questions with three answer buttons on the pet page, shown as a riddle with A/B/C choices on widgets; New words, This week in history). Pets make their own sounds when you pet, toss or wake them. The pet page shows the personality's name, or Custom for any other mix. In the sheet, your pet shows each personality's face and outfit: a party hat, sparkles, an ID card on a lanyard, shades and a gold chain, glasses.
- **Faces and outfits:** pets change their face to suit the line, and sometimes put something on: shades, a crown, a graduation cap, a wizard hat, headphones and more (`lib/stage/reactions.dart` decides, `lib/stage/wear.dart` draws).
- **Play:** the four daily games and the Quiz. See [Daily games](#daily-games).
- **Home-screen widget** (4×2 on Android; Medium, Large and, on iPad, Extra Large on iOS):
  - tap to boop: the pet reacts and says its next line; five fast taps make it dizzy
  - the arrow opens the pet's page, still saying the same line
  - same faces and outfits as the app, a boop counter, and a scene that follows the clock
  - left alone, it gets bored after 3 hours and falls asleep after 8 (sooner at night)
- **Share:** a share button on every pet page makes a 4:5 picture of the pet saying its last line (or a sound, if it hasn't said anything yet), with its nickname and the Quippets link. Phones open the share sheet; desktop browsers save the picture and copy the link. The link (`?pet=fox`) opens that pet, or picks it for someone new.
- **All pets:** showcased collections on top (the Christmas pets), filters, Wake everyone, a page for each pet you haven't adopted yet, adopt and swap.
- **Settings:** sound and haptics (set separately for widgets on Android), change my pets, add a widget (in the app) or get the app (on the web), save or load a backup file, rate on Google Play (Android) or the App Store (iOS), credits, start over.
- **Get the app** (web): Android and iOS buttons at the top right from 900px; narrower, a Get the app button in the pet's card and at the top of All pets and Settings. They open [Google Play](https://play.google.com/store/apps/details?id=com.anuragk.quippets) and the [App Store](https://apps.apple.com/app/id6852423617); the links are `StoreLinks` in `lib/core/config.dart`.
- **Loading:** a pixel loading screen in `web/index.html` while Flutter starts, then a short in-app loader.

Everything is saved on your device with shared_preferences (localStorage on the web).

## Project layout

```
lib/
  main.dart              boot, theme, routing (pick -> get app -> shell)
  core/
    tokens.dart          colours, type, habitat colours (from the design canvas)
    models.dart          Pet, PetCollection (with date windows)
    registry.dart        loads assets/pets/index.json and every pet file
    lines.dart           categories, the line library, the line picker (all 'no repeat' rules)
    state.dart           AppState: adopted pets, nicknames, boops, settings, line memory
    sfx.dart             sound effects and haptics
    config.dart          store links and interaction tuning
    widget_*.dart        what the app shares with home-screen widgets
  stage/
    pet_stage.dart       the interactive pet (all gestures, physics, bubble)
    moves.dart           move library (keyframes)
    particles.dart       particle shapes and physics
    face.dart            facial expressions
    wear.dart            outfits: hats, shades, chains...
    reactions.dart       which face and outfit suit a line
    scene.dart           habitats, by day, dusk and night
  games/                 the daily games: day, puzzles, rules, and ui/ for their screens
  ui/
    shell.dart           page frame, tabs and routing
    nav_pill.dart        the floating navigation pill
    pet_layout.dart      where everything goes for each screen size
    pet_screen.dart      pet page and its card, nickname and swap sheets
    pickers.dart         the personality picker
    all_screen.dart      All pets, showcases, pet cards
    onboarding.dart      Pick your pets, Get the app
    settings_screen.dart
    widget_ui.dart       adding a widget from the app
    share_card.dart      the share picture and the share button
    kit.dart             buttons, chips, sheets, toasts, sprites, pixel icons, store buttons
assets/
  pets/index.json        collections and their pet files
  pets/core/*.json       the 30 core pets
  pets/christmas/*.json  5 Christmas pets
  lines/*.txt            all the copy, one line each
  games/*.txt            2,920 days of puzzles per game
  sounds/*.wav           synthesised sound effects
  fonts/                 Pixelify Sans, and Silkscreen's digits and capitals (OFL)
web/index.html           the pixel loading screen and link-preview tags
web/og.png               link-preview picture (tools/build_og_image.py)
tools/                   scripts that rebuild pets, sounds, puzzles and widget art
```

## Add a pet

1. Create `assets/pets/<collection>/<id>.json`:

```json
{
  "id": "hedgehog",
  "name": "Hedgehog",
  "habitat": "land",
  "moves": ["roll", "hop", "shrink"],
  "particles": "spark",
  "sound": "squeak",
  "soundLine": "snuff snuff",
  "new": true,
  "palette": { "K": "#000000", "a": "#8b5a2b" },
  "grid": ["................", "...16 rows of 16 characters..."],
  "sounds": ["snuffle", "sniff sniff?"],
  "puns": ["Puns about the pet, many at its own expense..."],
  "facts": ["Three true, checked facts..."]
}
```

- `moves`: the first is its signature (used 60% of the time). Pick from `stage/moves.dart`: hop, jump, stretch, squash, wiggle, waddle, spin, flutter, scuttle, shake, slide, roll, dive, float, tilt, shrink, pounce, sway, or `teleport` (pixel burst).
- `particles`: heart, note, bubble, star, spark, z, drop, snow.
- `sound`: any file name in `assets/sounds` (without `.wav`).
- `habitat`: land, sea, sky, space or snow (sets the floor colour and the filter).
- `"new": true` shows a "New" badge on its card.
- `sounds` (optional): extra noises, on top of `soundLine`, for the Pick screen and for sharing a pet that hasn't said anything yet.
- `hello` plus optional `hellos`: what it says when picked on the Pick screen. `byes`: what it says when un-picked (mixed with a few shared goodbyes). Neither repeats back to back.
- `puns`: about 30 per pet. In Puns mode a pet says one of its own about 40% of the time and a line from the shared `assets/lines/pun.txt` the rest.
- The sprite grid uses the Pixbits format; `tools/build_pets.py` builds pet files straight from Pixbits' `icons.json`.

2. Add the file to a collection in `assets/pets/index.json`. If it's in a new folder, add that folder under `assets:` in `pubspec.yaml`.

## Seasonal and showcased pets

A collection in `assets/pets/index.json` can have:

- `"showcase": true`: shown as a banner at the top of All pets while active
- `"from": "12-01", "to": "01-06"`: its active window (MM-DD; it can wrap over New Year)
- `"hideOutsideWindow": true`: hidden outside the window, unless already adopted
- `"badge": "Limited"` (optional): the badge on its cards while showcased
- `"badgeColor": "#E0533D"` and `"badgeIcon": "flake"`: the badge colour (also used for the showcase border and title) and an optional pixel icon (any `PxIcon` name)

To launch a new batch of pets, add a collection with `showcase: true` and a window, and list it first.

## Daily games

**Play** on a pet's card opens four daily games (Secret line-up, One long walk, Seating plan, Chewed word) and a Quiz that never runs out.

- Every puzzle is a row in `assets/games/*.txt`: row 1 is `GameDay.launch` (`lib/games/day.dart`), row 2 the day after, and so on for 2,920 days. Everyone gets the same row, and it changes at local midnight.
- **Never reorder, delete or edit a row that's been played**, or change the launch date (24 Dec 2026). Add new rows at the end. `python3 tools/check_games.py` checks that every puzzle has one answer, none repeats, and played rows match `main`; CI runs it.
- `tools/games/` has the generators. Rules are plain Dart in `lib/games/rules.dart`; screens are in `lib/games/ui/`.
- Only the current puzzle is saved: no streaks or history.
- The Quiz uses `assets/lines/quiz.txt` and shares what's been seen with the pets and widgets.

## Add more copy

Every category is a plain text file in `assets/lines/`, one line each (`#` starts a comment). Riddles are `question || answer`. Quiz questions are `question || right answer || wrong answer || wrong answer` (the app shuffles the three). New words are `word | meaning`, a new one on every boop. This week in history is `MM-DD | year | event`; a pet picks from every entry within 7 days of today. Roasts can use `{boops}` (today's boops), `{total}` (all-time boops for this pet) and `{pet}` (the pet's name). `pun.txt` holds puns about everything; each pet's own puns, sounds and facts live in its JSON file.

For the built-in pets, edit `tools/petdata.py` (base copy) or `tools/petcopy.py` (extra puns and sounds) and run `python3 tools/build_pets.py` to regenerate the JSON files.

The app remembers each line by a fingerprint of its words and when it was last shown, shared by all pets. It picks a random line you haven't seen; once you've seen a whole category, a random one from the half you saw longest ago. So you can add, reorder, delete or reword lines freely: new and reworded lines are the unseen ones and show up first. A pet's own puns and facts sit in the same pool as the shared ones, three times as likely as any one shared line. Lines queued for a home-screen widget count as seen only when the widget shows them.

Before a line goes in, `python3 tools/check_lines.py` (run by CI) checks it doesn't read like a repeat of another one (90% the same after ignoring case and punctuation). Pairs that predate the check are listed in `tools/line_dupes_known.txt`.

Rules for each category are on the "What pets say" board of the design canvas. Check fun facts and "This week in history" entries against a reliable source before release.

## Licence

Quippets is free and open source under the [MIT licence](LICENSE), © 2026 Anurag Kumar.

## Privacy

Quippets collects no personal data: everything stays on your device. Full policy: [anuragk47.github.io/quippets/privacy.html](https://anuragk47.github.io/quippets/privacy.html) (source: `web/privacy.html`).

## Credits

Creature sprites from [Pixbits](https://pixbits.iamjahanvi.com/) by Jahanvi Singh, MIT licence (`THIRD_PARTY_LICENSE_PIXBITS.txt`). Font: Pixelify Sans, SIL Open Font Licence (`assets/fonts/OFL.txt`). Numbers: a digits-only cut of Silkscreen by Jason Kottke, renamed Quippets Digits, and its capital letters, renamed Quippets Letters, SIL Open Font Licence (`assets/fonts/OFL-Silkscreen.txt`).

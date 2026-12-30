# Quippets: implementation plan

Quippets was called "Pixel pets" until 13 Dec 2026. Design source of truth: the "Pixel pets app screens" design canvas (Flow, States, Components & tokens, Motion & sound, Widgets & logic pages). Behaviour reference: the original single-file web prototype (removed from the repo on 19 Dec 2026; still in git history).

## Status

- **Repo:** github.com/anuragk47/quippets (web app, Android and iOS from one Flutter codebase). MIT licence.
- **v0 (web):** live at anuragk47.github.io/quippets; deploys to GitHub Pages on every push to `main`. Remaining: see "Backlog" and "Remaining v0 work".
- **Copy expansion:** merged to `main` on 13 Dec 2026 (PR #1): roughly triples every category, adds puns about everything, and ~8 hellos and 6 goodbyes per pet for the Pick screen. PR #2 (same day) replaced "On this day" with "This week in history". CI build and deploy passed for both.
- **v1 (Android + Wide widget): built 13 Dec 2026, waiting on a real-phone test.** App id `com.anuragk.quippets`, minSdk 26. Every push builds it on CI (`.github/workflows/android.yml`) and publishes the APK to the `android-latest` pre-release (github.com/anuragk47/quippets/releases/tag/android-latest), signed with a throwaway CI debug key for sideloading; version code = the workflow's run number. See "Android signing" below. CI also runs it on an API 34 emulator and pushes screenshots of the widget gallery, a hosted widget being tapped and the first-run flow to the `ci/android-shots` branch.
- v2 and v3 not started. The iOS folder exists (generated with Android) but has no widget yet.

## Backlog (agreed 13 Dec 2026, in this order)

1. ~~Settings: save and import data~~ Done 13 Dec on web: "Save my data" downloads `quippets-backup-YYYY-MM-DD.json` (format `quippets-backup`, version 1, the whole saved state); "Load from a backup file" replaces everything after a confirm. The same file must load in the Android and iOS apps: wire `lib/core/backup_file_*.dart` to a share/save sheet and file picker in v1/v2 (today it shows "coming soon" outside the web).
2. ~~Remember boops for pets you haven't adopted~~ Done 13 Dec. Settings shows "You have booped X pets Y times".
3. **Build the Android app and test the Wide widget** on a real phone (v1). Built; real-phone test pending.
4. When all of the above is done: **build the iOS app and test it, especially the widget** (v2).
5. **More widget sizes** (Solo, Trio; v3).

Already done on 13 Dec (from the same list): smoother swipe back, last line stays until the next tap, no "Get the app" button on adopted pet pages (the app will put "Add to home screen" there, hidden once the widget is added), riddle hint only in the bubble label, fixed-size step 2 widget with ellipsis.

## Anurag's to-do (14 Dec 2026)

**Delete these GitHub branches** (all merged or finished; on GitHub: Code → Branches → bin icon):
- [ ] `more-copy`, `this-week-history` (merged via PR #1 and #2)
- [ ] `expressions`, `widget-sharp`, `credits`, `credits-copy` (fully in `main`)
- [ ] `swipe-check` (old test branch; its features are in `main`)
- [ ] `material-ui` (merged 14 Dec)
- [ ] `ci/android-shots-widget-sharp` (screenshots for the merged `widget-sharp`)
- [ ] `step2-compact` and `ci/android-shots-step2-compact` (merged 14 Dec)
- [ ] `bundle-licences`, `open-source-licences` (merged via PR #3 and #4)
- [ ] `share-faces` (merged 15 Dec)

Keep `main`, `ci/android-shots`, `ci/perf` and `ci/preview` (CI writes screenshots and results there).

**Testing and checks (only Anurag can do these):**
- [ ] Test the Android widget on a real phone: tap speed after the app has been closed a while, whether quick boops skip frames, sound volume, resizing on the OnePlus launcher.
- [ ] Test the website on Safari (iPhone), Firefox and desktop Chrome: tap vs hold vs drag, swipe back, sound delay, pixel sharpness, first load on a slow connection.
- [ ] Fact-check the fun facts and "This week in history" entries (incl. ~180 facts and ~270 dates added 13 Dec).

**Publishing setup (when ready):**
- [ ] Play Store: create the Play Console listing, accept Play App Signing, make an upload key and add it as GitHub secrets (see "Android signing"), then put the Play link in `StoreLinks` (`lib/core/config.dart`) instead of the APK.
- [ ] iOS prerequisites: a Mac with Xcode, a paid Apple developer account, an iPhone for testing.
- [ ] Optional: a custom domain for the site.

**To build later (not now):** iOS app and widget (v2), backups on iOS, Solo and Trio widgets (v3), faces on the Pick screen / Wake everyone / home-screen widget, TalkBack pass.
- [x] Shared images show the pet's expression. Done 15 Dec: the share card draws the face, head pose and sign the pet has when Share is tapped; if it's only blinking or glancing, the reaction to its last line. Nothing extra runs while booping (the card is still drawn only on tap); benchmark unchanged within noise.

- [x] **Move off the deprecated Material import.** Done 14 Dec 2026: Flutter's `dart fix --apply --code=migrate_design_widgets` (run in CI on Flutter 3.50.3) switched all 18 files from `package:flutter/material.dart` to `package:material_ui/material_ui.dart` and added `material_ui: ^1.13.0`. `flutter analyze` reports no issues; static preview screens are pixel-identical. No compatibility bridge was needed. `pubspec.lock` is now committed so builds use the same package versions.

## Versions at a glance

| Version | Platforms | Widgets |
|---|---|---|
| v0 | Web (desktop + mobile browsers) | None. Header links to download the app (placeholders) |
| v1 | Android app | Wide |
| v2 | Android + iOS apps | Wide on both |
| v3 | Android + iOS apps | Solo and Trio added |

## Approach

- **One Flutter codebase from v0 onwards.** v0 ships it as Flutter web; v1 builds the same code for Android; v2 adds iOS. Nothing in v0 is throwaway.
- **Widgets:** native per platform. Android: Kotlin (Jetpack Glance, or RemoteViews if frame flipping needs it). iOS: SwiftUI + WidgetKit. Flutter can't draw home-screen widgets.
- **Bridge (v1+):** `home_widget` package for shared data and widget refresh.
- **Widget taps are handled natively** (Kotlin on Android, an App Intent on iOS), not through Dart callbacks, so a boop doesn't wait on the Flutter engine starting. Verify latency early.
- **Platform differences** (storage, sound, haptics, "can add widgets", store links) stay small and in `lib/core`, so v1 swaps them without touching screens.

## Pets and collections

- Each pet is one JSON file in `assets/pets/<collection>/`: sprite grid, 3 moves (signature first), particles, sound, sound line, sound variants, hello line plus more hellos, goodbyes, puns (~30), facts.
- Built-in pets are generated by `tools/build_pets.py` from `tools/petdata.py` (base copy and first hello), `tools/petcopy.py` (extra puns, sound variants, hellos and goodbyes) and Pixbits' `icons.json`.
- `assets/pets/index.json` lists collections. A collection can be **showcased** during a **date window** (MM-DD, can wrap over New Year) and **hidden outside it** unless already adopted. Showcased collections set their badge text, colour and icon (`badge`, `badgeColor`, `badgeIcon`). Pets can also carry a "New" badge.
- When every pet in a habitat belongs to an active showcase (Snow during Christmas), that habitat's filter tab takes the collection's name and sits right after "Mine". There is no separate showcase carousel.
- v0 ships 30 core pets and 5 **Christmas specials** (Elf, Reindeer, Gingerbread man, Polar bear, Snowman), live 1 Dec to 6 Jan with a holly-red "Limited" badge.
- Adding pets later = add JSON files + list them in a collection. The README has the steps.

## What pets say

- Copy lives in plain text files in `assets/lines/` (one line each), plus each pet's own puns, sounds, hellos, goodbyes and facts in its JSON file. Easy to grow without code changes.
- Counts: puns 400+ shared plus ~30 per pet (about 1,450 in all); fortunes 352; quotes 299; pep talks 280; roasts 257; hot takes 333; cheesy lines 274; fun facts 289 plus 3 per pet; office memes 287; rap verses 267; riddles 284; new words 429; This week in history 357 entries on 262 dates; sounds 6–9 per pet.
- **This week in history** (was "On this day"; `assets/lines/day.txt`, category id still `day`): a pet picks from every entry within 7 days either side of today. Every window has at least 8 entries (usually ~15); a test enforces this. Bubbles show the exact date. Random mode shows it at most once per pet per day.
- **Pick screen:** ~8 hellos per pet when picked; when un-picked, one of the pet's own 6 goodbyes (75%) or one of 6 shared ones. No line repeats back to back for the same pet. Unpicked pets chatter using their sound variants.
- **Puns** mix the pet's own puns (~40%, many self-roasts) with the shared pool of wordplay about everything else.
- **No repeats:** one shuffle bag per category, shared by all pets, so a line only comes back after every other line in that category has shown. Bags remember the list size they were built for; lines added in an update are shuffled into the current bag. History uses one bag per day; older day bags are pruned.
- Roast tokens: `{boops}` (today), `{total}` (all time), `{pet}` (name).
- On the pet page the last line stays up until the next tap. Riddles say "tap to answer" in the bubble label only.
- `test/copy_test.dart` guards sizes, duplicates and formats.

## Shared data

- Keys follow the App logic board: `adopted`, `nicknames`, `boops`, `says` (per pet), `lastPet`, `sound`, `haptics`, `widgetSound`, `widgetHaptics`, `bags`, `bagN`, `widgets[appWidgetId]`. Stored under `quippets.v1`.
- Storage: localStorage on web (v0, via shared_preferences); SharedPreferences on Android and an App Group on iOS (v1+), so widgets can read it.
- **Line queue instead of logic in three languages (v1+):** the Flutter app owns all line-picking rules (Random, shuffle bags, This week in history limits, riddle answers). It writes the next ~200 lines per pet and "They say" choice into shared storage; widgets just pop the next one. The app refills queues on open. Android can also refill in the background; iOS may only refill when the app is opened.

## Assets

- Sprites are drawn from the 16×16 grids at whole-number scales. For widgets (v1+), extend the sprite script to export every sprite and reaction frame (idle, A, B, C, scatter) as PNGs with particles drawn in.
- Sounds are synthesised by `tools/make_sounds.py` into small WAVs (27 sounds, ~560 KB) and played on every platform.
- Fonts: Pixelify Sans for text; numbers use "Quippets Digits", a digits-only cut of Silkscreen (Pixelify's 5 reads as S). Both SIL OFL.
- **Habitat scenes** (`lib/stage/scene.dart`): pixel backdrops for land, sea, sky, space and snow behind every pet page and the step 2 widget preview. They follow local time (day, dusk, night; `?time=day|dusk|night` to test) and react to boops, combos and landings. Use the same scenes in the real widgets later.

## Onboarding step 2: "Move them in" (14 Dec 2026)

Same screen on web and in the app (`GetAppScreen` in `lib/ui/onboarding.dart`), made compact and clearly about all your pets, not just one:
- Title "Move them in". Text: app "Your pets want a spot on your home screen. You can add them as widgets and boop them whenever."; web "…Get the app to add them as widgets and boop them whenever." With one pet it names it ("Snail wants a spot…", "as a widget").
- Order: text → tappable widget preview → small pet chips (sprite above name, names wrap to two lines, all chips the same height; only when 2–3 pets). No "Who goes on your home screen?" question.
- Sticky footer like step 1. App: "+ Add <pet> to home screen" (follows the selected chip), "Maybe later". Web: Android and iOS buttons side by side (`StoreButtons(fill: true)`), then "Continue on web". The APK install note appears under the chips only after tapping the Android button.
- Branch previews screenshot step 2 at 412px and with long names at 360px (`tools/bench/face_shots.mjs` → `ci/preview`).

## v0: Web

Everything in the app except widgets, working on desktop and mobile browsers.

Scope (built):
- Pixel loading screen in `web/index.html` while Flutter starts (hopping pets, rotating messages), then a short in-app loader.
- Onboarding: Pick your pets (max 3, filters, limit toast); picked pets say hello, un-picked pets say goodbye, the grid chatters. Step 2 is "Move them in" (see above): tappable widget preview, pet chips, Android and iOS buttons, "Continue on web". Shown once.
- Up to 3 adopted pets, each with its own page. Interactions:
  - tap to boop (move, particles, sound, tagged line)
  - 5 fast taps: pixel burst and reassemble
  - combos: a celebration every 10 rapid boops
  - hold to pet: hearts and purring, then a cheesy line
  - drag to pick up, release to toss: bounces off walls and floor, then walks back
  - hover lean on desktop
  - idle fidgets, falls asleep after 30 s, tap to wake
  - keyboard boop (Enter or Space)
- "They say" picker per pet: Random (default) + 12 categories: Sounds, Fortune cookie, Puns, Quotes, Pep talks, Gentle roasts, Hot takes, Cheesy lines, Fun facts, New words, This week in history, Riddles. Category tag on every bubble; two-tap riddles. (Now the Personality sheet, with Office memes and Rap verses added: see the Personality notes in the project plan.)
- Nickname. All pets with filters (Everyone, Mine, seasonal tab, habitats) and "Wake everyone" (each pet does its signature move, particles, sound and a speech bubble, 110 ms apart). Non-adopted pets open in a page that slides in from the right; swipe right to go back. "Adopt <pet>" (asks who goes back when you already have 3).
- Settings: pixel-style switches for sound and haptics (in the Android app: the Sound & feel grid, see v1), change my pets, get the app, About (about the app, about the developer with links, free and open source, credits), start over, version footer.
- Licences (PR #3, #4): the Pixbits MIT licence and both font OFL texts ship as assets and are registered with Flutter's LicenseRegistry; Settings → Credits has an "Open-source licences" row that opens Flutter's licence page.
- **Header on every page: "Get the app" with Android and iOS buttons.** iOS opens the App Store (live since 30 Dec 2026); links are in `StoreLinks` in `lib/core/config.dart`.
- Layouts: below 1200px, a bottom nav (content capped at 720px); from 1200px, a side rail, the full header with both store buttons, a two-column pet page. Sheets become centred dialogs from 900px.

Web differences from the app design:
- No "Add to home screen" on pet pages (nothing there on web).
- Sound starts on the first tap (browsers block audio until then).
- Reduced motion follows the browser setting.
- Everything is saved in the browser; "Start over" in Settings clears it.

Remaining v0 work:
1. Test on Chrome, Safari (desktop + iOS), Firefox and Android Chrome: gestures (tap vs hold vs drag, swipe back), audio latency, pixel sharpness on high-DPI screens, first-load time on a slow connection.
2. Fact-check fun facts and "This week in history" entries (including the ~180 facts and ~270 dates added on 13 Dec).
3. Optional: a custom domain for the site.

## v1: Android app + Wide widget

**How it's built (13 Dec 2026):**
- No `home_widget` package: a small `quippets/widget` method channel (`lib/core/widget_bridge.dart` ↔ `MainActivity.kt`) with put/get, refresh, pin, list widgets, take widget boops, links, and the system save/open screens for backups.
- `lib/core/widget_sync.dart` runs on start, resume, pause and state changes: merges widget boops, writes `state`, and tops up `queue.<pet>.<category>` to 200 lines for every adopted pet and every widget's own category (raised from 20 on 14 Dec, so the widget rarely runs dry between app opens; it falls back to the pet's own sounds when it does). The widget never refreshes a queue itself: only the app does, when it opens, comes back, goes to the background, a setting changes, or Customise is saved.
  - Each pet + "They say" choice has its own queue, so **changing the widget's pet or what it says starts a fresh list** (built on the next sync, which runs right after Customise is saved or the setting changes in the app).
  - A queue is thrown away and rebuilt when what's baked into its lines changes: the pet's nickname (roasts and fortunes use it) or, for a pet with This week in history picked, the day (`qsig.<pet>.<category>` holds the signature). Small pools (a pet's sounds, this week's history) go round again in a new order once every line has shown, like in the app, never the same line twice in a row.
  - Queues no longer used (pet swapped out, "They say" changed) are deleted; `queues` lists the live ones. Random queues hold no This week in history, and no queue holds a line with `{boops}` or `{total}` in it: both would be out of date by the time the widget says them (25 Dec 2026).
- Kotlin (`android/app/src/main/kotlin/com/anuragk/quippets/`): `WideWidgetProvider` (taps, frames, lines, links, empty and swapped-out states), `WidgetRenderer` (draws the whole widget as one bitmap: scene, sprite, particles, bubble, icons; Pixelify + Quippets Digits fonts from the Flutter assets), `Scene` (still port of the app's habitat scenes, day/night), `PetData` (reads the pet JSON from flutter_assets), `WidgetStore` (shared prefs), `WidgetSound` (SoundPool + haptics), `PhoneQuiet` (ringer mode, Do Not Disturb, touch feedback), `WidgetConfigureActivity` (long-press "Customise").
- Boop = frames A (squash) → B (jump) → C (land) → idle over ~0.5 s with the pet's particles and sound; 5 taps in 1.7 s = pixel burst. The last line stays until the next tap (matches the app). Riddles: "riddle · tap to answer", next tap shows the answer. Queue empty → the pet's own sounds.
- One icon on the widget (14 Dec 2026): the arrow opens `quippets://pet/<id>` and the pet keeps saying the widget's line. No sliders icon.
- Customise only picks who lives on the widget (what a pet says is set on its page; sound and haptics in Settings). It's a sheet in the app (`quippets://customise/<id>`), opened from Android's long-press "Customise" (`widgetFeatures="reconfigurable|configuration_optional"`, Android 12+; older launchers open it when the widget is added) and from the "pet moved out" state.
- Settings → Sound & feel (Android app): a grid of pixel checkboxes, rows Sound and Haptics, columns App and Widgets (all on by default; older saves copy the old switch into both columns). The web and iOS keep two plain switches.
- Phone quiet modes (app and widget): sounds play at the media volume as game audio without taking audio focus, so music keeps playing; they're muted on Vibrate, Silent and Do Not Disturb. Haptics are off on Silent and when the phone's touch feedback is off; on Android 13+ the widget's buzz is touch feedback, so it follows the vibration strength setting. iOS: the ambient audio category follows the silent switch.
- Widget picker preview: `res/drawable/widget_preview.png`. App icon from the cat sprite (adaptive + monochrome).
- Debug builds include `WidgetGalleryActivity` for CI screenshots.

Still to check on real phones: widget haptics from the background (Android may ignore a buzz from an app that isn't open), long-press Customise on OnePlus/Samsung launchers, tap latency after the app process has died, launchers dropping the quick frame updates, sound volume, OnePlus/Samsung launchers' rounded corners and resizing.

Scope:
- The v0 codebase built for Android.
- Onboarding step 2 is "Move them in" with "Add <pet> to home screen" (adds a Wide widget); see the step 2 section above.
- Pet pages get "Add to home screen" (hidden once the widget is added); Settings gets "Add a widget". The header download buttons are hidden in the app.
- **Wide widget only (4×2):** tap the pet to boop (frames A→B→C, tagged bubble, sound, five-tap burst), one arrow icon to open the pet's page; long-press → Customise picks the pet. Empty and "pet swapped out" states.

Design changes for v1 (widgets are Wide only):
- Widget sheet: hide the size row (no Solo/Trio). "Trio locked" state not needed.
- Customise: the Wide version only.

Milestones:
1. Android build: storage shared with the widget (home_widget bridge), native sound playback, haptics, deep links.
2. Asset export for widget frames and sounds.
3. Android Wide widget: layout, tap handling + frames + SoundPool, bubble timeout, five-tap, open deep link, customise (long-press configure activity), pin from the app, empty / swapped-out states, line queue.
4. TalkBack pass, test on real launchers (OnePlus, Pixel, Samsung).
5. Play Store release. Fill in the Android store link for the web.

### Android signing (13 Dec 2026)

- For now the GitHub APK stays signed with a throwaway CI debug key, so each new APK has to replace the old one by uninstalling first (pets reset). Anurag will uninstall it and move to the Play build.
- CI is ready for a real key: add repository secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD` and `ANDROID_KEY_ALIAS`, and it signs release builds with it (`android/key.properties`, git-ignored). Version code = the workflow's run number.
- Signing is set up together with the Play Console listing:
  - Simplest: accept Play App Signing's Google-generated app signing key and create only an *upload key* for CI. Google can reset a lost upload key. Stop publishing the GitHub APK then (or accept that it can't update a Play install).
  - Only if APK and Play installs must update each other: make one app signing key, upload it to Play with the PEPK tool before the first upload to any track, and use a separate upload key for Play.
  - CI then builds an app bundle (`flutter build appbundle`) signed with the upload key.

## v2: iOS

Scope:
- Same Flutter app on iOS.
- iOS Wide widget: tap via App Intent (iOS 17+) switches to the reaction pose + next tagged line with a SwiftUI transition. No sound or frame sequence on iOS.
- Open = deep link. Customise = iOS "Edit widget" (App Intent configuration) as the main path; no customise icon on the widget (same as Android).
- Shared data via App Group.
- App Store release; fill in the iOS store link for the web.

Needs: a Mac with Xcode, a paid Apple developer account, an iPhone for testing.

## v3: Solo and Trio widgets

- Solo (2×2): sprite 64, one-line sound bubble without a tag, both icons.
- Trio (4×2): your 3 pets in nav order, each cell boops on its own, open icon goes to the last-tapped pet, each pet says what's set on its page (no customise).
- Both platforms. Bring back the size row in the widget sheet and the "Trio locked" state (under 3 pets).

## Facial expressions (merged to main 14 Dec 2026)

- **Data:** `tools/petfaces.py` says where every pet's eyes and mouth are (cells to repaint, centre, glyph class), its cheeks, and which cells form a **head** that moves on its own (giraffe, duck, penguin, snowman, elf, gingerbread man, polar bear, seahorse, snake, squirrel, turtle, snail). `build_pets.py` writes it into each pet's JSON as `face` and the glyph table to `assets/pets/faces.json`. `tools/face_sheet.py` renders every pet × every mood to a PNG for checking.
- **Glyphs** are drawn at half a sprite pixel, so 1-pixel eyes can still squint, sparkle and cry. Eye classes: dot (1×1), tall (1×2), sq (cat), alien, and white-eye classes for frog, owl and penguin. Mouths are generated per width; beaks only open.
- **20 moods:** blink, happy, joy, love, bliss, excited, surprised, scared, sad, bored, sleepy, asleep, dizzy, smug, grumpy, curious, wink, look left / right / up. Each also moves the head (`moodMotion` in `lib/stage/face.dart`); split heads stretch their neck, the turtle and snail pull theirs in. Signs beside the head (! ? heart, anger, sweat, …), dizzy stars, tears when sad, notes and sparks when happy.
- **When they show (pet stage):** a boop picks a mood from what the pet says (puns laugh or wink, roasts smirk, hot takes smirk or grump, cheesy lines heart-eyes, facts gasp, fortunes, words, history and riddles look curious, quotes bliss, answers laugh). Combos = excited. Petting = bliss, then love. Picked up = scared, then excited; flying = joy; hard landing or 5-tap burst = dizzy, sometimes then grumpy. Ignored 12 s = bored, 20 s = sad with tears, then sleep; a boop after that is startled, then overjoyed. Waking = sleepy, then blinks. At rest: blinks every 2–5 s, glances around, follows the pointer on desktop.
- Jellyfish, starfish and butterfly had no face in their icons; they get one on the pet page. Share cards show the pet's face too (`paintPetPose` and `shareMoodOf` in `lib/stage/pet_stage.dart`; `test/share_card_test.dart` renders a few, pushed to `ci/preview` as `share-*.png`). Grids and the Android widget still use the plain sprites.
- **Testing:** `?mood=<name>` holds a face. `test/face_test.dart` checks every pet × mood. `.github/workflows/preview.yml` runs on every branch except main: analyze, test, web build, and screenshots pushed to `ci/preview` (`shots/<branch>/`).
- Not yet: faces on the Pick screen, Wake everyone and the home-screen widget.

## Later

- Keep growing the copy (see "What pets say" for current counts).
- More pets and seasonal collections (e.g. Halloween, Diwali, Lunar New Year) using the collections system.

## Performance (13–14 Dec 2026)

**How to measure**
- Benchmark: `.github/workflows/perf.yml` (Actions tab, or `gh api -X POST repos/anuragk47/quippets/actions/workflows/perf.yml/dispatches -f ref=main -f 'inputs[label]=<name>'`; optional `inputs[url]` to test a URL variant). Headless Chrome as a 390×844 phone at 3× density, CPU slowed 4×, no GPU, sound on, 3 runs, medians. Results, screenshots (incl. one mid-boop) and a CPU profile land on the `ci/perf` branch. It's noisy (±30% between runs) and slower than a real phone; use it for big differences and A/B, not small ones.
- On a real phone: `?hud=1` shows a frame meter (fps, worst gap, late frames since reset; tap to reset) on the web and in the app (`lib/ui/frame_hud.dart`). Compare the "hitch" percentage, not fps.

**What's in place**
- Pet stage: repaints through a notifier; widgets rebuild only when the overlay (bubble, badge, sleep note) changes; a boop rebuilds only the boop counter (`boopTick`). Frame pacing: every vsync only while something reacts, 20 fps for gentle ambient motion, 10 fps for a still scene (each ticker frame makes Flutter redraw the whole page on the web).
- Drawing: still scene layers and pet sprites are cached. On the web they're drawn once into images (`lib/stage/raster.dart`), on Android as pictures. Repaint boundaries around the stage and Wake everyone effects. The slide-over pet page uses a hard shadow, not a blur.
- Web only: render density capped at 2× (`web/index.html`; ~55% fewer pixels on 3× phones, slightly softer). CanvasKit's multi-surface rasterizer (`web/flutter_bootstrap.js`) draws straight into the page canvas instead of drawing off-screen and copying each frame (~40% of CPU while booping). Sounds play through Web Audio (`lib/core/sfx_web.dart`), decoded once; audio elements stalled the main thread on every boop.
- Share draws its card only when Share is tapped ("Getting it ready…"), never in the background; the last card is kept. If the browser refuses its share sheet because drawing outlasted the tap (iPhones), a "Your picture is ready" sheet asks for one more tap.
- Android: widget sync writes only changed keys and redraws home-screen widgets only when their state changed; the widget reuses its scene bitmap across boop frames.
- Benchmark, start → now (14 Dec): booping 4.8 → ~12 fps, slowest frames 617 → ~100 ms; idle pet page 13 → ~40 fps; scrolling All pets ~24 → ~45 fps; Wake everyone 4 → ~15 fps. On a OnePlus 11 it no longer feels laggy.

**Tried and dropped**
- Capping the web at 60 fps on 90/120 Hz screens: on a OnePlus 11 (frame meter) drawing at up to 120 fps had a similar share of late frames, so no cap.
- Batching all particle and scene squares into one draw call: no difference on the benchmark or by eye on a phone.
- WebAssembly build (`--wasm`, skwasm): faster frames (booping 11 fps, scroll 36 at the time) but 28 s to the first screen on the benchmark vs 4 s. Worth retrying on newer Flutter, or with cross-origin isolation headers (needs hosting other than GitHub Pages, e.g. Cloudflare Pages).

**If more is needed later:** Flutter web redraws the whole page every frame, so the remaining options are fewer moving things on screen at once (e.g. lighter ambient scene effects on phones) or the WebAssembly build above.

## Risks to check early

- Flutter web: first load is heavier than a plain web page (a few MB). The pixel loader covers it; check on a slow mobile connection.
- Pixel sharpness: sprites are drawn as rectangles at whole-number scales, but check Safari and high-DPI screens.
- Browser audio: latency on mobile Safari.
- Gesture conflicts on phones: hold-to-pet vs drag vs page scroll vs swipe back on the pet page.
- Widget tap latency on Android after the process has died (cold start). Keep sounds small; warm SoundPool lazily.
- Launchers dropping rapid widget updates; fallback is frame B + bubble only.
- iOS widgets refreshing only when the system allows, which may leave line queues stale.

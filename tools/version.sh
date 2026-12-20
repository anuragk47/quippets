#!/usr/bin/env bash
# One version for Android, iOS and the web.
#
#   tools/version.sh               prints the version, e.g. "1.0.0 (build 214)"
#   tools/version.sh name          prints the version name, e.g. "1.0.0"
#   tools/version.sh number        prints the build number, e.g. "214"
#   tools/version.sh flags         prints "--build-name=1.0.0 --build-number=214"
#                                  for `flutter build ... $(tools/version.sh flags)`
#   tools/version.sh set 1.0.1     sets a new version name everywhere it's written
#   tools/version.sh check         fails if the places that hold the name disagree
#
# The version name lives in pubspec.yaml (`version: 1.0.0+1`; the +1 is ignored).
# lib/ui/settings_screen.dart repeats it for the Settings screen; `set` updates
# both and `check` (run by CI) makes sure they match.
#
# The build number is the number of commits on the current branch, so every
# platform, every CI run and a build on the Mac get the same number for the
# same commit, and it only goes up as main moves forward. It needs the full
# git history (CI checks out with fetch-depth: 0). Never rewrite main's
# history (force-push), or the number can go down and the stores reject it.
set -euo pipefail
cd "$(dirname "$0")/.."

PUBSPEC=pubspec.yaml
SETTINGS=lib/ui/settings_screen.dart

name() { grep -E '^version:' "$PUBSPEC" | sed -E 's/^version: *//; s/\+.*//'; }

number() {
  if [ "$(git rev-parse --is-shallow-repository)" = "true" ]; then
    echo "tools/version.sh: shallow clone; run 'git fetch --unshallow' first" >&2
    exit 1
  fi
  git rev-list --count HEAD
}

case "${1:-}" in
  "") n=$(number); echo "$(name) (build $n)" ;;
  name) name ;;
  number) number ;;
  flags) n=$(number); echo "--build-name=$(name) --build-number=$n" ;;
  set)
    new="${2:-}"
    if ! [[ "$new" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
      echo "Usage: tools/version.sh set 1.2.3" >&2; exit 1
    fi
    sed -i.bak -E "s/^version: .*/version: $new+1/" "$PUBSPEC" && rm -f "$PUBSPEC.bak"
    sed -i.bak -E "s/^const appVersion = '.*';/const appVersion = '$new';/" "$SETTINGS" && rm -f "$SETTINGS.bak"
    echo "Version set to $new in $PUBSPEC and $SETTINGS"
    ;;
  check)
    shown=$(grep -E "^const appVersion = '" "$SETTINGS" | sed -E "s/^const appVersion = '(.*)';/\1/")
    if [ "$shown" != "$(name)" ]; then
      echo "Version mismatch: pubspec.yaml says $(name), $SETTINGS says $shown. Run: tools/version.sh set $(name)" >&2
      exit 1
    fi
    echo "Version $(name) is the same everywhere"
    ;;
  *) echo "Unknown command: $1 (see the top of tools/version.sh)" >&2; exit 1 ;;
esac

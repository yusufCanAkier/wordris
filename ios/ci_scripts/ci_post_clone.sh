#!/bin/sh

# Xcode Cloud runs this after cloning the repository. It is the fallback to
# the Codemagic build (codemagic.yaml) and has not been run yet; see
# docs/ios.md. Codemagic does not use this file.

set -e

cd "$CI_PRIMARY_REPOSITORY_PATH"

BUNDLE_ID="$(sed -n 's/^WORDRIS_BUNDLE_ID *= *//p' ios/AppIdentity.xcconfig | tr -d '[:space:]')"
TEAM_ID="$(sed -n 's/^WORDRIS_TEAM_ID *= *//p' ios/AppIdentity.xcconfig | tr -d '[:space:]')"
case "$BUNDLE_ID" in
  "" | com.example.*)
    echo "HATA: ios/AppIdentity.xcconfig içindeki WORDRIS_BUNDLE_ID hâlâ yer tutucu ('$BUNDLE_ID')."
    exit 1
    ;;
esac
if [ -z "$TEAM_ID" ]; then
  echo "HATA: ios/AppIdentity.xcconfig içindeki WORDRIS_TEAM_ID boş; Xcode Cloud imzalama için takım kimliğini ister."
  exit 1
fi

# The real ad identifiers, when they are set as environment variables of the
# Xcode Cloud workflow; trial ads otherwise.
sh ios/ci_scripts/write_ad_identity.sh ios/AdIdentity.xcconfig

FLUTTER_VERSION="$(tr -d '[:space:]' < .flutter-version)"
git clone https://github.com/flutter/flutter.git --depth 1 --branch "$FLUTTER_VERSION" "$HOME/flutter"
export PATH="$PATH:$HOME/flutter/bin"

flutter precache --ios
flutter pub get

# Writes ios/Flutter/Generated.xcconfig, which the Xcode project includes.
flutter build ios --config-only --release --no-codesign \
  --build-number="${CI_BUILD_NUMBER:-1}" \
  --dart-define=WORDRIS_BUILD="ios-${CI_BUILD_NUMBER:-0}-$(git rev-parse --short=7 HEAD)"

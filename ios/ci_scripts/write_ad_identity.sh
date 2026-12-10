#!/bin/sh

# Puts the real ad identifiers into ios/AdIdentity.xcconfig for one build.
#
# The repository holds only Google's test identifiers. The cloud build
# (codemagic.yaml, and ci_post_clone.sh for Xcode Cloud) calls this before
# building; it reads the identifiers from three environment variables:
#
#   WORDRIS_ADMOB_APP_ID      ca-app-pub-<16 digits>~<10 digits>
#   WORDRIS_AD_REWARDED       ca-app-pub-<16 digits>/<10 digits>
#   WORDRIS_AD_INTERSTITIAL   ca-app-pub-<16 digits>/<10 digits>
#
# With none of them set the file is left alone and the build shows trial
# ads. With only some, or with one that is malformed, the build stops: a
# wrong app identifier makes the app quit as it starts. Whatever the file
# holds in the end is checked once more, since that is what Xcode builds
# with. The values are never printed.
#
# Usage: write_ad_identity.sh [path to AdIdentity.xcconfig]

set -e

FILE="${1:-ios/AdIdentity.xcconfig}"
# A value pasted with a space or a line end around it is still the value;
# anything else that is not an identifier is refused below.
APP="$(printf '%s' "${WORDRIS_ADMOB_APP_ID:-}" | tr -d '[:space:]')"
REWARDED="$(printf '%s' "${WORDRIS_AD_REWARDED:-}" | tr -d '[:space:]')"
INTERSTITIAL="$(printf '%s' "${WORDRIS_AD_INTERSTITIAL:-}" | tr -d '[:space:]')"

fail() {
  echo "HATA: $1"
  echo "Değerler Codemagic'te uygulamanın Environment variables sekmesinde, 'wordris_ios' grubunda durur (docs/ios.md, Reklamlar)."
  exit 1
}

# Reads one identifier out of an xcconfig file. Two definitions of the same
# name, or none, give something that is not an identifier.
value() {
  sed -n "s/^[[:space:]]*$2[[:space:]]*=[[:space:]]*//p" "$1" | tr -d '[:space:]'
}

# Stops the build unless the file at $1 holds three well-formed identifiers
# of one AdMob account.
check_file() {
  FILE_APP="$(value "$1" WORDRIS_ADMOB_APP_ID)"
  FILE_REWARDED="$(value "$1" WORDRIS_AD_REWARDED)"
  FILE_INTERSTITIAL="$(value "$1" WORDRIS_AD_INTERSTITIAL)"
  printf '%s' "$FILE_APP" | grep -Eq '^ca-app-pub-[0-9]{16}~[0-9]{10}$' ||
    fail "$2 içindeki WORDRIS_ADMOB_APP_ID bir AdMob uygulama kimliğine benzemiyor (ca-app-pub-<16 rakam>~<10 rakam>); böyle bir derleme açılışta kapanır."
  printf '%s' "$FILE_REWARDED" | grep -Eq '^ca-app-pub-[0-9]{16}/[0-9]{10}$' ||
    fail "$2 içindeki WORDRIS_AD_REWARDED bir reklam birimi kimliğine benzemiyor (ca-app-pub-<16 rakam>/<10 rakam>)."
  printf '%s' "$FILE_INTERSTITIAL" | grep -Eq '^ca-app-pub-[0-9]{16}/[0-9]{10}$' ||
    fail "$2 içindeki WORDRIS_AD_INTERSTITIAL bir reklam birimi kimliğine benzemiyor (ca-app-pub-<16 rakam>/<10 rakam>)."
  FILE_PUBLISHER="${FILE_APP%%~*}"
  if [ "${FILE_REWARDED%%/*}" != "$FILE_PUBLISHER" ] || [ "${FILE_INTERSTITIAL%%/*}" != "$FILE_PUBLISHER" ]; then
    fail "$2 içindeki üç kimlik aynı AdMob hesabına ait değil (ca-app-pub-... bölümleri farklı)."
  fi
}

if [ -z "$APP$REWARDED$INTERSTITIAL" ]; then
  check_file "$FILE" "$FILE"
  echo "UYARI: gerçek reklam kimlikleri tanımlı değil."
  echo "Bu derleme Google'ın deneme reklamlarını gösterir ve gelir getirmez; mağazaya gönderilmemeli (docs/ios.md, Reklamlar)."
  exit 0
fi

if [ -z "$APP" ] || [ -z "$REWARDED" ] || [ -z "$INTERSTITIAL" ]; then
  fail "reklam kimliklerinin üçü birlikte tanımlanmalı: WORDRIS_ADMOB_APP_ID, WORDRIS_AD_REWARDED, WORDRIS_AD_INTERSTITIAL."
fi

printf '%s' "$APP" | grep -Eq '^ca-app-pub-[0-9]{16}~[0-9]{10}$' ||
  fail "WORDRIS_ADMOB_APP_ID bir AdMob uygulama kimliğine benzemiyor (ca-app-pub-<16 rakam>~<10 rakam>)."
printf '%s' "$REWARDED" | grep -Eq '^ca-app-pub-[0-9]{16}/[0-9]{10}$' ||
  fail "WORDRIS_AD_REWARDED bir reklam birimi kimliğine benzemiyor (ca-app-pub-<16 rakam>/<10 rakam>)."
printf '%s' "$INTERSTITIAL" | grep -Eq '^ca-app-pub-[0-9]{16}/[0-9]{10}$' ||
  fail "WORDRIS_AD_INTERSTITIAL bir reklam birimi kimliğine benzemiyor (ca-app-pub-<16 rakam>/<10 rakam>)."

PUBLISHER="${APP%%~*}"
if [ "${REWARDED%%/*}" != "$PUBLISHER" ] || [ "${INTERSTITIAL%%/*}" != "$PUBLISHER" ]; then
  fail "üç kimlik aynı AdMob hesabına ait değil (ca-app-pub-... bölümleri farklı)."
fi
if [ "$REWARDED" = "$INTERSTITIAL" ]; then
  fail "WORDRIS_AD_REWARDED ile WORDRIS_AD_INTERSTITIAL aynı; iki ayrı reklam birimi olmalı."
fi

# Written beside the file and moved over it only once it has been read back
# and found whole, so a failed run leaves the file as it was.
NEW="$FILE.new"
trap 'rm -f "$NEW"' EXIT
{
  echo "// Written by ios/ci_scripts/write_ad_identity.sh for this build."
  echo "WORDRIS_ADMOB_APP_ID = $APP"
  echo "WORDRIS_AD_REWARDED = $REWARDED"
  echo "WORDRIS_AD_INTERSTITIAL = $INTERSTITIAL"
} > "$NEW"
check_file "$NEW" "$FILE"
mv "$NEW" "$FILE"

if [ "$PUBLISHER" = "ca-app-pub-3940256099942544" ]; then
  echo "UYARI: tanımlı kimlikler Google'ın deneme kimlikleri; bu derleme gelir getirmez."
else
  echo "Reklam kimlikleri bu derleme için yazıldı."
fi

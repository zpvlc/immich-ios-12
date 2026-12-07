#!/bin/bash
# Builds libwebp (decoder) for arm64 / iOS 12.
# Needed because the Immich server returns WebP (VP8X) thumbnails and iOS 12
# cannot decode WebP with ImageIO.
set -e
cd "$(dirname "$0")/.."
SDK="${IOS_SDK:-$PWD/third_party/theos-sdks/iPhoneOS12.4.sdk}"
SRC=third_party/libwebp-src
OUT=third_party/libwebp-ios
VER=1.4.0

if [ ! -d "$SDK" ]; then
  echo "iOS SDK not found at $SDK (run scripts/fetch_sdk.sh or set IOS_SDK)" >&2
  exit 1
fi

if [ ! -d "$SRC" ]; then
  mkdir -p third_party
  curl -L -o third_party/libwebp.tar.gz "https://github.com/webmproject/libwebp/archive/refs/tags/v$VER.tar.gz"
  mkdir -p "$SRC"
  tar xzf third_party/libwebp.tar.gz -C "$SRC" --strip-components=1
fi

rm -rf "$OUT"; mkdir -p "$OUT/obj"
for f in src/dec/*.c src/dsp/*.c src/utils/*.c; do
  o="$OUT/obj/$(echo "$f" | tr '/' '_' | sed 's/\.c$/.o/')"
  clang -target arm64-apple-ios12.0 -isysroot "$SDK" -O2 -I"$SRC" -I"$SRC/src" -c "$SRC/$f" -o "$o"
done
llvm-ar rcs "$OUT/libwebp.a" "$OUT"/obj/*.o
echo "libwebp ready at $OUT/libwebp.a"

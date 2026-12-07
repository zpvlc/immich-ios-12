#!/bin/bash
# Builds an unsigned (ad-hoc signed) IPA for arm64 / iOS 12.
set -e
cd "$(dirname "$0")"

SDK="${IOS_SDK:-$PWD/third_party/theos-sdks/iPhoneOS12.4.sdk}"
LIBWEBP="${LIBWEBP_DIR:-$PWD/third_party/libwebp-ios}"
LIBWEBP_SRC="${LIBWEBP_SRC:-$PWD/third_party/libwebp-src}"
APP=Immich.app

if [ ! -d "$SDK" ]; then
  echo "iOS SDK not found at $SDK" >&2
  echo "Run scripts/fetch_sdk.sh or set IOS_SDK." >&2
  exit 1
fi
if [ ! -f "$LIBWEBP/libwebp.a" ]; then
  echo "libwebp not found at $LIBWEBP/libwebp.a" >&2
  echo "Run scripts/build_libwebp.sh or set LIBWEBP_DIR." >&2
  exit 1
fi

rm -rf build Immich.ipa
mkdir -p "build/$APP"

CFLAGS="-target arm64-apple-ios12.0 -isysroot $SDK -fobjc-arc -O2 -Wall -Wno-unused-parameter -I. -I$LIBWEBP_SRC/src"
for f in *.m; do
  clang $CFLAGS -c "$f" -o "build/${f%.m}.o"
done

ld64.lld -arch arm64 -platform_version ios 12.0 12.0 -syslibroot "$SDK" \
  -o "build/$APP/Immich" build/*.o \
  -framework UIKit -framework Foundation -framework CoreGraphics -framework Photos \
  -framework ImageIO -framework AVKit -framework AVFoundation -framework CoreMedia \
  -L "$LIBWEBP" -lwebp -lobjc -lSystem -adhoc_codesign

cp Info.plist "build/$APP/"
cp Assets/AppIcon60x60@2x.png Assets/AppIcon60x60@3x.png Assets/Launch-568h@2x.png "build/$APP/"
(cd build && zip -qry ../Immich.ipa "$APP")
echo "built: $(pwd)/Immich.ipa"

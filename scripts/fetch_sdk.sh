#!/bin/bash
# Downloads the iOS 12.4 SDK used by the build (from theos/sdks).
set -e
cd "$(dirname "$0")/.."
mkdir -p third_party
if [ -d third_party/theos-sdks/iPhoneOS12.4.sdk ]; then
  echo "SDK already present."
  exit 0
fi
git clone --depth 1 --filter=blob:none --sparse https://github.com/theos/sdks third_party/theos-sdks
(cd third_party/theos-sdks && git sparse-checkout set iPhoneOS12.4.sdk)
echo "SDK ready at third_party/theos-sdks/iPhoneOS12.4.sdk"

#!/bin/zsh
# Builds a Release app for local use, signed with a stable identity so that
# macOS keeps microphone, accessibility and input monitoring grants across rebuilds.
# Expects `./run.sh build` to have prepared libwhisper, autocorrect and libomp once.
set -euo pipefail

IDENTITY="${SIGN_IDENTITY:-OpenSuperWhisper Local}"
APP="build/Build/Products/Release/OpenSuperWhisper.app"

cd "$(dirname "$0")/.."

if ! security find-certificate -c "$IDENTITY" >/dev/null 2>&1; then
    echo "No code signing certificate named \"$IDENTITY\" in the keychain." >&2
    echo "Create one in Keychain Access > Certificate Assistant > Create a Certificate" >&2
    echo "(Identity Type: Self Signed Root, Certificate Type: Code Signing), or set SIGN_IDENTITY." >&2
    exit 1
fi

xcodebuild -scheme OpenSuperWhisper -configuration Release -jobs 8 -derivedDataPath build -quiet \
    -destination 'platform=macOS,arch=arm64' -skipPackagePluginValidation -skipMacroValidation \
    -clonedSourcePackagesDirPath SourcePackages \
    CODE_SIGNING_ALLOWED=NO CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO build

codesign --force --deep --sign "$IDENTITY" \
    --entitlements OpenSuperWhisper/OpenSuperWhisper.entitlements "$APP"
codesign --verify --deep "$APP"
codesign -dr - "$APP" 2>&1 | grep designated

echo "Built $APP"
echo "Install: osascript -e 'quit app \"OpenSuperWhisper\"'; ditto $APP /Applications/OpenSuperWhisper.app"

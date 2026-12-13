#!/usr/bin/env bash
# Linux counterpart of gopenpgp_build.sh: reproduces `gomobile bind -target ios` without Xcode.
# gobind generates the Objective-C/Go glue, cgo builds the c-archive with the Darwin SDK that
# xtool installed, and the xcframework is assembled by hand (static library inside a framework,
# exactly the layout gomobile emits for ios).
#
# Inputs (set by the flake): GOPENPGP_SRC, CC_APPLE (clang), LD64 (ld64.lld).
# Output: go/dist/Gopenpgp.xcframework (arm64 device only)
set -euo pipefail

: "${GOPENPGP_SRC:?}" "${CC_APPLE:?}" "${LD64:?}"
GOMOBILE_VERSION="v0.0.0-20261210021432-8278c22f72ca"
IOS_VERSION="13.0"
SDK_BUNDLE="${XTOOL_SDK_BUNDLE:-$HOME/.config/swiftpm/swift-sdks/darwin.artifactbundle}"
SDK="$SDK_BUNDLE/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk"
[ -d "$SDK" ] || { echo "iPhoneOS SDK not found at $SDK (run 'xtool sdk install' or set XTOOL_SDK_BUNDLE)" >&2; exit 1; }

ROOT="$(pwd)"
WORK="$ROOT/go/checkout/gopenpgp"
OUT="$ROOT/go/dist/Gopenpgp.xcframework"
FRAMEWORK="$ROOT/go/checkout/ios-arm64/Gopenpgp.framework"
PKGS=(crypto armor constants models subtle helper)

export GOPATH="$ROOT/go/gopath" GOFLAGS=-mod=mod GOTOOLCHAIN=local
rm -rf "$WORK" "$ROOT/go/checkout/ios-arm64" "$OUT"
mkdir -p "$WORK" "$FRAMEWORK/Headers" "$FRAMEWORK/Modules" "$ROOT/go/dist" "$ROOT/go/checkout/bin"
cp -r "$GOPENPGP_SRC"/. "$WORK"
chmod -R u+w "$WORK"

cat > "$ROOT/go/checkout/bin/cc" <<WRAP
#!/bin/sh
exec "$CC_APPLE" --ld-path="$LD64" -Wno-unused-command-line-argument "\$@"
WRAP
chmod +x "$ROOT/go/checkout/bin/cc"

cd "$WORK"
go get "golang.org/x/mobile@$GOMOBILE_VERSION"
go build -o "$ROOT/go/checkout/bin/gobind" golang.org/x/mobile/cmd/gobind

pkgpaths=()
for p in "${PKGS[@]}"; do pkgpaths+=("github.com/ProtonMail/gopenpgp/v2/$p"); done

GOOS=ios CGO_ENABLED=1 "$ROOT/go/checkout/bin/gobind" -lang=go,objc -outdir="$ROOT/go/checkout/gobind-out" \
  -tags=mobile,ios "${pkgpaths[@]}"

# The generated package has to live inside the module to resolve the gopenpgp imports.
cp -r "$ROOT/go/checkout/gobind-out/src/gobind" ./gobind

FLAGS="-target arm64-apple-ios$IOS_VERSION -isysroot $SDK -fobjc-arc"
GOOS=ios GOARCH=arm64 CGO_ENABLED=1 GOFLAGS="-mod=mod -tags=ios,mobile" CC="$ROOT/go/checkout/bin/cc" \
  CGO_CFLAGS="$FLAGS" CGO_LDFLAGS="$FLAGS" \
  go build -buildmode=c-archive -ldflags="-s -w" -o "$FRAMEWORK/Gopenpgp" ./gobind

rm -f "$FRAMEWORK/Gopenpgp.h"
cd "$ROOT"
H="$FRAMEWORK/Headers"
cp "$WORK/gobind/ref.h" "$H/"
umbrella="$H/Gopenpgp.h"
{
  echo "#ifndef __Gopenpgp_FRAMEWORK_H__"
  echo "#define __Gopenpgp_FRAMEWORK_H__"
} > "$umbrella"
headers=()
for base in Crypto Armor Constants Models Subtle Helper Universe; do
  cp "$WORK/gobind/$base.objc.h" "$H/"
  echo "#include \"$base.objc.h\"" >> "$umbrella"
  headers+=("$base.objc.h")
done
echo "#endif" >> "$umbrella"

{
  echo 'framework module "Gopenpgp" {'
  echo '    header "ref.h"'
  for h in "${headers[@]}"; do echo "    header \"$h\""; done
  echo '    header "Gopenpgp.h"'
  echo '    export *'
  echo '}'
} > "$FRAMEWORK/Modules/module.modulemap"

cat > "$FRAMEWORK/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>Gopenpgp</string>
  <key>CFBundleIdentifier</key><string>Gopenpgp</string>
  <key>MinimumOSVersion</key><string>100.0</string>
  <key>CFBundleShortVersionString</key><string>2.10.0</string>
  <key>CFBundleVersion</key><string>2.10.0</string>
  <key>CFBundlePackageType</key><string>FMWK</string>
</dict>
</plist>
PLIST

mkdir -p "$OUT/ios-arm64"
cp -r "$FRAMEWORK" "$OUT/ios-arm64/Gopenpgp.framework"
cat > "$OUT/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>AvailableLibraries</key>
  <array>
    <dict>
      <key>LibraryIdentifier</key><string>ios-arm64</string>
      <key>LibraryPath</key><string>Gopenpgp.framework</string>
      <key>SupportedArchitectures</key><array><string>arm64</string></array>
      <key>SupportedPlatform</key><string>ios</string>
    </dict>
  </array>
  <key>CFBundlePackageType</key><string>XFWK</string>
  <key>XCFrameworkFormatVersion</key><string>1.0</string>
</dict>
</plist>
PLIST
echo "Wrote $OUT"

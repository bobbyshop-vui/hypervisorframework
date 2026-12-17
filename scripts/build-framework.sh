#!/bin/bash
#
# build-framework.sh — assemble Hypervisor.framework from source without Xcode.
#
# The Xcode project (Hypervisor.xcodeproj) builds the same sources; this script
# exists so the framework can be produced and tested from a plain shell, and so
# the Linux/Darling build has a dependency-free path.
#
# Layout produced:
#   <out>/Hypervisor.framework/
#       Hypervisor              (Mach-O dylib, install name @rpath/...)
#       Headers/Hypervisor/*.h  (public headers)
#       Modules/module.modulemap
#       Info.plist
#       Versions/A/... symlinks (macOS framework versioning)
#
# Usage: scripts/build-framework.sh [output-dir]
#
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${1:-$ROOT/build}"
FW="$OUT/Hypervisor.framework"
NAME=Hypervisor
VERSION=1.0

FW_DIR="$ROOT/Hypervisor"          # the Xcode target folder
SRC_DIR="$FW_DIR"

CXXFLAGS_COMMON=(
    -std=gnu11
    -fPIC
    -fvisibility=hidden
    -Wall -Wextra -Wno-unused-parameter
    -I"$ROOT"
    -I"$SRC_DIR"
)

if [[ "$(uname -s)" == "Darwin" ]]; then
    # Only the macOS conformance backend is compiled here; the KVM backend is
    # #if-guarded to Linux and would need real <linux/kvm.h> to build.
    BACKENDS=("$SRC_DIR/hv_backend_macos.c")
    PLATFORM_FLAGS=(-mmacosx-version-min=11.0)
    LINK_FLAGS=(-dynamiclib -install_name "@rpath/$NAME.framework/Versions/A/$NAME")
else
    BACKENDS=("$SRC_DIR/hv_backend_linux.c")
    PLATFORM_FLAGS=()
    LINK_FLAGS=(-shared -Wl,-soname,lib$NAME.so)
fi

rm -rf "$FW"
mkdir -p "$FW/Versions/A/Headers/Hypervisor" "$FW/Versions/A/Modules" "$FW/Versions/A/Resources"

OBJDIR="$(mktemp -d)"
trap 'rm -rf "$OBJDIR"' EXIT

OBJS=()
for src in "$SRC_DIR/hv_core.c" "$SRC_DIR/hv_gic.c" "${BACKENDS[@]}"; do
    obj="$OBJDIR/$(basename "${src%.c}").o"
    echo "  CC   ${src#$ROOT/}"
    clang "${CXXFLAGS_COMMON[@]}" "${PLATFORM_FLAGS[@]}" -c "$src" -o "$obj"
    OBJS+=("$obj")
done

echo "  LD   $FW/Versions/A/$NAME"
clang "${OBJS[@]}" "${LINK_FLAGS[@]}" -o "$FW/Versions/A/$NAME"

# Public headers.
cp "$FW_DIR"/*.h "$FW/Versions/A/Headers/Hypervisor/"
rm -f "$FW/Versions/A/Headers/Hypervisor/hv_internal.h"

cat > "$FW/Versions/A/Modules/module.modulemap" <<EOF
framework module $NAME {
    umbrella header "Hypervisor.h"
    export *
    module * { export * }
}
EOF

cat > "$FW/Versions/A/Resources/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleExecutable</key><string>$NAME</string>
    <key>CFBundleIdentifier</key><string>com.bybycompany.$NAME</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>CFBundleName</key><string>$NAME</string>
    <key>CFBundlePackageType</key><string>FMWK</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>1</string>
</dict>
</plist>
EOF

# Framework versioning symlinks.
ln -sfn A            "$FW/Versions/Current"
ln -sfn "Versions/Current/$NAME"      "$FW/$NAME"
ln -sfn "Versions/Current/Headers"    "$FW/Headers"
ln -sfn "Versions/Current/Modules"    "$FW/Modules"
ln -sfn "Versions/Current/Resources"  "$FW/Resources"

echo "built: $FW"

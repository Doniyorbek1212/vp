#!/bin/sh
# Builds libwg-go.a for WireGuardKit. Run by the "WireGuardGoBridgeiOS" external
# build target (Xcode passes all build settings in the environment).
# Requires Go on the build Mac: `brew install go`.
set -eu

export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:/usr/local/go/bin"

action="${1:-}"
[ -z "$action" ] && action=build

# SwiftPM checks packages out to <DerivedData>/<Project>/SourcePackages.
# `flutter build ios` overrides BUILD_DIR, so also try OBJROOT and DerivedData.
find_bridge_dir() {
  for root in "${BUILD_DIR:-}" "${OBJROOT:-}" "${BUILD_ROOT:-}"; do
    [ -z "$root" ] && continue
    candidate="${root%Build/*}SourcePackages/checkouts/wireguard-apple/Sources/WireGuardKitGo"
    if [ -d "$candidate" ]; then
      echo "$candidate"
      return 0
    fi
  done
  ls -dt "$HOME"/Library/Developer/Xcode/DerivedData/Runner-*/SourcePackages/checkouts/wireguard-apple/Sources/WireGuardKitGo 2>/dev/null | head -n 1
}

bridge_dir="$(find_bridge_dir)"
if [ -z "$bridge_dir" ] || [ ! -d "$bridge_dir" ]; then
  echo "error: wireguard-apple checkout not found. Resolve Swift packages first (File > Packages > Resolve Package Versions)." >&2
  exit 1
fi

if ! command -v go >/dev/null 2>&1; then
  echo "error: Go toolchain not found. Install it with: brew install go" >&2
  exit 1
fi

echo "Building wireguard-go-bridge in $bridge_dir ($action)"
exec make -C "$bridge_dir" "$action"

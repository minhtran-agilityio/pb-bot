#!/bin/bash
# Install the pinned shellcheck release into <dir> (default: ./.tools/bin) and print that directory.
# CI and a contributor run the same version, so the shellcheck gate gives the same answer on every
# machine: shellcheck 0.9.0 and 0.11.0 disagree on this tree (SC2317 vs SC2329).
#
# Usage: bash scripts/install-shellcheck.sh [dir]
#        PATH="$(bash scripts/install-shellcheck.sh):$PATH"
# The version lives in scripts/shellcheck-version; check-shellcheck.sh compares against it.
set -eu
cd "$(dirname "$0")/.." || exit 1
VERSION=$(cat scripts/shellcheck-version)
DEST="${1:-.tools/bin}"

case "$(uname -s).$(uname -m)" in
  Linux.x86_64)   ARCH=linux.x86_64;   SUM=8c3be12b05d5c177a04c29e3c78ce89ac86f1595681cab149b65b97c4e227198 ;;
  Linux.aarch64)  ARCH=linux.aarch64;  SUM=12b331c1d2db6b9eb13cfca64306b1b157a86eb69db83023e261eaa7e7c14588 ;;
  Darwin.x86_64)  ARCH=darwin.x86_64;  SUM=3c89db4edcab7cf1c27bff178882e0f6f27f7afdf54e859fa041fca10febe4c6 ;;
  Darwin.arm64)   ARCH=darwin.aarch64; SUM=56affdd8de5527894dca6dc3d7e0a99a873b0f004d7aabc30ae407d3f48b0a79 ;;
  *) echo "install-shellcheck: no pinned build for $(uname -s) $(uname -m)" >&2; exit 1 ;;
esac
[ "$VERSION" = v0.11.0 ] || { echo "install-shellcheck: checksums are for v0.11.0; update them with the version" >&2; exit 1; }

mkdir -p "$DEST"
if [ -x "$DEST/shellcheck" ] && "$DEST/shellcheck" --version | grep -qx "version: ${VERSION#v}"; then
  cd "$DEST" && pwd; exit 0
fi
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
TAR="shellcheck-$VERSION.$ARCH.tar.xz"
curl -fsSL -o "$TMP/$TAR" "https://github.com/koalaman/shellcheck/releases/download/$VERSION/$TAR"
if command -v sha256sum >/dev/null 2>&1; then GOT=$(sha256sum "$TMP/$TAR"); else GOT=$(shasum -a 256 "$TMP/$TAR"); fi
[ "${GOT%% *}" = "$SUM" ] || { echo "install-shellcheck: checksum mismatch for $TAR" >&2; exit 1; }
tar -xJf "$TMP/$TAR" -C "$TMP"
cp "$TMP/shellcheck-$VERSION/shellcheck" "$DEST/shellcheck"
chmod +x "$DEST/shellcheck"
cd "$DEST" && pwd

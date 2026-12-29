#!/bin/sh
# platform: host-agnostic -- shipyard's stage_standalone.sh and check-standalone-archive.sh run on any host
#   usage: build-standalone.sh VERSION OUT-DIR
#          Builds OUT-DIR/junie-VERSION-macos-x86_64.tar.gz and prints its path.
set -eu
U="usage: build-standalone.sh VERSION OUT-DIR"
[ $# -eq 2 ] || { echo "$U" >&2; exit 2; }
V=$1
OUTDIR=$2
REPO=$(cd "$(dirname "$0")/.." && pwd)
# spec: shipyard scripts/source-date-epoch.sh -- the archive's mtime is this repo's commit time
export MAVERICKS_ROOT="${MAVERICKS_ROOT:-$REPO}"
die() { echo "build-standalone: $*" >&2; exit 1; }
. "$REPO/build/msc.sh"

work=$(mktemp -d "${TMPDIR:-/tmp}/junie-standalone.XXXXXX")
trap 'rm -rf "$work"' EXIT
ROOT=$work/root
T=$ROOT/usr/local/mavergreen/junie
install -d "$T" "$T/share/junie" "$T/share/doc/junie"

if command -v git >/dev/null 2>&1 && git -C "$REPO" rev-parse --git-dir >/dev/null 2>&1 && [ -n "$(git -C "$REPO" log -n 1 --format=%H 2>/dev/null || :)" ]; then
  if [ -n "$(git -C "$REPO" status --porcelain -- tree)" ]; then
    echo "build-standalone: tree/ has uncommitted changes, which this archive leaves out (it stages tree/ as committed at HEAD)" >&2
  fi
  git -C "$REPO" archive -o "$work/tree.tar" HEAD tree
  tar -xf "$work/tree.tar" -C "$work"
  rm -f "$work/tree.tar"
  cp -Rp "$work/tree/." "$T/"
  rm -rf "$work/tree"
else
  echo "build-standalone: no committed git tree; staging tree/ as it is on disk" >&2
  cp -Rp "$REPO/tree/." "$T/"
fi
chmod 755 "$T/bin/junie" "$T/share/purser/providers/junie"
# spec: shipyard scripts/derive_pkg_tree.sh -- the uninstall hook names the install location; only the pkg carries it
rm -rf "$T/libexec/mavergreen"

install -d "$T/libexec/junie" "$T/share/junie"
if [ -n "${JUNIE_DRYDOCK_BINARY:-}" ]; then
  [ -x "$JUNIE_DRYDOCK_BINARY" ] || die "JUNIE_DRYDOCK_BINARY ($JUNIE_DRYDOCK_BINARY) is not executable"
  cp "$JUNIE_DRYDOCK_BINARY" "$T/libexec/junie/drydock-macho-rewrite"
  chmod 755 "$T/libexec/junie/drydock-macho-rewrite"
else
  sh "$SHIPYARD_SCRIPTS/fetch_product_tar.sh" --platform macos-universal --thin x86_64 drydock \
    "$(tr -d '[:space:]' < "$REPO/components/drydock/version")" "$work/drydock" >&2
  cp "$work/drydock/bin/drydock-macho-rewrite" "$T/libexec/junie/drydock-macho-rewrite"
  chmod 755 "$T/libexec/junie/drydock-macho-rewrite"
fi
install -m 0644 "$REPO/packaging/mermaid-ascii.recipe.in" "$T/share/junie/mermaid-ascii.recipe"
install -m 0644 "$REPO/LICENSE" "$REPO/README.md" "$T/share/doc/junie/"

find "$ROOT" -name '._*' -delete
# platform: modern macOS tags files with com.apple.provenance, which 10.9's bsdtar flags as malformed pax attributes
if command -v xattr >/dev/null 2>&1; then
  xattr -cr "$T" 2>/dev/null || :
fi

mkdir -p "$OUTDIR"
OUT=$OUTDIR/junie-$V-macos-x86_64.tar.gz
sh "$SHIPYARD_SCRIPTS/stage_standalone.sh" "$ROOT" junie "$V" x86_64 "$OUT" >&2

{
  printf '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0">\n<dict>\n'
  printf '  <key>product</key>\n  <string>junie</string>\n  <key>requires</key>\n  <array>\n'
  while read -r short _url min || [ -n "$short" ]; do
    [ -n "$short" ] || continue
    _esc="$(printf '%s' "$short${min:+>=$min}" | sed 's/>/\&gt;/g')"
    printf '    <string>%s</string>\n' "$_esc"
  done < "$T/share/junie/requires"
  printf '  </array>\n</dict>\n</plist>\n'
} > "$work/mavergreen.plist"
sh "$SHIPYARD_SCRIPTS/check-standalone-archive.sh" --repo "$REPO" --plist "$work/mavergreen.plist" "$OUT" >&2 \
  || { rm -f "$OUT"; die "check-standalone-archive.sh refused $OUT"; }

echo "$OUT"

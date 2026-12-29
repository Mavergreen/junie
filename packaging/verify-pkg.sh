#!/bin/sh
# platform: host-agnostic
#   usage: verify-pkg.sh PKG
#          Fails, naming the first problem, unless PKG's dev.mavergreen.junie payload holds the launcher,
#          its modules, pre-uninstall, the manifest, LICENSE, README.md, junie's updater, and share/junie
#          holds exactly requires (with no deps/).
set -eu
[ $# -eq 1 ] || { echo "usage: verify-pkg.sh PKG" >&2; exit 2; }
pkg="$1"
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(dirname "$HERE")"
[ -f "$pkg" ] || { echo "verify-pkg: no such package: $pkg" >&2; exit 1; }
. "$REPO/build/msc.sh"
app="$(sh "$SHIPYARD_SCRIPTS/product-name.sh" updater-app junie)" || { echo "verify-pkg: junie has no updater in shipyard's scripts/product-names" >&2; exit 1; }
work="$(mktemp -d "${TMPDIR:-/tmp}/verify-pkg.XXXXXX")"
trap 'rm -rf "$work"' EXIT
root="$work/root"
mkdir "$root"
err="$(sh "$SHIPYARD_SCRIPTS/pkg_read.sh" payload "$pkg" dev.mavergreen.junie "$root" 2>&1)" || { echo "verify-pkg: $err" >&2; exit 1; }
t="$root/usr/local/mavergreen/junie"
need() { [ -e "$1" ] || { echo "verify-pkg: payload lacks ${1#"$root"/}" >&2; exit 1; }; }
needx() { need "$1"; [ -x "$1" ] || { echo "verify-pkg: ${1#"$root"/} is not executable" >&2; exit 1; }; }
needx "$t/bin/junie"
needx "$t/libexec/junie/drydock-macho-rewrite"
needx "$t/share/purser/providers/junie"
for m in lib fetch select env; do need "$t/libexec/junie/$m.sh"; done
need "$t/libexec/mavergreen/pre-uninstall"
need "$t/mavergreen.plist"
for f in requires mermaid-ascii.recipe junie-env.sh mcp/computer-use-macosx.json; do need "$t/share/junie/$f"; done
for f in LICENSE README.md; do need "$t/share/doc/junie/$f"; done
need "$root/$app"
[ ! -e "$t/deps" ] || { echo "verify-pkg: payload carries ${t#"$root"/}/deps" >&2; exit 1; }
for f in $(ls -A "$t/share/junie"); do
  case "$f" in
    requires|mermaid-ascii.recipe|junie-env.sh|mcp) ;;
    *) echo "verify-pkg: share/junie holds unexpected file: $f" >&2; exit 1 ;;
  esac
done
echo "verified $pkg"

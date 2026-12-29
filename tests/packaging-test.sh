#!/bin/sh
# platform: host-agnostic
set -eu
. "$(dirname "$0")/lib/harness.sh"
# platform: 10.9 without the Command Line Tools (the on-mavericks guest) has only a stub git
git --version >/dev/null 2>&1 || { echo "packaging-test: no working git here; the fixture repo needs one" >&2; exit 77; }
h_setup

out="$H/dist"
R="$H/repo"
mkdir -p "$out" "$R/build" "$R/components"
cp -R "$H_REPO/packaging" "$H_REPO/tree" "$H_REPO/components" "$R/"
cp "$H_REPO/build/msc.sh" "$R/build/"
cp "$H_REPO/INGREDIENTS.md" "$H_REPO/LICENSE" "$H_REPO/README.md" "$R/"
git -C "$R" init -q
git -C "$R" add -A
git -C "$R" -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false -c core.hooksPath=/dev/null commit -qm fixture

printf '#!/bin/sh\nexit 0\n' > "$H/stub-drydock"
chmod 755 "$H/stub-drydock"
JUNIE_DRYDOCK_BINARY="$H/stub-drydock"
SOURCE_DATE_EPOCH=1767000000
export JUNIE_DRYDOCK_BINARY SOURCE_DATE_EPOCH
sa="$(sh "$R/packaging/build-standalone.sh" 20261229.1 "$out" 2>/dev/null)"
[ -f "$sa" ] || h_fail "build-standalone.sh did not create $sa"

list="$(tar -tzf "$sa")"
h_assert_contains "$list" "junie-20261229.1/bin/junie" "archive contains launcher"
h_assert_contains "$list" "junie-20261229.1/libexec/junie/drydock-macho-rewrite" "archive contains drydock"
h_assert_contains "$list" "junie-20261229.1/libexec/junie/lib.sh" "archive contains lib.sh"
h_assert_contains "$list" "junie-20261229.1/libexec/junie/fetch.sh" "archive contains fetch.sh"
h_assert_contains "$list" "junie-20261229.1/libexec/junie/select.sh" "archive contains select.sh"
h_assert_contains "$list" "junie-20261229.1/libexec/junie/env.sh" "archive contains env.sh"
h_assert_contains "$list" "junie-20261229.1/share/junie/requires" "archive contains requires"
h_assert_contains "$list" "junie-20261229.1/share/junie/mermaid-ascii.recipe" "archive contains mermaid-ascii recipe"
h_assert_contains "$list" "junie-20261229.1/share/junie/junie-env.sh" "archive contains junie-env.sh"
h_assert_contains "$list" "junie-20261229.1/share/junie/mcp/computer-use-macosx.json" "archive contains computer-use-macosx mcp config"
h_assert_contains "$list" "junie-20261229.1/share/purser/providers/junie" "archive contains Purser provider"
prov_mode="$(tar -tvzf "$sa" junie-20261229.1/share/purser/providers/junie | awk '{print $1}')"
h_assert_contains "$prov_mode" "rwxr-xr-x" "Purser provider is executable in archive"
h_assert_contains "$list" "junie-20261229.1/share/doc/junie/LICENSE" "archive contains LICENSE"
h_assert_contains "$list" "junie-20261229.1/share/doc/junie/README.md" "archive contains README.md"
h_assert_not_contains "$list" "libexec/mavergreen" "archive excludes pkg-only pre-uninstall"
h_assert_not_contains "$list" "deps/" "archive carries no deps/"
h_assert_not_contains "$list" "/._" "archive carries no AppleDouble files"

req="$(tar -xzOf "$sa" junie-20261229.1/share/junie/requires)"
h_assert_contains "$req" "recaulk https://github.com/Mavergreen/recaulk/releases/latest" "requires names recaulk"
h_assert_contains "$req" "jdk25 https://github.com/Mavergreen/jdk-25/releases/latest" "requires names jdk25"
h_assert_contains "$req" "computer-use-macosx https://github.com/Mavergreen/computer-use-macosx/releases/latest" "requires names computer-use-macosx"
h_assert_contains "$req" "agent-command-shims>=20261214.2 https://github.com/Mavergreen/agent-command-shims/releases/latest" "requires names agent-command-shims"

h_done

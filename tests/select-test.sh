#!/bin/sh
# platform: host-agnostic
set -eu
. "$(dirname "$0")/lib/harness.sh"
h_setup
. "$H_REPO/tree/libexec/junie/lib.sh"
. "$H_REPO/tree/libexec/junie/select.sh"

mkdir -p "$H/mg/junie/bin"
printf '#!/bin/sh\n' > "$H/mg/junie/bin/junie"
ju_init "$H/mg/junie/bin/junie"
mkdir -p "$JU_VERSIONS"

ju_latest() { printf '%s\n' "4327.12"; }
ju_fetch() { printf 'fetched-%s\n' "$1" > "$JU_VERSIONS/$1.jar"; }

h_assert_eq "$(ju_choose)" "4327.12" "fetches latest when empty"
h_assert_eq "$(cat "$JU_STATE/current")" "4327.12" "persists current"

printf 'old\n' > "$JU_VERSIONS/4327.2.jar"
printf '4327.2\n' > "$JU_STATE/current"
h_assert_eq "$(ju_choose)" "4327.2" "honours saved current"

rm -f "$JU_STATE/current"
h_assert_eq "$(ju_choose)" "4327.12" "falls back to newest installed"

JUNIE_VERSION="4327.15"
export JUNIE_VERSION
h_assert_eq "$(ju_choose)" "4327.15" "JUNIE_VERSION overrides and fetches"
h_assert_eq "$(cat "$JU_VERSIONS/4327.15.jar")" "fetched-4327.15" "fetched requested version"

JUNIE_VERSION="../bad"
if (ju_choose) >/dev/null 2>&1; then
  h_fail "invalid JUNIE_VERSION must fail"
fi
unset JUNIE_VERSION

ju_latest() { printf '%s\n' "4327.20"; }
out="$(ju_update 2>&1)"
h_assert_contains "$out" "Junie updated to 4327.20" "ju_update installs latest"
h_assert_eq "$(cat "$JU_STATE/current")" "4327.20" "ju_update moves current"
h_assert_eq "$(cat "$JU_VERSIONS/4327.20.jar")" "fetched-4327.20" "ju_update fetched latest"
out="$(ju_update 2>&1)"
h_assert_contains "$out" "already installed and patched" "ju_update is idempotent"

h_done

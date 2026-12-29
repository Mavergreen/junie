#!/bin/sh
# platform: host-agnostic
set -eu
. "$(dirname "$0")/lib/harness.sh"
h_setup
R="$H_REPO/README.md"

section() { sed -n "/^## $1\$/,/^## /p" "$R"; }

USE="$(section "How to use")"
CURL='curl -fsSL https://github.com/Mavergreen/junie/releases/latest/download/install.sh | sh'
h_assert_contains "$USE" "$CURL" "How to use gives the one-command install"
h_assert_contains "$USE" 'export PATH="$HOME/.local/bin:$PATH"' "How to use puts the standalone launcher first"
h_assert_contains "$USE" "/usr/local/bin/junie" "How to use mentions the optional shared launcher"
h_assert_contains "$(sed -n '/^shared_launcher()/,/^}/p' "$H_REPO/install.sh")" "echo 'curl -fsSL https://github.com/@REPO@/releases/latest/download/install.sh | sh' >&2" \
  "the shared launcher template prints the install command"
h_assert_contains "$(sed -n '/^mg_repo=/p' "$H_REPO/install.sh")" "mg_repo=Mavergreen/junie" \
  "install.sh configures mg_repo=Mavergreen/junie"
h_done

#!/bin/sh
# platform: host-agnostic
set -eu
. "$(dirname "$0")/lib/harness.sh"
h_setup
. "$H_REPO/tree/libexec/junie/lib.sh"

ju_is_version "4327.12" || h_fail "4327.12 should be valid"
ju_is_version "1" || h_fail "1 should be valid"
ju_is_version "" && h_fail "empty should be invalid" || :
ju_is_version "4327." && h_fail "trailing dot should be invalid" || :
ju_is_version ".4327" && h_fail "leading dot should be invalid" || :
ju_is_version "4327..1" && h_fail "double dot should be invalid" || :
ju_is_version "4327.1a" && h_fail "alpha should be invalid" || :

ju_ver_gt "4327.12" "4327.2" || h_fail "4327.12 > 4327.2"
ju_ver_gt "4327.2" "4327.12" && h_fail "4327.2 not > 4327.12" || :
ju_ver_gt "4327.12" "4327.12" && h_fail "4327.12 not > 4327.12" || :
ju_ver_gt "4328.0" "4327.99" || h_fail "4328.0 > 4327.99"
ju_ver_gt "1.2.1" "1.2" || h_fail "1.2.1 > 1.2"

h_assert_eq "$(ju_data_home)" "$HOME/.local/share" "default data home"
XDG_DATA_HOME="relative/path"
export XDG_DATA_HOME
h_assert_eq "$(ju_data_home)" "$HOME/.local/share" "relative XDG_DATA_HOME ignored"
XDG_DATA_HOME="$H/xdg"
export XDG_DATA_HOME
h_assert_eq "$(ju_data_home)" "$H/xdg" "absolute XDG_DATA_HOME honoured"
unset XDG_DATA_HOME

mkdir -p "$H/mg/junie/bin" "$H/mg/jdk25"
printf 'plist\n' > "$H/mg/jdk25/mavergreen.plist"
printf '#!/bin/sh\n' > "$H/mg/junie/bin/junie"
ju_init "$H/mg/junie/bin/junie"
h_assert_eq "$(ju_product_dir jdk25)" "$H/mg/jdk25" "finds sibling jdk25 in JU_MG"

mkdir -p "$H/mg/junie/deps/jdk25"
h_assert_eq "$(ju_product_dir jdk25)" "$H/mg/junie/deps/jdk25" "prefers deps/ over JU_MG"

h_done

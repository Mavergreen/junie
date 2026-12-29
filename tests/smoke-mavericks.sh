#!/bin/sh
# platform: macOS-only -- runs the installed junie launcher against jdk25 on Mac OS X 10.9
set -eu
. "$(dirname "$0")/lib/harness.sh"
h_setup

[ -x /usr/local/mavergreen/bin/junie ] || {
  echo "smoke-mavericks: /usr/local/mavergreen/bin/junie is not installed" >&2
  exit 77
}
JUNIE=/usr/local/mavergreen/bin/junie
[ -f /usr/local/mavergreen/jdk25/mavergreen.plist ] || {
  echo "smoke-mavericks: jdk25 is not installed" >&2
  exit 77
}
out="$("$JUNIE" --version 2>&1)"
h_assert_contains "$out" "Junie version:" "junie --version reports version on 10.9"
h_done

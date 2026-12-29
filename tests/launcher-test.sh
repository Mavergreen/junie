#!/bin/sh
# platform: host-agnostic
set -eu
. "$(dirname "$0")/lib/harness.sh"
h_setup

MG="$H/mg"
mkdir -p "$MG" "$H/empty"
cp -R "$H_REPO/tree" "$MG/junie"
chmod +x "$MG/junie/bin/junie"
export MAVERGREEN_INSTALL_ROOT="$H/empty"

out="$("$MG/junie/bin/junie" --version 2>&1 || true)"
h_assert_contains "$out" "recaulk is not installed" "missing recaulk message"
h_assert_contains "$out" "https://github.com/Mavergreen/recaulk/releases/latest" "missing recaulk URL"

mkdir -p "$MG/recaulk/lib"
printf '20261225.2\n' > "$MG/recaulk/mavergreen.plist"
printf 'recaulk\n' > "$MG/recaulk/lib/libRecaulkSystem.dylib"

out="$("$MG/junie/bin/junie" --version 2>&1 || true)"
h_assert_contains "$out" "jdk25 is not installed" "missing jdk25 message"
h_assert_contains "$out" "https://github.com/Mavergreen/jdk-25/releases/latest" "missing jdk25 URL"

mkdir -p "$MG/jdk25/bin"
printf '25.0.5.1\n' > "$MG/jdk25/mavergreen.plist"
cat > "$MG/jdk25/bin/java" <<'JAVA'
#!/bin/sh
printf 'JAVA_HOME=%s\n' "$JAVA_HOME"
printf 'EJ_RUNNER_PWD=%s\n' "$EJ_RUNNER_PWD"
printf 'JUNIE_DATA=%s\n' "$JUNIE_DATA"
printf 'JUNIE_SKIP_UPDATE_CHECK=%s\n' "$JUNIE_SKIP_UPDATE_CHECK"
printf 'DYLD_INSERT_LIBRARIES=%s\n' "${DYLD_INSERT_LIBRARIES-UNSET}"
printf 'ARGS=%s\n' "$*"
JAVA
chmod +x "$MG/jdk25/bin/java"

mkdir -p "$HOME/.local/share/junie/versions" "$HOME/.local/share/junie/state"
printf 'jar\n' > "$HOME/.local/share/junie/versions/4327.12.jar"
printf '4327.12\n' > "$HOME/.local/share/junie/state/current"

out="$("$MG/junie/bin/junie" --version)"
h_assert_contains "$out" "JAVA_HOME=$MG/jdk25" "sets JAVA_HOME to jdk25"
h_assert_contains "$out" "EJ_RUNNER_PWD=$(pwd)" "sets EJ_RUNNER_PWD"
h_assert_contains "$out" "JUNIE_DATA=$HOME/.local/share/junie" "sets JUNIE_DATA"
h_assert_contains "$out" "JUNIE_SKIP_UPDATE_CHECK=1" "sets JUNIE_SKIP_UPDATE_CHECK=1"
h_assert_contains "$out" "DYLD_INSERT_LIBRARIES=UNSET" "does not set DYLD_INSERT_LIBRARIES"
h_assert_contains "$out" "--enable-native-access=ALL-UNNAMED" "enables native access"
h_assert_contains "$out" "-Dapple.awt.UIElement=true" "sets UIElement"
h_assert_contains "$out" "-jar $HOME/.local/share/junie/versions/4327.12.jar --version" "runs selected jar with args"
h_assert_not_contains "$out" "-Djunie.skipUpdateCheck" "drops unused system property"

rm -rf "$MG/jdk25/bin"
mkdir -p "$MG/jdk25/Contents/Home/bin"
cat > "$MG/jdk25/Contents/Home/bin/java" <<'JAVA'
#!/bin/sh
printf 'JAVA_HOME=%s\n' "$JAVA_HOME"
JAVA
chmod +x "$MG/jdk25/Contents/Home/bin/java"
out="$("$MG/junie/bin/junie" --version)"
h_assert_contains "$out" "JAVA_HOME=$MG/jdk25/Contents/Home" "supports Contents/Home layout"

h_done

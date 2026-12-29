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

mkdir -p "$MG/jdk25/bin" "$MG/computer-use-macosx/bin" "$MG/agent-command-shims/bin" "$MG/agent-command-shims/share/agent-command-shims"
printf '25.0.5.1\n' > "$MG/jdk25/mavergreen.plist"
printf '20261214.2\n' > "$MG/computer-use-macosx/mavergreen.plist"
printf '20261227.2\n' > "$MG/agent-command-shims/mavergreen.plist"
printf '#!/bin/sh\nexit 0\n' > "$MG/computer-use-macosx/bin/computer-use-macosx"
chmod +x "$MG/computer-use-macosx/bin/computer-use-macosx"
cat > "$MG/agent-command-shims/share/agent-command-shims/env.sh" <<'ENV'
PATH="${AGENT_COMMAND_SHIMS_BIN}${PATH:+:$PATH}"
export PATH
ENV
cat > "$MG/jdk25/bin/java" <<'JAVA'
#!/bin/sh
printf 'JAVA_HOME=%s\n' "$JAVA_HOME"
printf 'EJ_RUNNER_PWD=%s\n' "$EJ_RUNNER_PWD"
printf 'JUNIE_DATA=%s\n' "$JUNIE_DATA"
printf 'JUNIE_SKIP_UPDATE_CHECK=%s\n' "$JUNIE_SKIP_UPDATE_CHECK"
printf 'JUNIE_MCP_LOCATIONS=%s\n' "${JUNIE_MCP_LOCATIONS-UNSET}"
printf 'AGENT_COMMAND_SHIMS_BIN=%s\n' "${AGENT_COMMAND_SHIMS_BIN-UNSET}"
printf 'BASH_ENV=%s\n' "${BASH_ENV-UNSET}"
printf 'MAVERGREEN_USER_BASH_ENV=%s\n' "${MAVERGREEN_USER_BASH_ENV-UNSET}"
printf 'DYLD_INSERT_LIBRARIES=%s\n' "${DYLD_INSERT_LIBRARIES-UNSET}"
printf 'ARGS=%s\n' "$*"
JAVA
chmod +x "$MG/jdk25/bin/java"

mkdir -p "$HOME/.local/share/junie/versions" "$HOME/.local/share/junie/state"
printf 'jar\n' > "$HOME/.local/share/junie/versions/4327.12.jar"
printf '4327.12\n' > "$HOME/.local/share/junie/state/current"
printf 'echo user-bash-env\n' > "$H/user-bash-env.sh"
export JUNIE_MCP_LOCATIONS="$H/user-mcp"
export BASH_ENV="$H/user-bash-env.sh"

out="$("$MG/junie/bin/junie" --version)"
h_assert_contains "$out" "JAVA_HOME=$MG/jdk25" "sets JAVA_HOME to jdk25"
h_assert_contains "$out" "EJ_RUNNER_PWD=$(pwd)" "sets EJ_RUNNER_PWD"
h_assert_contains "$out" "JUNIE_DATA=$HOME/.local/share/junie" "sets JUNIE_DATA"
h_assert_contains "$out" "JUNIE_SKIP_UPDATE_CHECK=1" "sets JUNIE_SKIP_UPDATE_CHECK=1"
h_assert_contains "$out" "JUNIE_MCP_LOCATIONS=$H/user-mcp:$HOME/.local/share/junie/state/mcp" "appends mcp dir to JUNIE_MCP_LOCATIONS"
h_assert_contains "$out" "AGENT_COMMAND_SHIMS_BIN=$MG/agent-command-shims/bin" "exports AGENT_COMMAND_SHIMS_BIN"
h_assert_contains "$out" "BASH_ENV=$MG/junie/share/junie/junie-env.sh" "exports BASH_ENV"
h_assert_contains "$out" "MAVERGREEN_USER_BASH_ENV=$H/user-bash-env.sh" "preserves user BASH_ENV"
h_assert_contains "$out" "DYLD_INSERT_LIBRARIES=UNSET" "does not set DYLD_INSERT_LIBRARIES"
h_assert_contains "$out" "--enable-native-access=ALL-UNNAMED" "enables native access"
h_assert_contains "$out" "-Dapple.awt.UIElement=true" "sets UIElement"
h_assert_contains "$out" "-jar $HOME/.local/share/junie/versions/4327.12.jar --version" "runs selected jar with args"
h_assert_not_contains "$out" "-Djunie.skipUpdateCheck" "drops unused system property"

mcp_json="$(cat "$HOME/.local/share/junie/state/mcp/computer-use-macosx.json")"
h_assert_contains "$mcp_json" "\"command\": \"$MG/computer-use-macosx/bin/computer-use-macosx\"" "renders computer-use-macosx command"

bash_out="$(AGENT_COMMAND_SHIMS_BIN="$MG/agent-command-shims/bin" MAVERGREEN_USER_BASH_ENV="$H/user-bash-env.sh" BASH_ENV="$MG/junie/share/junie/junie-env.sh" bash -c 'printf "%s\n" "$PATH"')"
h_assert_contains "$bash_out" "user-bash-env" "junie-env.sh chains user BASH_ENV"
h_assert_contains "$bash_out" "$MG/agent-command-shims/bin:" "junie-env.sh prepends shims bin to PATH"
unset JUNIE_MCP_LOCATIONS BASH_ENV

out="$("$MG/junie/bin/junie" update --help)"
h_assert_contains "$out" "usage: junie update" "junie update --help prints launcher usage"

if "$MG/junie/bin/junie" update --bad >/dev/null 2>&1; then
  h_fail "junie update must reject unknown flags"
fi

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

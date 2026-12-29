#!/bin/sh
# platform: host-agnostic
set -eu
. "$(dirname "$0")/lib/harness.sh"
h_setup

mkdir -p "$H/stub" "$H/releases" "$H/pkgroot/usr/local/mavergreen"

mkdir -p "$H/sa/junie-20261229.1/bin"
cat > "$H/sa/junie-20261229.1/bin/junie" <<'BIN'
#!/bin/sh
echo "stub-junie $*"
BIN
chmod +x "$H/sa/junie-20261229.1/bin/junie"
tar -czf "$H/sa.tar.gz" -C "$H/sa" junie-20261229.1
SA_SHA="$(h_sha256 "$H/sa.tar.gz")"

make_repo() {
  repo="$1"; asset="$2"; body="$3"
  mkdir -p "$H/releases/$repo/releases/latest/download"
  printf '%s\n' "$body" > "$H/releases/$repo/releases/latest/download/$asset"
  printf '%s  %s\n' "$(h_sha256 "$H/releases/$repo/releases/latest/download/$asset")" "$asset" \
    > "$H/releases/$repo/releases/latest/download/SHA256SUMS"
}
make_repo recaulk recaulk-20261225.2.pkg pkg-recaulk
make_repo binary-backports binary-backports-20261222.10.pkg pkg-bb
make_repo jdk-25 jdk-25.0.5.1-mavericks.29.pkg pkg-jdk
make_repo computer-use-macosx computer-use-macosx-20261214.2.pkg pkg-cum
make_repo agent-command-shims agent-command-shims-20261227.2.pkg pkg-shims
make_repo junie junie-20261229.1.pkg pkg-junie
cp "$H/sa.tar.gz" "$H/releases/junie/releases/latest/download/junie-20261229.1-macos-x86_64.tar.gz"
printf '%s  %s\n' "$SA_SHA" "junie-20261229.1-macos-x86_64.tar.gz" \
  >> "$H/releases/junie/releases/latest/download/SHA256SUMS"

LOG="$H/install.log"
: > "$LOG"
cat > "$H/stub/uname" <<'EOF'
#!/bin/sh
case "${1-}" in -s) echo Darwin ;; -m) echo x86_64 ;; *) echo Darwin ;; esac
EOF
cat > "$H/stub/sw_vers" <<'EOF'
#!/bin/sh
echo 10.9.5
EOF
cat > "$H/stub/curl" <<'EOF'
#!/bin/sh
out=""
url=""
while [ $# -gt 0 ]; do
  case "$1" in
    -o) out="$2"; shift 2 ;;
    --proto-redir) shift 2 ;;
    -*) shift ;;
    *) url="$1"; shift ;;
  esac
done
src="${url#file://}"
if [ -n "$out" ]; then cp "$src" "$out"; else cat "$src"; fi
EOF
cat > "$H/stub/sudo" <<'EOF'
#!/bin/sh
case "${1-}" in
  -n) exit 0 ;;
  -v) exit 0 ;;
  /usr/sbin/installer) echo "INSTALLER $*" >> "$STUB_LOG"; exit 0 ;;
  *) exit 0 ;;
esac
EOF
chmod +x "$H/stub/uname" "$H/stub/sw_vers" "$H/stub/curl" "$H/stub/sudo"

PATH="$H/stub:$PATH"
MAVERGREEN_RELEASES="file://$H/releases"
MAVERGREEN_INSTALL_ROOT="$H/pkgroot"
STUB_LOG="$LOG"
export PATH MAVERGREEN_RELEASES MAVERGREEN_INSTALL_ROOT STUB_LOG

out="$(sh "$H_REPO/install.sh" 2>&1)"
h_assert_contains "$out" "installed junie 20261229.1" "standalone install message"
[ -x "$HOME/.local/share/junie/current/bin/junie" ] || h_fail "current/bin/junie missing"
[ -L "$HOME/.local/bin/junie" ] || h_fail "~/.local/bin/junie link missing"
log_txt="$(cat "$LOG")"
h_assert_contains "$log_txt" "recaulk-20261225.2.pkg" "installs recaulk"
h_assert_contains "$log_txt" "binary-backports-20261222.10.pkg" "installs binary-backports"
h_assert_contains "$log_txt" "jdk-25.0.5.1-mavericks.29.pkg" "installs jdk-25 with jdk- prefix"
h_assert_contains "$log_txt" "computer-use-macosx-20261214.2.pkg" "installs computer-use-macosx"
h_assert_contains "$log_txt" "agent-command-shims-20261227.2.pkg" "installs agent-command-shims"
h_assert_not_contains "$log_txt" "junie-20261229.1.pkg" "standalone mode skips junie pkg"

mkdir -p "$H/shared"
(
  note() { :; }
  mg_cmd=junie; mg_name="Junie for Mavericks"; mg_dir=junie; mg_repo=Mavergreen/junie
  eval "$(sed -n '/^# spec: shipyard scripts\/templates\/shared-launcher.sh begin/,/^# spec: shipyard scripts\/templates\/shared-launcher.sh end/p' "$H_REPO/install.sh")"
  shared_launcher > "$H/shared/junie"
) || exit 1
chmod +x "$H/shared/junie"
h_assert_eq "$("$H/shared/junie" hello)" "stub-junie hello" "shared launcher prefers user archive"

XDG_DATA_HOME="$H/xdg" sh "$H_REPO/install.sh" >/dev/null 2>&1
[ -x "$H/xdg/junie/current/bin/junie" ] || h_fail "XDG_DATA_HOME install missing"

: > "$LOG"
sh "$H_REPO/install.sh" --pkg >/dev/null 2>&1
h_assert_contains "$(cat "$LOG")" "junie-20261229.1.pkg" "--pkg installs junie pkg"

h_done

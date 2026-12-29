#!/bin/sh
# platform: host-agnostic
set -eu
. "$(dirname "$0")/lib/harness.sh"
h_setup
. "$H_REPO/tree/libexec/junie/lib.sh"
. "$H_REPO/tree/libexec/junie/fetch.sh"

mkdir -p "$H/mg/junie/bin" "$H/mg/junie/libexec/junie" "$H/mg/junie/share/junie" "$H/mg/recaulk/lib" "$H/stub" "$H/zipsrc/Applications/junie.app/Contents/app"
printf '#!/bin/sh\n' > "$H/mg/junie/bin/junie"
printf '20261225.2\n' > "$H/mg/recaulk/mavergreen.plist"
printf 'recaulk\n' > "$H/mg/recaulk/lib/libRecaulkSystem.dylib"
cp "$H_REPO/packaging/mermaid-ascii.recipe.in" "$H/mg/junie/share/junie/mermaid-ascii.recipe"
cat > "$H/mg/junie/libexec/junie/drydock-macho-rewrite" <<'DD'
#!/bin/sh
/usr/bin/perl -e '
  open my $f, "<", $ARGV[0] or die; binmode $f;
  read($f, my $h, 28) == 28 or die "short\n";
  my $flags = unpack("V", substr($h, 24, 4));
  die sprintf("expected MH_TWOLEVEL, got 0x%x\n", $flags) unless ($flags & 0x80);
' "$1" || exit 1
cat > "$DD_RECIPE_LOG"
printf 'patched-mermaid\n' > "$2"
DD
chmod 755 "$H/mg/junie/libexec/junie/drydock-macho-rewrite"
DD_RECIPE_LOG="$H/dd-recipe.log"
export DD_RECIPE_LOG
mkdir -p "$H/jarsrc/mermaid-ascii/Darwin_x86_64"
printf 'fake-jar-content\n' > "$H/jarsrc/marker.txt"
/usr/bin/perl -e 'print pack("V7", 0xfeedfacf, 0x01000007, 3, 2, 0, 0, 0x200004)' > "$H/jarsrc/mermaid-ascii/Darwin_x86_64/mermaid-ascii"
(cd "$H/jarsrc" && zip -qr "$H/zipsrc/Applications/junie.app/Contents/app/junie-release-4327.12-macos-amd64.jar" marker.txt mermaid-ascii) || h_fail "could not create fixture jar"
(cd "$H/zipsrc" && zip -qr "$H/junie-4327.12.zip" Applications) || h_fail "could not create fixture zip"
ZIP_SHA="$(h_sha256 "$H/junie-4327.12.zip")"

cat > "$H/manifest.jsonl" <<EOF
{"version":"4327.1","platform":"macos-amd64","downloadUrl":"https://example.invalid/old.zip","sha256":"0000000000000000000000000000000000000000000000000000000000000000"}
{"version":"4327.12","platform":"linux-amd64","downloadUrl":"https://example.invalid/linux.zip","sha256":"1111111111111111111111111111111111111111111111111111111111111111"}
{"version":"4327.12","platform":"macos-amd64","downloadUrl":"https://example.invalid/junie-4327.12.zip","sha256":"$ZIP_SHA"}
{"version":"4327.12","platform":"macos-aarch64","downloadUrl":"https://example.invalid/arm.zip","sha256":"2222222222222222222222222222222222222222222222222222222222222222"}
EOF

cat > "$H/stub/curl" <<'STUB'
#!/bin/sh
out=""
url=""
while [ $# -gt 0 ]; do
  case "$1" in
    -o) out="$2"; shift 2 ;;
    --proto-redir|--connect-timeout|--max-time) shift 2 ;;
    -*) shift ;;
    *) url="$1"; shift ;;
  esac
done
case "$url" in
  *update-info.jsonl) src="$FIXTURE_MANIFEST" ;;
  *junie-4327.12.zip) src="$FIXTURE_ZIP" ;;
  *) echo "unexpected url: $url" >&2; exit 22 ;;
esac
if [ -n "$out" ]; then cp "$src" "$out"; else cat "$src"; fi
STUB
chmod +x "$H/stub/curl"
PATH="$H/stub:$PATH"
FIXTURE_MANIFEST="$H/manifest.jsonl"
FIXTURE_ZIP="$H/junie-4327.12.zip"
JUNIE_UPDATE_INFO_URL="https://example.invalid/update-info.jsonl"
export PATH FIXTURE_MANIFEST FIXTURE_ZIP JUNIE_UPDATE_INFO_URL

ju_init "$H/mg/junie/bin/junie"

h_assert_eq "$(ju_latest)" "4327.12" "latest picks macos-amd64 release"
row="$(ju_version_info "4327.1")"
h_assert_contains "$row" "https://example.invalid/old.zip" "exact version match for 4327.1"
ju_version_info "4327.99" >/dev/null 2>&1 && h_fail "missing version must fail" || :

ju_fetch "4327.12" 2>/dev/null
[ -f "$JU_VERSIONS/4327.12.jar" ] || h_fail "JAR not installed"
h_assert_eq "$(unzip -p "$JU_VERSIONS/4327.12.jar" marker.txt)" "fake-jar-content" "extracted JAR matches"
h_assert_eq "$(unzip -p "$JU_VERSIONS/4327.12.jar" mermaid-ascii/Darwin_x86_64/mermaid-ascii)" "patched-mermaid" "embedded mermaid-ascii was patched"
h_assert_contains "$(cat "$DD_RECIPE_LOG")" "$H/mg/recaulk/lib/libRecaulkSystem.dylib" "drydock recipe points at recaulk"

printf 'wrong\n' > "$H/bad.zip"
FIXTURE_ZIP="$H/bad.zip"
if (ju_fetch "4327.12") >/dev/null 2>&1; then
  h_fail "checksum mismatch must fail"
fi

cat > "$H/manifest.jsonl" <<EOF
{"version":"4327.12","platform":"macos-amd64","downloadUrl":"http://example.invalid/junie-4327.12.zip","sha256":"$ZIP_SHA"}
EOF
if (ju_fetch "4327.12") >/dev/null 2>&1; then
  h_fail "non-HTTPS URL must be refused"
fi

h_done

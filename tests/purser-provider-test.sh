#!/bin/sh
# platform: host-agnostic
# spec: Purser Provider Protocol v1 (Mavergreen/purser DESIGN.md)
set -eu
. "$(dirname "$0")/lib/harness.sh"
h_setup

PROV="$H_REPO/tree/share/purser/providers/junie"
[ -x "$PROV" ] || h_fail "provider script is not executable: $PROV"

mkdir -p "$H/bin"
cat > "$H/bin/fake-security" <<'SEC'
#!/bin/sh
printf '%s\n' "$@" > "$H/security.argv"
want_rc="$(cat "$H/security.rc" 2>/dev/null || echo 0)"
has_w=0
for a in "$@"; do
  [ "$a" = "-w" ] && has_w=1
done
if [ "$has_w" = 1 ]; then
  w_rc="$(cat "$H/security.w.rc" 2>/dev/null || echo "$want_rc")"
  if [ "$w_rc" = 0 ] && [ -f "$H/security.out" ]; then
    cat "$H/security.out"
  fi
  exit "$w_rc"
fi
exit "$want_rc"
SEC
chmod +x "$H/bin/fake-security"

cat > "$H/bin/fake-curl" <<'CURL'
#!/bin/sh
printf '%s\n' "$@" > "$H/curl.argv"
n_file="$H/curl.count"
n="$(cat "$n_file" 2>/dev/null || echo 0)"
n=$((n + 1))
printf '%s' "$n" > "$n_file"
cat > "$H/curl.cfg"
cp "$H/curl.cfg" "$H/curl.cfg.$n"
if [ -f "$H/curl.rc" ]; then
  rc="$(cat "$H/curl.rc")"
  [ "$rc" = 0 ] || exit "$rc"
fi
if [ -f "$H/curl.out.$n" ]; then
  cat "$H/curl.out.$n"
  printf '\n%s' "$(cat "$H/curl.code.$n" 2>/dev/null || echo 200)"
else
  [ ! -f "$H/curl.out" ] || cat "$H/curl.out"
  printf '\n%s' "$(cat "$H/curl.code" 2>/dev/null || echo 200)"
fi
CURL
chmod +x "$H/bin/fake-curl"

PURSER_JUNIE_SECURITY="$H/bin/fake-security"
PURSER_JUNIE_CURL="$H/bin/fake-curl"
PURSER_JUNIE_URL="https://example.invalid/auth/test"
JUNIE_HOME="$H/JunieHome/"
export H PURSER_JUNIE_SECURITY PURSER_JUNIE_CURL PURSER_JUNIE_URL JUNIE_HOME
unset JUNIE_API_KEY

run_prov() { "$PROV" > "$H/out" 2> "$H/err" && rc=0 || rc=$?; }
jq_get() { /usr/bin/perl -MJSON::PP -e 'my $d = JSON::PP->new->utf8->decode(do { local $/; <STDIN> }); my $v = eval $ARGV[0]; print defined($v) ? $v : "UNDEF"' "$1" < "$H/out"; }
b64_secret() { /usr/bin/perl -MMIME::Base64 -e 'local $/; my $s = encode_base64(<STDIN>, ""); print "junie.b64:$s\n"'; }
hex_secret() { /usr/bin/perl -e 'local $/; print unpack("H*", <STDIN>), "\n"'; }
expected_acct() { /usr/bin/perl -MDigest::SHA=sha256_hex -e 'my $p = $ARGV[0]; $p =~ s{/+\z}{} unless $p eq "/"; print sha256_hex(lc($p)) . "jb-account-stored"' "$1"; }

reset_fake() {
  rm -f "$H/security.argv" "$H/security.rc" "$H/security.w.rc" "$H/security.out" \
        "$H/curl.argv" "$H/curl.cfg" "$H"/curl.cfg.* "$H/curl.rc" "$H/curl.count" \
        "$H/curl.out" "$H/curl.code" "$H"/curl.out.* "$H"/curl.code.*
}

# Live Ingrazzio /auth/test zero-balance AIP response with junie.b64: Keychain entry
reset_fake
printf '{"jbAccount":{"id_token":"tok-id","access_token":"tok-access"}}' | b64_secret > "$H/security.out"
printf '{"balanceLeft":0.0,"balanceUnit":"CREDITS","licenseType":"AIP","meta":null,"authType":"","active":true}' > "$H/curl.out"
run_prov
h_assert_eq 0 "$rc" "zero-balance AIP exits 0"
h_assert_eq "" "$(cat "$H/err")" "stderr is empty"
h_assert_eq "1" "$(jq_get '(!ref($d->{version}) && $d->{version} == 1) ? 1 : 0')" "version is integer 1"
h_assert_eq "ok" "$(jq_get '$d->{status}')" "ok status"
h_assert_eq "Junie" "$(jq_get '$d->{name}')" "provider name"
h_assert_eq "0" "$(jq_get '$d->{remaining_percent}')" "zero balance sets remaining_percent=0"
h_assert_eq "AI Pro" "$(jq_get '$d->{windows}[0]{label}')" "AIP maps to AI Pro"
h_assert_eq "0.00 credits" "$(jq_get '$d->{windows}[0]{detail}')" "zero credits formatted"
h_assert_contains "$(cat "$H/security.argv")" "$(expected_acct "$H/JunieHome/")" "account key hashes lowercased trimmed JUNIE_HOME"
h_assert_eq "-q" "$(head -n 1 "$H/curl.argv")" "curl receives -q first to ignore ~/.curlrc"
h_assert_contains "$(tr '\n' ' ' < "$H/curl.argv")" "--max-time 8" "curl uses bounded per-request timeout"
h_assert_contains "$(cat "$H/curl.cfg")" 'header = "Authorization: Bearer tok-id"' "sends id_token via curl -K stdin"

# Positive CREDITS balance scales by 1/100000 and omits remaining_percent
reset_fake
printf '{"jbAccount":{"id_token":"tok-id"}}' | b64_secret > "$H/security.out"
printf '{"balanceLeft":1234567.0,"balanceUnit":"CREDITS","licenseType":"AIPU","active":true}' > "$H/curl.out"
run_prov
h_assert_eq "ok" "$(jq_get '$d->{status}')" "positive credits ok"
h_assert_eq "UNDEF" "$(jq_get '$d->{remaining_percent}')" "positive balance omits remaining_percent"
h_assert_eq "AI Ultimate" "$(jq_get '$d->{windows}[0]{label}')" "AIPU maps to AI Ultimate"
h_assert_eq "12.35 credits" "$(jq_get '$d->{windows}[0]{detail}')" "positive credits scaled by 1/100000"

# Singular 1 credit
reset_fake
printf '{"jbAccount":{"id_token":"tok-id"}}' | b64_secret > "$H/security.out"
printf '{"balanceLeft":100000,"balanceUnit":"CREDITS","licenseType":"AIF","active":true}' > "$H/curl.out"
run_prov
h_assert_eq "AI Free" "$(jq_get '$d->{windows}[0]{label}')" "AIF maps to AI Free"
h_assert_eq "1.00 credit" "$(jq_get '$d->{windows}[0]{detail}')" "singular credit suffix"

# USD balance is not scaled by 1/100000
reset_fake
printf '{"jbAccount":{"id_token":"tok-id"}}' | b64_secret > "$H/security.out"
printf '{"balanceLeft":12.5,"balanceUnit":"USD","licenseType":"TRIAL","active":true}' > "$H/curl.out"
run_prov
h_assert_eq "Trial" "$(jq_get '$d->{windows}[0]{label}')" "TRIAL maps to Trial"
h_assert_eq '$12.50' "$(jq_get '$d->{windows}[0]{detail}')" "USD balance formatted without scaling"

# Fallback from rejected id_token to access_token
reset_fake
printf '{"jbAccount":{"id_token":"old-id","access_token":"good-access"}}' | b64_secret > "$H/security.out"
printf '' > "$H/curl.out.1"
printf '401' > "$H/curl.code.1"
printf '{"balanceLeft":50000.0,"balanceUnit":"CREDITS","licenseType":"AIP","active":true}' > "$H/curl.out.2"
printf '200' > "$H/curl.code.2"
run_prov
h_assert_eq "ok" "$(jq_get '$d->{status}')" "falls back to access_token on 401"
h_assert_eq "2" "$(cat "$H/curl.count")" "tried both tokens"
h_assert_contains "$(cat "$H/curl.cfg.1")" 'header = "Authorization: Bearer old-id"' "first request used id_token"
h_assert_contains "$(cat "$H/curl.cfg.2")" 'header = "Authorization: Bearer good-access"' "second request used access_token"
h_assert_eq "0.50 credits" "$(jq_get '$d->{windows}[0]{detail}')" "fallback parsed balance"

# Legacy hex-encoded Keychain secret with simpleToken
reset_fake
printf '{"simpleToken":"api-tok"}' | hex_secret > "$H/security.out"
printf '{"balanceLeft":250000,"balanceUnit":"CREDITS","licenseType":"JUNP","active":true}' > "$H/curl.out"
run_prov
h_assert_eq "ok" "$(jq_get '$d->{status}')" "legacy hex secret decoded"
h_assert_eq "Junie EAP" "$(jq_get '$d->{windows}[0]{label}')" "JUNP maps to Junie EAP"
h_assert_contains "$(cat "$H/curl.cfg")" 'header = "Authorization: Bearer api-tok"' "simpleToken sent as bearer"

# JUNIE_API_KEY env var skips Keychain
reset_fake
printf '1' > "$H/security.rc"
printf '{"balanceLeft":0,"balanceUnit":"CREDITS","licenseType":"AIP","active":true}' > "$H/curl.out"
rc=0
(JUNIE_API_KEY="env-key" run_prov) || rc=$?
h_assert_eq 0 "$rc" "JUNIE_API_KEY exits 0"
h_assert_eq "no" "$([ -e "$H/security.argv" ] && echo yes || echo no)" "JUNIE_API_KEY skips Keychain"
h_assert_eq "ok" "$(jq_get '$d->{status}')" "JUNIE_API_KEY works without Keychain"
h_assert_contains "$(cat "$H/curl.cfg")" 'header = "Authorization: Bearer env-key"' "JUNIE_API_KEY sent as bearer"

# Control character injection rejected before invoking curl
reset_fake
printf '{"balanceLeft":0,"balanceUnit":"CREDITS","licenseType":"AIP","active":true}' > "$H/curl.out"
rc=0
(JUNIE_API_KEY="$(printf 'bad\nurl = http://127.0.0.1:1/x')" run_prov) || rc=$?
h_assert_eq 0 "$rc" "injected JUNIE_API_KEY exits 0 with error JSON"
h_assert_eq "error" "$(jq_get '$d->{status}')" "injected JUNIE_API_KEY error status"
h_assert_eq "no" "$([ -e "$H/curl.argv" ] && echo yes || echo no)" "injected JUNIE_API_KEY never invokes curl"

reset_fake
printf '{"jbAccount":{"id_token":"bad\ntoken"}}' | b64_secret > "$H/security.out"
run_prov
h_assert_eq "error" "$(jq_get '$d->{status}')" "injected Keychain token error status"
h_assert_eq "no" "$([ -e "$H/curl.argv" ] && echo yes || echo no)" "injected Keychain token never invokes curl"

# Non-44 security exit code maps to KEYCHAIN, not NOT_SIGNED_IN
reset_fake
printf '36' > "$H/security.rc"
run_prov
h_assert_eq "error" "$(jq_get '$d->{status}')" "locked keychain lookup error status"
h_assert_eq "Junie's login is in the Keychain; allow access when asked" "$(jq_get '$d->{message}')" "locked keychain lookup message"

# Newline-only secret maps to KEYCHAIN, corrupt JSON maps to KEYCHAIN_BAD
reset_fake
printf '\n' > "$H/security.out"
run_prov
h_assert_eq "Junie's login is in the Keychain; allow access when asked" "$(jq_get '$d->{message}')" "blank secret message"

reset_fake
printf 'not-json' | b64_secret > "$H/security.out"
run_prov
h_assert_eq "Couldn't read Junie's saved login" "$(jq_get '$d->{message}')" "corrupt secret does not blame JetBrains"

# Non-finite balanceLeft (1e309 -> Inf in JSON::PP) rejected
reset_fake
printf '{"jbAccount":{"id_token":"tok"}}' | b64_secret > "$H/security.out"
printf '{"balanceLeft":1e309,"balanceUnit":"CREDITS","licenseType":"AIP","active":true}' > "$H/curl.out"
run_prov
h_assert_eq "error" "$(jq_get '$d->{status}')" "Inf balance rejected"
h_assert_eq "Unexpected response from JetBrains" "$(jq_get '$d->{message}')" "Inf balance message"

# Negative USD sign placement and rounded-to-1.00 singular credit
reset_fake
printf '{"jbAccount":{"id_token":"tok"}}' | b64_secret > "$H/security.out"
printf '{"balanceLeft":-1.5,"balanceUnit":"USD","licenseType":"AIP","active":true}' > "$H/curl.out"
run_prov
h_assert_eq '-$1.50' "$(jq_get '$d->{windows}[0]{detail}')" "negative USD puts minus before dollar sign"

reset_fake
printf '{"jbAccount":{"id_token":"tok"}}' | b64_secret > "$H/security.out"
printf '{"balanceLeft":99999.9,"balanceUnit":"CREDITS","licenseType":"AIP","active":true}' > "$H/curl.out"
run_prov
h_assert_eq "1.00 credit" "$(jq_get '$d->{windows}[0]{detail}')" "rounded 1.00 uses singular credit"

# JUNIE_HOME="///" normalizes to "/"
reset_fake
printf '{"jbAccount":{"id_token":"tok"}}' | b64_secret > "$H/security.out"
printf '{"balanceLeft":0,"balanceUnit":"CREDITS","licenseType":"AIP","active":true}' > "$H/curl.out"
rc=0
(JUNIE_HOME="///" run_prov) || rc=$?
h_assert_eq 0 "$rc" "JUNIE_HOME=/// exits 0"
h_assert_contains "$(cat "$H/security.argv")" "$(/usr/bin/perl -MDigest::SHA=sha256_hex -e 'print sha256_hex("/") . "jb-account-stored"')" "/// normalizes to /"

# Not signed in
reset_fake
printf '44' > "$H/security.rc"
run_prov
h_assert_eq 0 "$rc" "not signed in exits 0 with error JSON"
h_assert_eq "error" "$(jq_get '$d->{status}')" "not signed in error status"
h_assert_eq 'Not signed in: run "junie" to sign in' "$(jq_get '$d->{message}')" "not signed in message"

# Keychain present but locked/denied on -w
reset_fake
printf '0' > "$H/security.rc"
printf '36' > "$H/security.w.rc"
run_prov
h_assert_eq "error" "$(jq_get '$d->{status}')" "locked keychain error status"
h_assert_eq "Junie's login is in the Keychain; allow access when asked" "$(jq_get '$d->{message}')" "locked keychain message"

# Expired token (401)
reset_fake
printf '{"jbAccount":{"id_token":"expired"}}' | b64_secret > "$H/security.out"
printf '' > "$H/curl.out"
printf '401' > "$H/curl.code"
run_prov
h_assert_eq "error" "$(jq_get '$d->{status}')" "expired token error status"
h_assert_eq 'Signed out or expired: run "junie" to sign in again' "$(jq_get '$d->{message}')" "expired token message"

# Inactive / NONE license
reset_fake
printf '{"jbAccount":{"id_token":"tok"}}' | b64_secret > "$H/security.out"
printf '{"balanceLeft":0.0,"balanceUnit":"CREDITS","licenseType":"NONE","active":false}' > "$H/curl.out"
run_prov
h_assert_eq "error" "$(jq_get '$d->{status}')" "no license error status"
h_assert_eq "No active JetBrains AI license" "$(jq_get '$d->{message}')" "no license message"

# Offline curl failure
reset_fake
printf '{"jbAccount":{"id_token":"tok"}}' | b64_secret > "$H/security.out"
printf '6' > "$H/curl.rc"
run_prov
h_assert_eq "error" "$(jq_get '$d->{status}')" "offline error status"
h_assert_eq "Couldn't reach JetBrains (offline?)" "$(jq_get '$d->{message}')" "offline message"

# Unexpected balanceLeft type
reset_fake
printf '{"jbAccount":{"id_token":"tok"}}' | b64_secret > "$H/security.out"
printf '{"balanceLeft":"oops","balanceUnit":"CREDITS","licenseType":"AIP","active":true}' > "$H/curl.out"
run_prov
h_assert_eq "error" "$(jq_get '$d->{status}')" "bad type error status"
h_assert_eq "Unexpected response from JetBrains" "$(jq_get '$d->{message}')" "bad type message"

# Active license with null balance reports Balance unavailable
reset_fake
printf '{"jbAccount":{"id_token":"tok"}}' | b64_secret > "$H/security.out"
printf '{"balanceLeft":null,"balanceUnit":null,"licenseType":"AIP","active":true}' > "$H/curl.out"
run_prov
h_assert_eq "ok" "$(jq_get '$d->{status}')" "null balance ok"
h_assert_eq "UNDEF" "$(jq_get '$d->{remaining_percent}')" "null balance omits remaining_percent"
h_assert_eq "Balance unavailable" "$(jq_get '$d->{windows}[0]{detail}')" "null balance detail"

h_done

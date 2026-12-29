#!/bin/sh
# platform: macOS-only -- the launcher fetches the Junie release JAR with 10.9's curl, perl, unzip and shasum

ju_get() { curl -fsSL --proto-redir =https --connect-timeout 20 --max-time 300 "$@"; }

ju_update_info() {
  _ju_ui="$(ju_get "$JU_UPDATE_INFO_URL" 2>&1)" || ju_die "could not reach JetBrains update info ($JU_UPDATE_INFO_URL): $_ju_ui"
  printf '%s\n' "$_ju_ui"
}

# platform: Mac OS X 10.9 ships Perl 5.16 with core JSON::PP, avoiding fragile regex parsing of JSONL
ju_manifest_query() {
  _ju_want_v="${1-}"
  /usr/bin/perl -MJSON::PP -e '
    my $want = shift @ARGV;
    my @rows;
    while (my $line = <STDIN>) {
      chomp $line;
      next unless $line =~ /\S/;
      my $obj = eval { decode_json($line) };
      next unless ref($obj) eq "HASH";
      next unless defined $obj->{platform} && $obj->{platform} eq "macos-amd64";
      next unless defined $obj->{version} && defined $obj->{downloadUrl} && defined $obj->{sha256};
      next if $want ne "" && $obj->{version} ne $want;
      push @rows, $obj;
    }
    exit 1 unless @rows;
    my $r = $rows[-1];
    print "$r->{version}\t$r->{downloadUrl}\t$r->{sha256}\n";
  ' "$_ju_want_v"
}

ju_latest() {
  _ju_ui="$(ju_update_info)" || return 1
  _ju_row="$(printf '%s\n' "$_ju_ui" | ju_manifest_query "")" || ju_die "could not find latest macos-amd64 version in update info"
  _ju_l="$(printf '%s\n' "$_ju_row" | cut -f1)"
  ju_is_version "$_ju_l" || ju_die "update info named invalid version: $_ju_l"
  printf '%s\n' "$_ju_l"
}

ju_version_info() {
  _ju_v="$1"
  ju_is_version "$_ju_v" || return 1
  _ju_ui="$(ju_update_info)" || return 1
  printf '%s\n' "$_ju_ui" | ju_manifest_query "$_ju_v"
}

# spec: INGREDIENTS.md -- Junie embeds mermaid-ascii (Go 1.25.11, minos 12.0), run as a subprocess rather
#       than loaded by jdk25's binary-backports hook. Patch it once at fetch time against Recaulk.
ju_patch_mermaid() {
  _ju_pjar="$1"
  _ju_pwork="$2"
  _ju_entry="mermaid-ascii/Darwin_x86_64/mermaid-ascii"
  unzip -l "$_ju_pjar" "$_ju_entry" >/dev/null 2>&1 || return 0

  _ju_dd="${JUNIE_DRYDOCK_BINARY:-$JU_TREE/libexec/junie/drydock-macho-rewrite}"
  [ -x "$_ju_dd" ] || ju_die "missing drydock-macho-rewrite at $_ju_dd"
  _ju_recipe="$JU_TREE/share/junie/mermaid-ascii.recipe"
  [ -f "$_ju_recipe" ] || ju_die "missing mermaid-ascii recipe at $_ju_recipe"
  _ju_recaulk="$(ju_product_dir recaulk)" || ju_die "cannot locate recaulk"
  [ -f "$_ju_recaulk/lib/libRecaulkSystem.dylib" ] || ju_die "missing $_ju_recaulk/lib/libRecaulkSystem.dylib"

  ju_note "patching embedded mermaid-ascii for Mac OS X 10.9..."
  mkdir -p "$_ju_pwork/mermaid"
  unzip -q "$_ju_pjar" "$_ju_entry" -d "$_ju_pwork/mermaid" || ju_die "could not extract $_ju_entry from JAR"
  _ju_min="$_ju_pwork/mermaid/$_ju_entry"
  _ju_mout="$_ju_pwork/mermaid/mermaid-ascii.patched"

  # platform: Go's internal linker omits MH_TWOLEVEL (0x80) even when bind opcodes carry library ordinals;
  #           drydock redirect.c:289 refuses import redirect without it. Retire when drydock accepts it.
  /usr/bin/perl -e '
    my $p = shift @ARGV;
    open my $f, "+<", $p or die "open $p: $!\n";
    binmode $f;
    my $hdr;
    read($f, $hdr, 28) == 28 or die "short header\n";
    my ($magic, $flags) = (unpack("V", substr($hdr, 0, 4)), unpack("V", substr($hdr, 24, 4)));
    $magic == 0xfeedfacf or die sprintf("unexpected magic 0x%x\n", $magic);
    seek($f, 24, 0) or die "seek: $!\n";
    print $f pack("V", $flags | 0x80) or die "write: $!\n";
    close $f or die "close: $!\n";
  ' "$_ju_min" || ju_die "could not set MH_TWOLEVEL on mermaid-ascii"

  sed "s|@recaulk@|$_ju_recaulk|g" "$_ju_recipe" > "$_ju_pwork/mermaid/recipe"
  "$_ju_dd" "$_ju_min" "$_ju_mout" < "$_ju_pwork/mermaid/recipe" > "$_ju_pwork/mermaid/drydock.log" 2>&1 \
    || { tail -n 10 "$_ju_pwork/mermaid/drydock.log" >&2; ju_die "drydock failed patching mermaid-ascii"; }
  chmod 755 "$_ju_mout"
  mv -f "$_ju_mout" "$_ju_min"
  (cd "$_ju_pwork/mermaid" && zip -q "$_ju_pjar" "$_ju_entry") || ju_die "could not update $_ju_entry in JAR"
}

ju_fetch() {
  _ju_fv="$1"
  ju_is_version "$_ju_fv" || ju_die "invalid Junie version: $_ju_fv"
  _ju_row="$(ju_version_info "$_ju_fv")" || ju_die "could not find macos-amd64 release info for Junie $_ju_fv"
  _ju_url="$(printf '%s\n' "$_ju_row" | cut -f2)"
  _ju_want="$(printf '%s\n' "$_ju_row" | cut -f3)"
  case "$_ju_url" in
    https://*) ;;
    *) ju_die "refusing non-HTTPS download URL for Junie $_ju_fv: $_ju_url" ;;
  esac
  case "$_ju_want" in
    [0-9a-f][0-9a-f]*)
      [ "${#_ju_want}" -eq 64 ] || ju_die "invalid sha256 length for Junie $_ju_fv: $_ju_want"
      case "$_ju_want" in *[!0-9a-f]*) ju_die "invalid sha256 characters for Junie $_ju_fv: $_ju_want" ;; esac
      ;;
    *) ju_die "invalid sha256 for Junie $_ju_fv: $_ju_want" ;;
  esac

  mkdir -p "$JU_VERSIONS" || ju_die "could not create $JU_VERSIONS"
  _ju_work="$(mktemp -d "${TMPDIR:-/tmp}/junie-fetch.XXXXXX")" || ju_die "could not create temp directory"
  _ju_dlt="$_ju_work/junie-$_ju_fv.zip"
  ju_note "downloading Junie $_ju_fv..."

  if ! ju_get -o "$_ju_dlt" "$_ju_url"; then
    rm -rf "$_ju_work"
    ju_die "could not download Junie $_ju_fv from $_ju_url"
  fi

  _ju_got="$(ju_sha256 "$_ju_dlt")"
  if [ "$_ju_got" != "$_ju_want" ]; then
    rm -rf "$_ju_work"
    ju_die "Junie $_ju_fv failed its checksum (expected $_ju_want, got ${_ju_got:-nothing})"
  fi

  ju_note "extracting Junie $_ju_fv JAR..."
  if ! unzip -q "$_ju_dlt" "Applications/junie.app/Contents/app/junie-*.jar" -d "$_ju_work/x"; then
    rm -rf "$_ju_work"
    ju_die "could not extract JAR from Junie $_ju_fv zip"
  fi

  _ju_jar=""
  for _ju_cand in "$_ju_work/x/Applications/junie.app/Contents/app"/junie-*.jar; do
    [ -f "$_ju_cand" ] || continue
    [ -z "$_ju_jar" ] || { rm -rf "$_ju_work"; ju_die "Junie $_ju_fv zip holds more than one junie-*.jar"; }
    _ju_jar="$_ju_cand"
  done
  [ -n "$_ju_jar" ] || { rm -rf "$_ju_work"; ju_die "could not find junie-*.jar in Junie $_ju_fv zip"; }

  _ju_tmpjar="$JU_VERSIONS/.$_ju_fv.jar.$$"
  cp "$_ju_jar" "$_ju_tmpjar" || { rm -f "$_ju_tmpjar"; rm -rf "$_ju_work"; ju_die "could not stage Junie $_ju_fv JAR in $JU_VERSIONS"; }
  ju_patch_mermaid "$_ju_tmpjar" "$_ju_work" || { rm -f "$_ju_tmpjar"; rm -rf "$_ju_work"; exit 1; }
  chmod 644 "$_ju_tmpjar" && mv -f "$_ju_tmpjar" "$JU_VERSIONS/$_ju_fv.jar" \
    || { rm -f "$_ju_tmpjar"; rm -rf "$_ju_work"; ju_die "could not install Junie $_ju_fv JAR into $JU_VERSIONS"; }
  rm -rf "$_ju_work"
  ju_note "Junie $_ju_fv installed at $JU_VERSIONS/$_ju_fv.jar"
}

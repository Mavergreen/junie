#!/bin/sh
# platform: macOS-only -- installs .pkg products with /usr/sbin/installer on Mac OS X 10.9
#   usage: curl -fsSL https://github.com/Mavergreen/junie/releases/latest/download/install.sh | sh [-s -- --pkg]
#          Installs or updates recaulk, binary-backports, and jdk25, in that order, each from its repo's
#          latest release pkg, then Junie for Mavericks from its standalone archive,
#          junie-<version>-macos-x86_64.tar.gz: unpacked as the user into ~/.local/share/junie/junie-<version>
#          (or under $XDG_DATA_HOME/junie), with current pointing at it and ~/.local/bin/junie at current's
#          launcher, the older release removed. --pkg installs Junie's pkg instead, which brings its updater.
#          Every download is checked against its release's SHA256SUMS. MAVERGREEN_RELEASES overrides the base
#          URL; MAVERGREEN_INSTALL_ROOT prefixes /usr/local/mavergreen when reading what is already installed.

note() { printf 'Junie for Mavericks: %s\n' "$*"; }
die() { printf 'Junie for Mavericks: ERROR: %s\n' "$*" >&2; exit 1; }
usage() { printf 'usage: install.sh [--pkg]\n' >&2; exit 2; }

mg_cmd=junie
mg_name="Junie for Mavericks"
mg_dir=junie
mg_repo=Mavergreen/junie

# spec: shipyard scripts/templates/shared-launcher.sh begin -- the shared-launcher region; change the template, then run "sh $SHIPYARD_SCRIPTS/shared-launcher-splice.sh <this file>", never edit it here
# spec: shipyard tests/shared-launcher-test.sh -- the product defines note() and sets mg_cmd, mg_name, mg_dir and mg_repo (mg_first_run optional) before calling these.
shared_launcher() {
  sed -e "s|@CMD@|$mg_cmd|g" -e "s|@NAME@|$mg_name|g" -e "s|@DIR@|$mg_dir|g" -e "s|@REPO@|$mg_repo|g" <<'LAUNCHER'
#!/bin/sh
case ${XDG_DATA_HOME-} in
  /*) data=$XDG_DATA_HOME ;;
  *) case ${HOME-} in /*) data=$HOME/.local/share ;; *) data= ;; esac ;;
esac
archive=$data/@DIR@/current/bin/@CMD@
if [ -n "$data" ] && [ -f "$archive" ] && [ -x "$archive" ]; then
  exec "$archive" "$@"
fi
pkg=/usr/local/mavergreen/bin/@CMD@
if [ -f "$pkg" ] && [ -x "$pkg" ]; then exec "$pkg" "$@"; fi
echo '@CMD@: To install @NAME@ for Mavericks in this account, run' >&2
echo 'curl -fsSL https://github.com/@REPO@/releases/latest/download/install.sh | sh' >&2
exit 1
LAUNCHER
}

shared_instructions() {
  shared="${MAVERGREEN_INSTALL_ROOT-}/usr/local/bin/$mg_cmd"
  if [ -f "$shared" ] && [ -x "$shared" ] && shared_launcher | cmp -s - "$shared"; then
    note "The shared /usr/local/bin/$mg_cmd already exists. It prefers the current account’s standalone install over the package."
    return
  fi
  note "Alternatively, create /usr/local/bin/$mg_cmd for all users. It runs the current account’s standalone install or falls back to the system package."
  case ":$PATH:" in
    *:/usr/local/bin:*) ;;
    *) note "Your PATH also omits /usr/local/bin, so use /usr/local/bin/$mg_cmd directly." ;;
  esac
  if [ -e "$shared" ] || [ -L "$shared" ]; then
    note "Move the existing /usr/local/bin/$mg_cmd aside first if you intend to replace it."
  fi
  # spec: shipyard tests/shared-launcher-test.sh -- create the destination exclusively, including when an existing link is dangling.
  mg_end="$(printf '%s' "$mg_cmd" | tr '[:lower:]-' '[:upper:]_')"
  sed -e "s|@CMD@|$mg_cmd|g" -e "s|@END@|$mg_end|g" <<'COMMAND'
sudo /bin/mkdir -p /usr/local/bin && sudo /usr/bin/perl -MFcntl=:DEFAULT -e '
  umask 022;
  sysopen(F, "/usr/local/bin/@CMD@", O_WRONLY|O_CREAT|O_EXCL, 0755) or die "$!\n";
  print F <STDIN> or die "$!\n";
  close F or die "$!\n";
' <<'@END@'
COMMAND
  shared_launcher
  printf '%s\n' "$mg_end"
}

# spec: shipyard tests/shared-launcher-test.sh -- report_path TARGET LINK SHARE: done when PATH finds the installation, its link or the shared launcher; else the link left alone, or off PATH.
report_path() {
  selected="$(command -v "$mg_cmd" || :)"
  if [ "$selected" = "$1" ] || { [ "$selected" = "$2" ] && [ "$(readlink "$2" 2>/dev/null || :)" = "$1" ]; } ||
    { [ "$selected" = "${MAVERGREEN_INSTALL_ROOT-}/usr/local/bin/$mg_cmd" ] && shared_launcher | cmp -s - "$selected"; }; then
    note "done. Run $mg_cmd."
  elif [ "$(readlink "$2" 2>/dev/null || :)" != "$1" ]; then
    note "Leaving $2 alone. Put this installation first in this shell with"
    printf '%s\n' "export PATH='$(printf '%s' "$3/current/bin" | sed "s/'/'\\\\''/g")':\"\$PATH\""
    shared_instructions
    note "Run '$(printf '%s' "$1" | sed "s/'/'\\\\''/g")'"
  else
    note "Run ~/.local/bin/$mg_cmd directly, or put it first in this shell with"
    printf '%s\n' 'export PATH="$HOME/.local/bin:$PATH"'
    shared_instructions
  fi
  [ -z "${mg_first_run-}" ] || note "$mg_first_run"
}
# spec: shipyard scripts/templates/shared-launcher.sh end

pick() {
  url="$base/$1/releases/latest/download"
  sums="$tmp/$1.SHA256SUMS"
  [ -f "$sums" ] || curl -fsSL --proto-redir =https -o "$sums" "$url/SHA256SUMS" || die "$1: could not fetch $url/SHA256SUMS"
  awk -v re="$2" '
    { n = $2; sub(/^\*/, "", n) }
    NF == 2 && $1 ~ /^[0-9a-f]+$/ && length($1) == 64 && n ~ re { print $1, n }
  ' "$sums" > "$tmp/match"
  count="$(wc -l < "$tmp/match" | tr -d ' ')"
  [ "$count" -ne 0 ] || die "$1: its latest release lists no $3 in SHA256SUMS"
  [ "$count" -eq 1 ] || die "$1: its latest release lists $count $3 in SHA256SUMS, not one"
  cat "$tmp/match"
}

fetch() {
  url="$base/$1/releases/latest/download"
  note "downloading $2"
  curl -fL --proto-redir =https --progress-bar -o "$tmp/$2" "$url/$2" || die "$1: could not download $url/$2"
  got="$(shasum -a 256 "$tmp/$2" | cut -d' ' -f1)"
  [ -n "$got" ] && [ "$got" = "$3" ] || die "$2 does not match $url/SHA256SUMS (wanted $3, got ${got:-nothing})"
}

main() {
  set -eu
  mode=archive
  case "$#:${1-}" in
    0:) ;;
    1:--pkg) mode=pkg ;;
    *) usage ;;
  esac
  base="${MAVERGREEN_RELEASES:-https://github.com/Mavergreen}"
  root="${MAVERGREEN_INSTALL_ROOT-}"

  case "$(uname -s)" in Darwin) ;; *) die "only macOS is supported" ;; esac
  osver="$(sw_vers -productVersion 2>/dev/null || :)"
  case "$osver" in
    10.9.[5-9]|10.9.[1-9][0-9]*) ;;
    *) die "Mac OS X 10.9.5 is required; this Mac runs ${osver:-an unknown version}" ;;
  esac
  case "$(uname -m)" in x86_64|amd64) ;; *) die "unsupported arch: $(uname -m)" ;; esac
  if [ "$mode" = archive ]; then
    case "${HOME-}" in /*[!/.]*) ;; *) die "HOME must be an absolute path other than / (it is '${HOME-}')" ;; esac
    # spec: tree/libexec/junie/lib.sh ju_data_home -- the launcher looks for current in the same place
    case "${XDG_DATA_HOME-}" in
      /*) share="$XDG_DATA_HOME/junie" ;;
      *) share="$HOME/.local/share/junie" ;;
    esac
    link="$HOME/.local/bin/junie"
  fi

  tmp="$(mktemp -d "${TMPDIR:-/tmp}/mavergreen-install.XXXXXX")" || die "could not create a temporary directory"
  trap 'rm -rf "$tmp"' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM

  plan=""
  # spec: tests/install-standalone-test.sh -- jdk-25 releases name their pkg jdk-<version>.pkg while the installed product directory is jdk25
  triples="recaulk:recaulk:recaulk binary-backports:binary-backports:binary-backports jdk25:jdk-25:jdk computer-use-macosx:computer-use-macosx:computer-use-macosx agent-command-shims:agent-command-shims:agent-command-shims"
  [ "$mode" = archive ] || triples="$triples junie:junie:junie"
  for triple in $triples; do
    short="${triple%%:*}"; rest="${triple#*:}"; repo="${rest%%:*}"; prefix="${rest#*:}"
    pick "$repo" "^$prefix-[0-9][0-9A-Za-z.+-]*\\.pkg\$" "$prefix-<version>.pkg" > "$tmp/pick"
    read -r want asset < "$tmp/pick"
    ver="${asset#"$prefix"-}"; ver="${ver%.pkg}"
    plist="$root/usr/local/mavergreen/$short/mavergreen.plist"
    have=""
    if [ -f "$plist" ]; then
      have="$(/usr/libexec/PlistBuddy -c 'Print :version' "$plist" 2>/dev/null || :)"
    fi
    if [ "$have" = "$ver" ]; then
      note "$short $ver is already installed"
      continue
    fi
    fetch "$repo" "$asset" "$want"
    plan="$plan $asset"
  done

  sa=""
  if [ "$mode" = archive ]; then
    pick junie '^junie-[0-9][0-9A-Za-z.+-]*-macos-x86_64\.tar\.gz$' "junie-<version>-macos-x86_64.tar.gz" > "$tmp/pick"
    read -r want asset < "$tmp/pick"
    ver="${asset#junie-}"; ver="${ver%-macos-x86_64.tar.gz}"
    dir="junie-$ver"
    if [ "$(readlink "$share/current" 2>/dev/null || :)" = "$dir" ] && [ -x "$share/$dir/bin/junie" ]; then
      note "junie $ver is already installed in $share"
    else
      fetch junie "$asset" "$want"
      sa="$asset"
    fi
  fi

  if [ -n "$plan" ]; then
    # platform: sudo -v wants a tty even when every command needs no password (verifypw=all)
    if ! sudo -n true 2>/dev/null; then
      note "installing needs an administrator's password"
      sudo -v || die "could not get administrator rights"
    fi
    for asset in $plan; do
      note "installing $asset"
      sudo /usr/sbin/installer -pkg "$tmp/$asset" -target / || die "installer failed on $asset"
    done
  fi

  if [ "$mode" = pkg ]; then
    [ -n "$plan" ] || note "everything is up to date"
    note "done. Open a new Terminal window, then run junie."
    return 0
  fi

  if [ -n "$sa" ]; then
    mkdir -p "$share" "$(dirname "$link")" || die "could not create $share"
    x="$(mktemp -d "$share/.install.XXXXXX")" || die "could not create a temporary directory in $share"
    # shellcheck disable=SC2064
    trap "rm -rf '$tmp' '$x'" EXIT
    tar -xzf "$tmp/$sa" -C "$x" || die "could not unpack $sa"
    [ -x "$x/$dir/bin/junie" ] || die "$sa holds no $dir/bin/junie"
    rm -rf "${share:?}/$dir"
    mv "$x/$dir" "$share/$dir"
    ln -s "$dir" "$x/current"
    # platform: 10.9's mv has neither -T nor -h, so perl's rename(2) swaps the link in one step
    perl -e 'rename($ARGV[0], $ARGV[1]) or die "$!\n"' "$x/current" "$share/current" \
      || die "could not point $share/current at $dir"
    for old in "$share"/junie-*; do
      [ "$old" = "$share/$dir" ] || rm -rf "$old"
    done
    note "installed junie $ver in $share/$dir"
  fi

  if [ -L "$link" ] || [ ! -e "$link" ]; then
    ln -s "$share/current/bin/junie" "$tmp/link"
    perl -e 'rename($ARGV[0], $ARGV[1]) or die "$!\n"' "$tmp/link" "$link" || die "could not link $link"
  else
    note "$link is not a link this installer made, so it is left alone; run $share/current/bin/junie"
  fi

  if [ -f "$root/usr/local/mavergreen/junie/mavergreen.plist" ]; then
    note "the junie pkg is also installed; its updater keeps it current, and install.sh --pkg updates it here"
  fi

  report_path "$share/current/bin/junie" "$link" "$share"
}

main "$@"

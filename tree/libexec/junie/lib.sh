#!/bin/sh
# platform: macOS-only -- shared helpers for the Junie for Mavericks launcher

ju_die() { echo "junie: $*" >&2; exit 1; }
ju_note() { echo "junie: $*" >&2; }

ju_resolve() {
  _ju_rp="$1"
  _ju_hops=0
  while [ -L "$_ju_rp" ]; do
    _ju_hops=$((_ju_hops+1))
    [ "$_ju_hops" -le 40 ] || ju_die "too many symlinks: $1"
    _ju_rt="$(readlink "$_ju_rp")"
    case "$_ju_rt" in
      /*) _ju_rp="$_ju_rt" ;;
      *) _ju_rp="$(dirname "$_ju_rp")/$_ju_rt" ;;
    esac
  done
  _ju_rd="$(CDPATH= cd -P "$(dirname "$_ju_rp")" 2>/dev/null && pwd -P)" || return 1
  printf '%s/%s\n' "$_ju_rd" "$(basename "$_ju_rp")"
}

ju_data_home() {
  case "${XDG_DATA_HOME-}" in
    /*) printf '%s\n' "$XDG_DATA_HOME" ;;
    *) printf '%s\n' "$HOME/.local/share" ;;
  esac
}

ju_init() {
  case "${HOME-}" in /*[!/.]*) ;; *) ju_die "HOME must be an absolute path other than / (it is '${HOME-}')" ;; esac
  _ju_p="$(ju_resolve "$1")" || exit 1
  _ju_d="$(dirname "$_ju_p")"
  JU_TREE="$(dirname "$_ju_d")"
  JU_MG="$(dirname "$JU_TREE")"
  JU_DATA_HOME="$(ju_data_home)/junie"
  JU_VERSIONS="$JU_DATA_HOME/versions"
  JU_STATE="$JU_DATA_HOME/state"
  JU_LINK="$HOME/.local/bin/junie"
  JU_UPDATE_INFO_URL="${JUNIE_UPDATE_INFO_URL:-https://raw.githubusercontent.com/JetBrains/junie/main/update-info.jsonl}"
}

# spec: shipyard SKILL.md "Standalone archive" -- name each required prefix whole so check-standalone-archive.sh can verify it against requires
ju_product_dir() {
  _ju_pdir_name="${1%%>=*}"
  if [ -d "$JU_TREE/deps/$_ju_pdir_name" ]; then
    printf '%s\n' "$JU_TREE/deps/$_ju_pdir_name"
  elif [ -f "$JU_MG/$_ju_pdir_name/mavergreen.plist" ]; then
    printf '%s\n' "$JU_MG/$_ju_pdir_name"
  else
    case "$_ju_pdir_name" in
      recaulk) printf '%s\n' "${MAVERGREEN_INSTALL_ROOT-}/usr/local/mavergreen/recaulk" ;;
      jdk25) printf '%s\n' "${MAVERGREEN_INSTALL_ROOT-}/usr/local/mavergreen/jdk25" ;;
      computer-use-macosx) printf '%s\n' "${MAVERGREEN_INSTALL_ROOT-}/usr/local/mavergreen/computer-use-macosx" ;;
      agent-command-shims) printf '%s\n' "${MAVERGREEN_INSTALL_ROOT-}/usr/local/mavergreen/agent-command-shims" ;;
      *) return 1 ;;
    esac
  fi
}

ju_is_version() {
  case "${1-}" in
    ''|*[!0-9.]*|.*|*.|*..*) return 1 ;;
  esac
  return 0
}

ju_ver_gt() {
  _ju_a="$1"; _ju_b="$2"
  while [ -n "$_ju_a" ] || [ -n "$_ju_b" ]; do
    _ju_fa="${_ju_a%%.*}"; _ju_fb="${_ju_b%%.*}"
    case "$_ju_a" in *.*) _ju_a="${_ju_a#*.}" ;; *) _ju_a="" ;; esac
    case "$_ju_b" in *.*) _ju_b="${_ju_b#*.}" ;; *) _ju_b="" ;; esac
    while :; do case "$_ju_fa" in 0?*) _ju_fa="${_ju_fa#0}" ;; *) break ;; esac; done
    while :; do case "$_ju_fb" in 0?*) _ju_fb="${_ju_fb#0}" ;; *) break ;; esac; done
    : "${_ju_fa:=0}" "${_ju_fb:=0}"
    [ "${#_ju_fa}" -gt "${#_ju_fb}" ] && return 0
    [ "${#_ju_fa}" -lt "${#_ju_fb}" ] && return 1
    while [ -n "$_ju_fa" ]; do
      _ju_da="${_ju_fa%"${_ju_fa#?}"}"; _ju_db="${_ju_fb%"${_ju_fb#?}"}"
      [ "$_ju_da" -gt "$_ju_db" ] && return 0
      [ "$_ju_da" -lt "$_ju_db" ] && return 1
      _ju_fa="${_ju_fa#?}"; _ju_fb="${_ju_fb#?}"
    done
  done
  return 1
}

# platform: 10.9 ships shasum and no sha256sum; Linux test hosts may have only sha256sum
ju_sha256() {
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | cut -d' ' -f1
  else
    sha256sum "$1" | cut -d' ' -f1
  fi
}

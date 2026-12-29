#!/bin/sh
# platform: macOS-only -- the launcher chooses and fetches Junie versions

ju_installed() {
  for _ju_f in "$JU_VERSIONS"/*.jar; do
    [ -f "$_ju_f" ] || continue
    _ju_n="${_ju_f##*/}"
    _ju_v="${_ju_n%.jar}"
    ju_is_version "$_ju_v" && printf '%s\n' "$_ju_v"
  done
  return 0
}

ju_newest() {
  _ju_best=""
  for _ju_c in $(ju_installed); do
    if [ -z "$_ju_best" ] || ju_ver_gt "$_ju_c" "$_ju_best"; then _ju_best="$_ju_c"; fi
  done
  [ -z "$_ju_best" ] || printf '%s\n' "$_ju_best"
}

ju_set_current() {
  _ju_ctmp="$JU_STATE/.current.$$"
  if printf '%s\n' "$1" > "$_ju_ctmp" && mv -f "$_ju_ctmp" "$JU_STATE/current"; then
    :
  else
    rm -f "$_ju_ctmp"
    ju_die "could not update $JU_STATE/current"
  fi
}

ju_choose() {
  mkdir -p "$JU_STATE" || ju_die "could not create $JU_STATE"
  _ju_pick=""

  if [ -n "${JUNIE_VERSION-}" ]; then
    ju_is_version "$JUNIE_VERSION" || ju_die "JUNIE_VERSION is not a valid version: $JUNIE_VERSION"
    _ju_pick="$JUNIE_VERSION"
  fi

  if [ -z "$_ju_pick" ] && [ -f "$JU_STATE/current" ]; then
    _ju_saved="$(tr -d '[:space:]' < "$JU_STATE/current")"
    if ju_is_version "$_ju_saved"; then _ju_pick="$_ju_saved"; fi
  fi

  [ -n "$_ju_pick" ] || _ju_pick="$(ju_newest)"

  if [ -z "$_ju_pick" ]; then
    _ju_pick="$(ju_latest)" || exit 1
    ju_fetch "$_ju_pick"
  elif [ ! -f "$JU_VERSIONS/$_ju_pick.jar" ]; then
    ju_fetch "$_ju_pick"
  fi

  ju_set_current "$_ju_pick"
  printf '%s\n' "$_ju_pick"
}

# spec: tests/launcher-test.sh -- intercept `junie update` so upstream's AutoUpdateService/ShimUpdater
#       never overwrite the launcher shim or install an unpatched app bundle.
ju_update() {
  mkdir -p "$JU_STATE" || ju_die "could not create $JU_STATE"
  _ju_target="$(ju_latest)" || exit 1
  if [ -f "$JU_VERSIONS/$_ju_target.jar" ]; then
    ju_set_current "$_ju_target"
    ju_note "Junie $_ju_target is already installed and patched."
  else
    ju_fetch "$_ju_target"
    ju_set_current "$_ju_target"
    ju_note "Junie updated to $_ju_target."
  fi
}

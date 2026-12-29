#!/bin/sh
# platform: macOS-only -- the environment Junie needs on Mac OS X 10.9

ju_json_escape() {
  printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'
}

ju_setup_mcp() {
  _ju_cum="$(ju_product_dir computer-use-macosx)" || ju_die "cannot locate computer-use-macosx"
  _ju_tmpl="$JU_TREE/share/junie/mcp/computer-use-macosx.json"
  [ -f "$_ju_tmpl" ] || ju_die "missing $_ju_tmpl"
  _ju_mcpdir="$JU_STATE/mcp"
  _ju_mcpout="$_ju_mcpdir/computer-use-macosx.json"
  mkdir -p "$_ju_mcpdir" || ju_die "could not create $_ju_mcpdir"
  _ju_esc="$(ju_json_escape "$_ju_cum")"
  _ju_mcptmp="$(mktemp "$_ju_mcpdir/.cum.XXXXXX")" || ju_die "could not create temp file in $_ju_mcpdir"
  JU_CUM_ESC="$_ju_esc" awk '{
    s = $0; k = "@computer-use-macosx@"; r = ENVIRON["JU_CUM_ESC"]
    while ((i = index(s, k)) > 0) {
      printf "%s%s", substr(s, 1, i - 1), r
      s = substr(s, i + length(k))
    }
    print s
  }' "$_ju_tmpl" > "$_ju_mcptmp" \
    || { rm -f "$_ju_mcptmp"; ju_die "could not render $_ju_tmpl"; }
  if [ -f "$_ju_mcpout" ] && cmp -s "$_ju_mcptmp" "$_ju_mcpout"; then
    rm -f "$_ju_mcptmp"
  else
    chmod 644 "$_ju_mcptmp" && mv -f "$_ju_mcptmp" "$_ju_mcpout" \
      || { rm -f "$_ju_mcptmp"; ju_die "could not write $_ju_mcpout"; }
  fi
  # spec: Junie McpOptionsGroup -- JUNIE_MCP_LOCATIONS adds folders merged before ~/.junie/mcp/mcp.json
  case ":${JUNIE_MCP_LOCATIONS-}:" in
    *":$_ju_mcpdir:"*) ;;
    *) JUNIE_MCP_LOCATIONS="${JUNIE_MCP_LOCATIONS:+$JUNIE_MCP_LOCATIONS:}$_ju_mcpdir" ;;
  esac
  export JUNIE_MCP_LOCATIONS
}

ju_setup_shims() {
  _ju_shims="$(ju_product_dir agent-command-shims)" || ju_die "cannot locate agent-command-shims"
  _ju_shim_env="$JU_TREE/share/junie/junie-env.sh"
  [ -f "$_ju_shim_env" ] || ju_die "missing $_ju_shim_env"
  AGENT_COMMAND_SHIMS_BIN="$_ju_shims/bin"
  export AGENT_COMMAND_SHIMS_BIN
  # spec: tests/launcher-test.sh -- Junie BashShellType runs non-interactive `bash -c`, which reads BASH_ENV
  if [ -n "${BASH_ENV-}" ] && [ "$BASH_ENV" != "$_ju_shim_env" ]; then
    MAVERGREEN_USER_BASH_ENV="$BASH_ENV"
    export MAVERGREEN_USER_BASH_ENV
  fi
  BASH_ENV="$_ju_shim_env"
  export BASH_ENV
}

ju_setup_env() {
  _ju_jdk="$(ju_product_dir jdk25)"
  if [ -x "$_ju_jdk/bin/java" ]; then
    JAVA_HOME="$_ju_jdk"
  elif [ -x "$_ju_jdk/Contents/Home/bin/java" ]; then
    JAVA_HOME="$_ju_jdk/Contents/Home"
  else
    ju_die "could not find bin/java in $_ju_jdk"
  fi
  export JAVA_HOME

  EJ_RUNNER_PWD="$PWD"
  JUNIE_DATA="$JU_DATA_HOME"
  JUNIE_SKIP_UPDATE_CHECK=1
  export EJ_RUNNER_PWD JUNIE_DATA JUNIE_SKIP_UPDATE_CHECK

  mkdir -p "$JUNIE_DATA" || :

  ju_setup_mcp
  ju_setup_shims

  _ju_e1="$JU_TREE/bin"
  _ju_e2="$JAVA_HOME/bin"
  _ju_rest=""
  _ju_oifs="$IFS"
  case "$-" in *f*) _ju_nf=1 ;; *) _ju_nf=0; set -f ;; esac
  IFS=:
  for _ju_pe in $PATH; do
    case "$_ju_pe" in "$_ju_e1"|"$_ju_e2") continue ;; esac
    _ju_rest="${_ju_rest:+$_ju_rest:}$_ju_pe"
  done
  IFS="$_ju_oifs"
  [ "$_ju_nf" -eq 1 ] || set +f
  PATH="$_ju_e1:$_ju_e2${_ju_rest:+:$_ju_rest}"
  export PATH

  return 0
}

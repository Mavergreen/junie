#!/bin/sh
# platform: macOS-only -- the environment Junie needs on Mac OS X 10.9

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

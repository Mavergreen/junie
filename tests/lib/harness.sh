# platform: host-agnostic
# spec: tests/* -- minimal test harness helpers for Junie for Mavericks

H_REPO="$(cd "$(dirname "$0")/.." && pwd)"
H=""

h_setup() {
  H="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/junie-test.XXXXXX")" && pwd -P)"
  trap 'h_cleanup' EXIT
  export HOME="$H/home"
  mkdir -p "$HOME"
  unset XDG_DATA_HOME JUNIE_VERSION JUNIE_UPDATE_INFO_URL MAVERGREEN_INSTALL_ROOT
}

h_cleanup() {
  [ -z "$H" ] || rm -rf "$H"
}

h_fail() {
  echo "FAIL: $*" >&2
  exit 1
}

h_assert_eq() {
  [ "$1" = "$2" ] || h_fail "$3: expected '$2', got '$1'"
}

h_assert_contains() {
  case "$1" in
    *"$2"*) ;;
    *) h_fail "$3: expected output to contain '$2', got: $1" ;;
  esac
}

h_assert_not_contains() {
  case "$1" in
    *"$2"*) h_fail "$3: expected output not to contain '$2', got: $1" ;;
    *) ;;
  esac
}

h_sha256() {
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | cut -d' ' -f1
  else
    sha256sum "$1" | cut -d' ' -f1
  fi
}

h_done() {
  echo "OK"
}

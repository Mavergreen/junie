#!/bin/sh
# platform: macOS-only -- sourced through BASH_ENV by non-interactive bash 3.2 commands Junie runs on Mac OS X 10.9

# spec: agent-command-shims share/agent-command-shims/env.sh -- the launcher exports AGENT_COMMAND_SHIMS_BIN;
#       without it, locate the shims under deps/ (if bundled) or beside junie's tree.
__ju_bin="${AGENT_COMMAND_SHIMS_BIN-}"
if [ -z "$__ju_bin" ]; then
  __ju_t="${BASH_ENV%/share/junie/junie-env.sh}"
  if [ -d "$__ju_t/deps/agent-command-shims" ]; then
    __ju_bin="$__ju_t/deps/agent-command-shims/bin"
  else
    __ju_bin="${__ju_t%/*}/agent-command-shims/bin"
  fi
fi
__ju_e="${__ju_bin%/bin}/share/agent-command-shims/env.sh"
if [ -f "$__ju_e" ] && [ -r "$__ju_e" ]; then
  if [ -n "${AGENT_COMMAND_SHIMS_BIN-}" ]; then
    . "$__ju_e"
  else
    AGENT_COMMAND_SHIMS_BIN="$__ju_bin"
    . "$__ju_e"
    unset AGENT_COMMAND_SHIMS_BIN
  fi
fi
unset __ju_bin __ju_t __ju_e

if [ -z "${__ju_chaining-}" ] && [ -n "${MAVERGREEN_USER_BASH_ENV-}" ] && [ -f "$MAVERGREEN_USER_BASH_ENV" ] && [ -r "$MAVERGREEN_USER_BASH_ENV" ]; then
  __ju_chaining=1
  . "$MAVERGREEN_USER_BASH_ENV"
  unset __ju_chaining
fi

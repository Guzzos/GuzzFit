#!/usr/bin/env bash
# Source this file to configure user-space Swift 6.1 and SQLite3 sysroot on Debian 12.
# Usage: source scripts/linux_swift_env.sh

if [ -d "${HOME}/.local/swift/usr/bin" ]; then
  export PATH="${HOME}/.local/swift/usr/bin:${PATH}"
fi

if [ -d "${HOME}/.local/bin" ]; then
  case ":${PATH}:" in
    *":${HOME}/.local/bin:"*) ;;
    *) export PATH="${HOME}/.local/bin:${PATH}" ;;
  esac
fi

if [ -d "${HOME}/.local/sysroot/usr/include" ]; then
  export C_INCLUDE_PATH="${HOME}/.local/sysroot/usr/include${C_INCLUDE_PATH:+:${C_INCLUDE_PATH}}"
fi

if [ -d "${HOME}/.local/sysroot/usr/lib/x86_64-linux-gnu" ]; then
  export LIBRARY_PATH="${HOME}/.local/sysroot/usr/lib/x86_64-linux-gnu${LIBRARY_PATH:+:${LIBRARY_PATH}}"
  export PKG_CONFIG_PATH="${HOME}/.local/sysroot/usr/lib/x86_64-linux-gnu/pkgconfig${PKG_CONFIG_PATH:+:${PKG_CONFIG_PATH}}"
fi

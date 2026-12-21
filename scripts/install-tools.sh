#!/bin/sh
# Installs the pinned Roblox toolchain on a Linux x86_64 CI runner.
# Locally: brew install rojo luau stylua selene
set -eu
ROJO=7.8.1
LUAU=0.751
STYLUA=2.7.0
SELENE=0.33.0

bin="$HOME/.local/bin"
tmp="$(mktemp -d)"
mkdir -p "$bin"

fetch() { # repo tag asset
	gh release download "$2" -R "$1" -p "$3" -D "$tmp" --clobber
	unzip -oq "$tmp/$3" -d "$bin"
}
fetch rojo-rbx/rojo "v$ROJO" "rojo-$ROJO-linux-x86_64.zip"
fetch luau-lang/luau "$LUAU" "luau-ubuntu.zip"
fetch JohnnyMorganz/StyLua "v$STYLUA" "stylua-linux-x86_64.zip"
fetch Kampfkarren/selene "$SELENE" "selene-$SELENE-linux.zip"
chmod +x "$bin"/*
rm -rf "$tmp"

if [ -n "${GITHUB_PATH:-}" ]; then
	echo "$bin" >> "$GITHUB_PATH"
fi

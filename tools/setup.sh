#!/usr/bin/env bash
# Puts the tools from rokit.toml in .bin. Works on GitHub and in a Claude cloud session, where Rokit itself can't reach GitHub's API.
set -euo pipefail
cd "$(dirname "$0")/.."; mkdir -p .bin
ver() { sed -n "s/^$1 = \".*@\(.*\)\"/\1/p" rokit.toml; }
get() { # name, version, address
  [ "$(cat ".bin/$1.version" 2>/dev/null)" = "$2" ] && return
  curl -sSfL --retry 3 -o ".bin/$1.zip" "https://github.com/$3"; unzip -qo ".bin/$1.zip" -d .bin; rm ".bin/$1.zip"; chmod +x ".bin/$1"; echo "$2" > ".bin/$1.version"; echo "got $1 $2"
}
v=$(ver rojo); get rojo "$v" "rojo-rbx/rojo/releases/download/v$v/rojo-$v-linux-x86_64.zip"
v=$(ver lune); get lune "$v" "lune-org/lune/releases/download/v$v/lune-$v-linux-x86_64.zip"
v=$(ver selene); get selene "$v" "Kampfkarren/selene/releases/download/$v/selene-$v-linux.zip"
v=$(ver stylua); get stylua "$v" "JohnnyMorganz/StyLua/releases/download/v$v/stylua-linux-x86_64.zip"
v=$(ver luau-lsp); get luau-lsp "$v" "JohnnyMorganz/luau-lsp/releases/download/$v/luau-lsp-linux-x86_64.zip"
[ "$(cat .bin/types.version 2>/dev/null)" = "$v" ] || { curl -sSfL --retry 3 -o .bin/roblox.d.luau "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/$v/scripts/globalTypes.d.luau"; echo "$v" > .bin/types.version; }

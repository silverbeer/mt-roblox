#!/bin/sh
# Test, then build the place file that Roblox Studio opens.
set -e
cd "$(dirname "$0")"
luau tests/run.luau
mkdir -p build
rojo build -o build/mt-roblox.rbxlx
echo "Built $(pwd)/build/mt-roblox.rbxlx"

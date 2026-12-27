#!/bin/sh
# Measures the strength of every card. Takes about a minute.
set -e
cd "$(dirname "$0")/.."
dir="$(mktemp -d)"
cp Tests/balance.swift "$dir/main.swift"
swiftc -O -o "$dir/balance" OLYMPUS/CardType.swift OLYMPUS/GameEngine.swift OLYMPUS/AIPlayer.swift "$dir/main.swift"
"$dir/balance" "$@"

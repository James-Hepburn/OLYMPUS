#!/bin/sh
# Measures the difficulty of every Labour. Takes about a minute.
set -e
cd "$(dirname "$0")/.."
dir="$(mktemp -d)"
cp Tests/labours.swift "$dir/main.swift"
swiftc -O -o "$dir/labours" OLYMPUS/CardType.swift OLYMPUS/GameEngine.swift OLYMPUS/AIPlayer.swift OLYMPUS/Progress.swift OLYMPUS/Labour.swift OLYMPUS/League.swift OLYMPUS/Shop.swift "$dir/main.swift"
"$dir/labours" "$@"

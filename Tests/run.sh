#!/bin/sh
# Builds the UI-free part of the game for macOS and runs its tests.
set -e
cd "$(dirname "$0")/.."
out="$(mktemp -d)/olympus-tests"
swiftc -O -o "$out" OLYMPUS/CardType.swift OLYMPUS/GameEngine.swift OLYMPUS/AIPlayer.swift OLYMPUS/Guide.swift OLYMPUS/Progress.swift OLYMPUS/Labour.swift OLYMPUS/League.swift OLYMPUS/Shop.swift OLYMPUS/Player.swift OLYMPUS/MultiplayerManager.swift Tests/main.swift
"$out"

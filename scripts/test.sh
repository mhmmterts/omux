#!/bin/zsh
# Runs the suite in parallel: XCTest gives each class its own process, which halves the wall
# clock on this machine (59s serial, 30s parallel, measured 2026-12-22). Arguments are passed
# through, so `scripts/test.sh --filter ChangesTests` works as it does with `swift test`.
set -e
exec swift test --package-path "$(dirname "$0")/.." --parallel "$@"

#!/bin/sh
# Builds the mod into dist/tennis-anyone.
set -e
cd "$(dirname "$0")"
RUSTFLAGS="--remap-path-prefix=$PWD=tennis-anyone --remap-path-prefix=${CARGO_HOME:-$HOME/.cargo}=cargo --remap-path-prefix=${RUSTUP_HOME:-$HOME/.rustup}=rustup" cargo build --release --locked
rm -rf dist && mkdir -p dist/tennis-anyone
cp -r "${CARGO_TARGET_DIR:-target}/release/libtennis_anyone.so" mod.toml icon.svg README.md LICENSE-TENNIS.txt LICENSE-VISE.txt LICENSE-pengvin-mod.txt LICENSE-GPL-3.0.txt scripts mods dist/tennis-anyone/
echo "done: dist/tennis-anyone"

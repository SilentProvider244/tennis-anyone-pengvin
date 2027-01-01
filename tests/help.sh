#!/bin/sh
# The overview of the controls with the real ui_kit: help.sh COUNTER FOLDER-OF-VISE/scripts/lib
set -e
H=$(cd "$(dirname "$0")/.." && pwd); D=$(mktemp -d); trap 'rm -rf "$D"' EXIT
cp "$2"/*.luau "$D/"; cp "$H/scripts/lib/tennis_help.luau" "$H/tests/help.luau" "$D/"
"$1" "$D" "$D/help.luau"

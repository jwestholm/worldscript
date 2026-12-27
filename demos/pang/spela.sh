#!/bin/bash
# PANG! i ett fönster med dukens form (90 x 70 cm). Vänsterklick skjuter,
# klick eller Enter går vidare från fakturan. Esc: menyn. --debug visar debugtexten.
cd "$(dirname "$0")/../.." || exit 1
exec godot4 --path . --resolution 900x700 -- --demo res://demos/pang/demo.json "$@"

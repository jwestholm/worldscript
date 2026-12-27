#!/bin/bash
# PANG! i ett fönster. Vänsterklick skjuter, höger musknapp + mus tittar runt,
# klick eller Enter går vidare från fakturan. Esc: menyn.
cd "$(dirname "$0")/../.." || exit 1
exec godot4 --path . -- --demo res://demos/pang/demo.json "$@"

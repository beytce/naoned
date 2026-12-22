#!/usr/bin/env bash
# Tous les tests, répartis sur quatre moteurs lancés ensemble. Code de sortie 1 si l'un échoue.
cd "$(dirname "$0")/.."
OUT="$(mktemp -d)"
for i in 1 2 3 4; do
	timeout 280 godot --headless -s tests/run_tests.gd -- $i/4 > "$OUT/$i.txt" 2>&1 &
	PIDS[$i]=$!
done
BAD=0
for i in 1 2 3 4; do
	wait "${PIDS[$i]}" || BAD=1
	grep -E "✗|vérifications|SCRIPT ERROR|SHADER ERROR|Parse Error|^ +at: .*gd:| — [0-9.]+ s" "$OUT/$i.txt" || { echo "partie $i : rien"; BAD=1; }
done
rm -rf "$OUT"
exit $BAD

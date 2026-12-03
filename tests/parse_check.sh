#!/usr/bin/env bash
# Syntax check of every script in sql/ using SET PARSEONLY ON (no tables or data needed).
# Usage: tests/parse_check.sh [sqlcmd connection args]   e.g. tests/parse_check.sh -S localhost -E -C
# In CI: tests/parse_check.sh -S localhost -U sa -P "$SA_PASSWORD" -C
fail=0
for f in sql/*.sql; do
  out=$( { echo "SET PARSEONLY ON;"; echo "GO"; cat "$f"; } | sqlcmd "$@" -b -h -1 2>&1 )
  rc=$?
  if [ $rc -ne 0 ]; then
    echo "FAIL $f (exit $rc)"; echo "$out" | head -5; fail=1
    # visible as a public annotation in GitHub Actions
    [ -n "$GITHUB_ACTIONS" ] && echo "::error file=$f::exit $rc: $(echo "$out" | head -3 | tr '
' ' ')"
  else echo "ok   $f"; fi
done
exit $fail

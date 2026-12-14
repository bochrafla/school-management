#!/bin/sh
# Parses every Dart file with the real Dart parser (works without Flutter or pub packages).
# Usage: PATH=/path/to/dart/bin:$PATH sh tool/check_syntax.sh
TMP=$(mktemp -d)
cp -r lib test "$TMP"/ 2>/dev/null
cd "$TMP"
OUT=$(dart format --output=none lib test 2>&1)
if echo "$OUT" | grep -q -E "Could not format|Unhandled|Failed"; then
  echo "$OUT" | grep -v "^Changed" | head -40
  echo "SYNTAX ERRORS FOUND"; exit 1
fi
echo "syntax OK: $(find lib test -name '*.dart' | wc -l) files parsed"

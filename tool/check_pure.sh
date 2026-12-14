#!/bin/sh
# Type-checks (dart analyze) and runs every module that has no Flutter/package dependency.
# Usage: PATH=/path/to/dart/bin:$PATH sh tool/check_pure.sh
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
TMP=$(mktemp -d)
mkdir -p "$TMP/lib" "$TMP/bin"
for f in core/l10n/strings.dart core/l10n/arabic_format.dart core/utils/digits.dart core/utils/iso_date.dart core/utils/arabic_search.dart core/utils/month_series.dart \
         core/errors/app_exception.dart core/constants/business_rules.dart domain data/models.dart data/database/seed/quran_seed_data.dart; do
  mkdir -p "$TMP/lib/$(dirname "$f")"; cp -r "$ROOT/lib/$f" "$TMP/lib/$(dirname "$f")/"
done
cp "$ROOT/tool/pure_tests.dart" "$TMP/bin/pure_tests.dart"
cat > "$TMP/pubspec.yaml" << 'Y'
name: omar_quran_school
publish_to: none
environment:
  sdk: ^3.0.0
Y
cd "$TMP"
dart pub get --offline >/dev/null 2>&1 || dart pub get >/dev/null
dart analyze --fatal-infos --fatal-warnings . && dart run bin/pure_tests.dart

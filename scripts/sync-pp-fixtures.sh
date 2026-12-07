#!/usr/bin/env bash
# Copies the Peta Petualangan shared files from the backend, byte for byte, and
# prints their hashes. After a change, update ppFixtureSha256 in
# test/features/peta_petualangan/fixtures_pin_test.dart (and the Go pin map).
set -euo pipefail
cd "$(dirname "$0")/.."
src="${1:-../arunika-backend/petualangan}"

mkdir -p test/fixtures/pp assets/pp
for f in validator_fixtures clue_filter_fixtures doc_fixtures svg_fixtures merge_fixtures; do
  cp "$src/testdata/$f.json" "test/fixtures/pp/$f.json"
done
cp "$src/clue_filter_words.json" assets/pp/clue_filter_words.json

shasum -a 256 test/fixtures/pp/*.json assets/pp/clue_filter_words.json

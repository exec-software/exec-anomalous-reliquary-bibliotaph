#!/usr/bin/env bash
# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
source "$(dirname "$0")/../scripts/environment.sh"
cd "$root"
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
printf 'A\0B' >"$fixture/zero.dat"
printf '\xff' >"$fixture/broken.dat"
ln -s 'Café.md' "$fixture/link.md"
head -c 131073 /dev/zero | tr '\000' x >"$fixture/huge.txt"
for test in outline documents library search plugins wiring; do
  "$NILCOMPILER" -q --no-bundle --sdk-path "$NIL_SDK/nilstd" -I code -I "$void/imports" \
    -o "$out/$test.nil" "tests/${test}_probe.ny"
  "$NIL_SDK/nilinterpreter" --no-ai --strict-bounds "$out/$test.nil" -- "$fixture" "$root/code/assistant_graph.hvb"
done
bash tests/diagnostics.sh
PYTHONPATH="$NIL_SDK/hive.zip" python3 -B scripts/assistant_graph.py --check
python3 -B tests/assistant.py "$NIL_SDK"
./bibliotaph check examples/interval.ny
./bibliotaph check code/outline.matrix
./bibliotaph check code/assistant_graph.hvb
./bibliotaph check code/main.ny
if [[ ${BIBLIOTAPH_GUEST_TEST:-0} == 1 ]]; then
  ./bibliotaph targets --boot
else
  ./bibliotaph targets
fi
if [[ ${BIBLIOTAPH_GUI_TEST:-0} == 1 ]]; then
  xvfb-run -a sh -c 'BIBLIOTAPH_TEST_DISPLAY="$DISPLAY" python3 -B tests/desktop.py'
fi

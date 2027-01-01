#!/usr/bin/env bash
# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
source "$(dirname "$0")/environment.sh"
cd "$root"
[[ -x $NILCOMPILER && -d $NIL_SDK/nilstd ]] || { echo 'Set NIL_SDK to the absolute path of a flat NIL SDK.' >&2; exit 1; }
grep -q '^public choose-folder ' "$NIL_SDK/nilstd/ui/package.matrix" || {
  echo 'Use the folder-capable NIL SDK pinned in docs/development.md.' >&2
  exit 1
}
[[ -x $DIMENSION_DIR/dimension && -x $DIMENSION_FOLDER_DIR/dimension ]] || { echo 'Run ./bibliotaph deps first.' >&2; exit 1; }
mkdir -p "$out"
stage=$(mktemp -d "$void/.stage.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
"$DIMENSION_DIR/dimension" stage "$stage/imports" anomalous.application anomalous.editor anomalous.wiring
# The editor and folder API are published from separate Dimension revisions.
# Stage each independently. Publish one root for both nilbuild and Check.
"$DIMENSION_FOLDER_DIR/dimension" stage "$stage/pickers" anomalous.folder anomalous.html
for name in folder html; do
  cp "$stage/pickers/anomalous/$name.ny" "$stage/imports/anomalous/"
  cp "$stage/pickers/manifests/anomalous.$name.nildata" "$stage/imports/manifests/"
done
cp -R "$NILWEB_SRC/nilweb" "$NILWEBVIEW_SRC/nilwebview" "$stage/imports/"
if [[ -d $void/imports ]]; then mv -T "$void/imports" "$stage/previous"; fi
mv -T "$stage/imports" "$void/imports"
python3 -B scripts/surface.py "$out/editor.html"
"$NIL_SDK/nilbuild" build --project nil.project.nildata --sdk "$NIL_SDK" --target vm --no-bundle >"$out/build.log" 2>&1 || { cat "$out/build.log" >&2; exit 1; }
echo "Built Bibliotaph for the NIL VM."
if [[ ${1:-} == test ]]; then
  "$DIMENSION_DIR/dimension" reactor "$root/code/bibliotaph.nildata"
  "$DIMENSION_DIR/dimension" palette "$root/code/bibliotaph.nildata" editor
  "$DIMENSION_DIR/dimension" palette "$root/code/bibliotaph.nildata" neuron
  bash tests/run.sh
fi

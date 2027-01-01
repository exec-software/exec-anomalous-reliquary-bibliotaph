#!/usr/bin/env bash
# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
sdk=$(cd "${NIL_SDK:-$root/.execute/djinn-runtime/nil-sdk}" && pwd)
export NILCOMPILER="$sdk/nilcompiler"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
"$NILCOMPILER" -q --no-bundle -I "$root/code" -o "$work/tests.nil" "$root/tests/check_probe.ny"
cd "$work"
cat > trap-compiler <<'SH'
#!/bin/sh
touch invoked
echo '{"schema":"unknown"}'
SH
chmod +x trap-compiler
cat > '-demo $(touch invoked-by-shell).ny' <<'NY'
module demo
import nil.std.io
fn main() -> i32
  write_text("ran", "unexpected").unwrap()
  return 0
end fn
NY
printf 'module hello\n# 再见 🌙\nfn main() -> i32\n  return missing\nend fn\n' > bad.ny
printf 'module broken\npub fn number() -> i32\n  return misspelled\nend fn\n' > broken.ny
printf 'module consumer\nimport broken\nfn main() -> i32\n  return broken::number()\nend fn\n' > consumer.ny
printf 'book demo\nmain returns number begin paragraph\n  give 0\nend paragraph\n' > good.matrix
cp good.matrix good.mat
mkdir 'SDK imports'
export BIBLIOTAPH_IMPORTS="$PWD/SDK imports"
printf 'module utilities\npub fn answer() -> i32\n  return 42\nend fn\n' > 'SDK imports/utilities.ny'
printf 'module client\nimport utilities\nfn main() -> i32\n  return utilities::answer()\nend fn\n' > imports.NY
printf 'book test\n' > bad.matrix
printf '\xff' > invalid.hvb
printf '\x12\xf4\x01' > truncated.hvb
: > empty.hvb
truncate -s 1025 large.hvb
truncate -s 1048577 huge.hvb
ln -s invalid.hvb link.hvb
"$sdk/nilinterpreter" --no-ai --strict-bounds "$work/tests.nil" -- "$root/code/assistant_graph.hvb"

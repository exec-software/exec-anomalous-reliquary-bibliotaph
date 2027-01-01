#!/usr/bin/env bash
# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
source "$(dirname "$0")/environment.sh"
fail() { printf 'Bibliotaph targets: %s\n' "$*" >&2; exit 1; }
mode=${1:-}
if (( $# > 1 )) || [[ -n $mode && $mode != --elf && $mode != --boot ]]; then
  fail 'Usage: bibliotaph targets [--elf | --boot]'
fi
kit=$DIMENSION_DIR/dimension
[[ -x $kit ]] || fail 'Run ./bibliotaph deps first.'
for tool in nilcompiler nilassembler nilinterpreter nillinker; do
  [[ -x $NIL_SDK/$tool ]] || fail "Set NIL_SDK to a flat LLVM SDK containing $tool."
done
if [[ -n $mode ]]; then
  [[ -d ${ANOMALOUS_ROOT:-} ]] || fail 'Set ANOMALOUS_ROOT to a trusted OS source tree.'
  export ANOMALOUS_ROOT
  ANOMALOUS_ROOT=$(cd "$ANOMALOUS_ROOT" && pwd -P)
  source "$DIMENSION_DIR/code/kit/vessel-profile.sh"
  vessel=$(dimension_vessel_source)
  profile=$(dimension_verify_profile "$vessel")
  if [[ $mode == --boot ]]; then
    [[ -f $ANOMALOUS_ROOT/tools/xtask/src/ny_vessel_artifact/console.rs ]] ||
      fail 'This OS source tree lacks the console vessel image builder.'
  fi
fi
mkdir -p "$out"
stage=$(mktemp -d "$void/.targets.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
# Both compilers see the same snapshot, with no desktop imports on the guest.
mkdir "$stage/guest"
cp "$root/code/guest/routes.ny" "$root/tests/guest/checks.ny" "$stage/guest/"
cp "$root"/tests/guest/{host,vessel}.ny "$stage/"
printf 'neuron.links\npreview.content\nseparate\nLF\n' >"$stage/expected"
"$NILCOMPILER" -q --no-bundle -I "$stage" -I "$NIL_SDK" -o "$stage/host.nil" "$stage/host.ny"
"$NIL_SDK/nilinterpreter" --no-ai --strict-bounds "$stage/host.nil" >"$stage/vm.txt"
cmp "$stage/expected" "$stage/vm.txt"
"$NIL_SDK/nilassembler" -o "$stage/host.o" "$stage/host.nil" >/dev/null
"$NIL_SDK/nillinker" -o "$stage/routes-linux" "$stage/host.o" >/dev/null
"$stage/routes-linux" >"$stage/linux.txt"
cmp "$stage/vm.txt" "$stage/linux.txt"
echo 'Linux VM and native policy checks passed.'
"$kit" build "$stage/vessel.ny" "$stage/routes-anomalous.o" anomalous.rite
publish_targets() {
  mv -fT "$stage/routes-linux" "$out/routes-linux"
  mv -fT "$stage/routes-anomalous.o" "$out/routes-anomalous.o"
  echo "Built freestanding Anomalous x86-64 object at $out/routes-anomalous.o"
}
if [[ -z $mode ]]; then publish_targets; exit 0; fi

# Dimension's C/C++ linker adds a second Ny entry. Keep Ny's own __ny_entry
# and publish the actual user main under the OS console ABI's global name.
objcopy --redefine-sym __ny_user_main=anomalous_main --globalize-symbol=anomalous_main \
  "$stage/routes-anomalous.o" "$stage/main.o"
nm -g --defined-only "$stage/main.o" >"$stage/symbols"
grep -q ' T anomalous_main$' "$stage/symbols" || fail 'Unexpected Ny main symbol.'
as --64 --fatal-warnings -o "$stage/entry.o" "$vessel/entry.S"
ld --build-id=none --fatal-warnings --no-undefined --orphan-handling=error \
  -nostdlib -static -z max-page-size=0x1000 -T "$vessel/vessel.ld" \
  -o "$stage/routes-anomalous.elf" "$stage/entry.o" "$stage/main.o" \
  "$NIL_SDK/nillib/native/libnilruntime_freestanding.a"
digest=$(sha256sum "$stage/routes-anomalous.elf" | cut -d' ' -f1)
echo "Linked $profile console vessel, sha256=$digest"
if [[ $mode == --boot ]]; then
  # xtask writes build/ and target/. Keep both in the disposable source copy.
  mkdir "$stage/os"
  tar -C "$ANOMALOUS_ROOT" --exclude=.git --exclude=.execute --exclude=target --exclude=build \
    -cf - .cargo Cargo.toml Cargo.lock rust-toolchain.toml boot crates kernel targets tools vessels |
    tar -C "$stage/os" -xf -
  unset CARGO_TARGET_DIR
  CARGO_NET_OFFLINE=true ANOMALOUS_ROOT="$stage/os" \
    "$kit" vessel-run --sha256 "$digest" "$stage/routes-anomalous.elf" >"$stage/anomalous.txt"
  cmp "$stage/linux.txt" "$stage/anomalous.txt"
  echo 'Anomalous QEMU console output matches Linux.'
  cat "$stage/anomalous.txt"
fi
publish_targets
mv -fT "$stage/routes-anomalous.elf" "$out/routes-anomalous.elf"

#!/usr/bin/env bash
# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/.."
deps=$PWD/.execute/djinn-void/deps
mkdir -p "$deps"
fetch_source() (
  local repo=$1 commit=$2 dest=$deps/$3
  if [[ ! -e $dest ]]; then
    tmp=$(mktemp -d "$deps/.checkout.XXXXXXXX")
    trap 'rm -rf -- "$tmp"' EXIT
    git -C "$tmp" init -q
    git -C "$tmp" remote add origin "https://github.com/exec-software/$repo.git"
    git -C "$tmp" fetch -q --depth=1 origin "$commit"
    git -C "$tmp" checkout -q --detach "$commit"
    mv -T "$tmp" "$dest"
  fi
  if [[ $(git -C "$dest" rev-parse HEAD) != "$commit" || -n $(git -C "$dest" status --porcelain) ]]; then
    echo "Expected a clean $repo at $commit. Move $dest aside and retry." >&2
    exit 1
  fi
)
fetch_source exec-anomalous-dimension 7fa0fddb3ae4b557bd29dc50e53d2347dbc0a54c dimension
fetch_source exec-anomalous-dimension 7eca60422f9fd2aa9630603369ad855969153563 folder
fetch_source exec-nilf-web ce0c89ba06169b061e9d910c97d866f34ee772fe web
fetch_source exec-nilf-webview 5714bc0d82906885cd9350fce27ededbb4035dd1 webview
cmake -S "$deps/webview" -B "$deps/provider" -DCMAKE_SKIP_RPATH=ON -DBUILD_TESTING=OFF -DCMAKE_BUILD_TYPE=Release
cmake --build "$deps/provider" --target nilwebview --parallel 2

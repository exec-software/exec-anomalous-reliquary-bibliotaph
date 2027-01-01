# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
void=$root/.execute/djinn-void
deps=$void/deps
out=$void/build
export NIL_SDK=${NIL_SDK:-"$root/.execute/djinn-runtime/nil-sdk"}
export NILCOMPILER="$NIL_SDK/nilcompiler"
dimension_revision=c71dfe2e0b695f1797ee22eb0d98ba2343f75130
export DIMENSION_DIR=${DIMENSION_DIR:-"$deps/dimension-$dimension_revision"}
export NILWEB_SRC=${NILWEB_SRC:-"$deps/web/src"}
export NILWEBVIEW_SRC=${NILWEBVIEW_SRC:-"$deps/webview/src"}
export NILWEBVIEW_PROVIDER=${NILWEBVIEW_PROVIDER:-"$deps/provider/native/libnilwebview.so"}
export BIBLIOTAPH_IMPORTS="$void/imports"
export BIBLIOTAPH_PLUGIN_DIR=${BIBLIOTAPH_PLUGIN_DIR:-"$root/plugins"}

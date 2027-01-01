# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
void=$root/.execute/djinn-void
deps=$void/deps
out=$void/build
export NIL_SDK=${NIL_SDK:-"$root/.execute/djinn-runtime/nil-sdk"}
export NILCOMPILER="$NIL_SDK/nilcompiler"
export DIMENSION_DIR=${DIMENSION_DIR:-"$deps/dimension"}
export DIMENSION_FOLDER_DIR=${DIMENSION_FOLDER_DIR:-"$deps/folder"}
export NILWEB_SRC=${NILWEB_SRC:-"$deps/web/src"}
export NILWEBVIEW_SRC=${NILWEBVIEW_SRC:-"$deps/webview/src"}
export NILWEBVIEW_PROVIDER=${NILWEBVIEW_PROVIDER:-"$deps/provider/native/libnilwebview.so"}
export BIBLIOTAPH_IMPORTS="$void/imports"
export BIBLIOTAPH_PLUGIN_DIR=${BIBLIOTAPH_PLUGIN_DIR:-"$root/plugins"}

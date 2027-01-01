# Bibliotaph

Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.

Bibliotaph includes the [Execute Starter Kit](https://github.com/exec-software/exec/tree/397eea4087c25cdfe61010ba1929245fa411f141)
and Djinn under the [MIT license](license). See [contributors](contributors.md).

# Notice

Djinn

Copyright MMVIII - MMXXVI Execute Software.  All rights reserved.

This product includes software developed by Execute Software and its
contributors.  See `contributors.md`.

Licensed under the MIT License.  See `license`.

## Third-party work

Djinn's project and package model is informed by **Nora**, Execute Software's
CMake project layer, from which the workspace-anchor and
tree-as-source-of-truth ideas are carried forward.

Djinn depends on, and is built with, the NIL Framework (Ny, Matrix, Goblin) and
Enigma, both Execute Software projects.

No third-party source is vendored into this repository.  Source fetched by the
managed pipeline into `.djinn/origin/` retains its own license, which is
recorded there and is not relicensed by this notice.

## Bibliotaph dependencies

It follows
[Lambda's design records in Antimatter](https://github.com/exec-software/exec-antimatter/tree/master/lambda/docs).
The NIL Framework, Dimension, NIL Web, NIL WebView and Beholdd are
separate Execute Software projects. GTK and WebKitGTK come from the host
distribution. Each dependency retains its own license.

The Hivemind file in the source tree is Bibliotaph's own request graph.
Its [builder](scripts/assistant_graph.py) is included for editing and
verification. The screenshots show the included demonstration files.

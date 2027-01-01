# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT
"""Bundle trusted controls without a file URL, network or application server."""
from pathlib import Path
import sys

root = Path(__file__).resolve().parents[1] / "code"
page = (root / "editor.html").read_text(encoding="utf-8")
for marker, assets in [("/* STYLE */", ["editor.css", "desk.css", "reader.css", "views.css", "plugins.css", "finder.css"]),
                       ("// SCRIPT", ["editor.js", "desk.js", "reader.js", "views.js", "plugins.js", "finder.js"])]:
    assert page.count(marker) == 1
    page = page.replace(marker, "\n".join((root / asset).read_text(encoding="utf-8") for asset in assets))
Path(sys.argv[1]).write_text(page, encoding="utf-8")

"""Writes the page with the logo, wave/index.html, next to the exported page.

It is the same page under another address: the engine and the game are loaded from the
folder above. The game shows the logo when the address ends in /wave/; see
ShareLink.is_wave_page.

Run: python tools/write_wave_page.py build/web
"""

import re
import sys
from pathlib import Path

# The game adds the year when it starts.
TITLE = "Wave Company – Hyvää uutta vuotta"


def replace_once(pattern, replacement, page):
    page, count = re.subn(pattern, lambda match: replacement, page)
    if count != 1:
        sys.exit(f"{pattern!r} was found {count} times in the exported page")
    return page


folder = Path(sys.argv[1])
page = (folder / "index.html").read_text(encoding="utf-8")
# Before anything that is loaded from a relative address.
page = replace_once(r"<head>", '<head>\n\t\t<base href="../">', page)
page = replace_once(r"<title>[^<]*</title>", f"<title>{TITLE}</title>", page)
page = replace_once(r'<meta property="og:title" content="[^"]*">',
                    f'<meta property="og:title" content="{TITLE}">', page)
(folder / "wave").mkdir(exist_ok=True)
(folder / "wave" / "index.html").write_text(page, encoding="utf-8", newline="\n")

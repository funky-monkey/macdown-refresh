#!/usr/bin/env python3
"""Generate the MacDown Refresh editor themes (sand, sepia, teal, xmas).

Each theme is a base hue family plus seeded random jitter, so the colours are
"random" but reproducible and stay in one spectrum. Accent colours are nudged
until they reach a readable contrast on the theme background.

Usage: Tools/gen_themes.py [output-dir]   (default: MacDown/Resources/Themes)
"""
import colorsys, os, random, sys

def hsl(h, s, l):
    r, g, b = colorsys.hls_to_rgb((h % 360) / 360, min(max(l, 0), 1), min(max(s, 0), 1))
    return "%02x%02x%02x" % (round(r * 255), round(g * 255), round(b * 255))

def lum(hexc):
    c = [int(hexc[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    c = [x / 12.92 if x <= 0.03928 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]

def contrast(a, b):
    la, lb = sorted((lum(a), lum(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)

def readable(h, s, l, bg, minimum, dark):
    """Move lightness away from the background until contrast >= minimum."""
    step = 0.01 if dark else -0.01
    while contrast(hsl(h, s, l), bg) < minimum and 0.02 < l < 0.98:
        l += step
    return hsl(h, s, l)

# name: (family hues for accents, bg HSL, fg HSL, dark?, seed)
THEMES = {
    "Sand Dune":      dict(hues=(38, 24, 52, 18, 62), bg=(42, .38, .92), fg=(30, .25, .22), dark=False),
    "Sand Storm":     dict(hues=(36, 22, 50, 14, 60), bg=(38, .22, .72), fg=(32, .30, .14), dark=False),
    "Sand Dusk":      dict(hues=(38, 26, 50, 16, 62), bg=(32, .16, .17), fg=(40, .30, .78), dark=True),
    "Sepia Parchment": dict(hues=(30, 18, 40, 10, 50), bg=(38, .45, .88), fg=(25, .35, .20), dark=False),
    "Sepia Cocoa":    dict(hues=(28, 18, 40, 10, 48), bg=(24, .28, .13), fg=(34, .38, .76), dark=True),
    "Teal Mist":      dict(hues=(176, 160, 190, 200, 150), bg=(172, .30, .94), fg=(185, .38, .18), dark=False),
    "Teal Lagoon":    dict(hues=(178, 160, 192, 205, 150), bg=(180, .34, .52), fg=(190, .50, .08), dark=False),
    "Teal Deep":      dict(hues=(176, 160, 190, 200, 150), bg=(184, .45, .10), fg=(172, .32, .80), dark=True),
    "Xmas Snow":      dict(hues=(352, 140, 44, 352, 140), bg=(200, .22, .97), fg=(150, .30, .14), dark=False),
    "Xmas Eve":       dict(hues=(352, 140, 44, 352, 140), bg=(150, .40, .08), fg=(120, .18, .86), dark=True),
}

def build(name, spec):
    rnd = random.Random(name)             # seeded: same output every run
    j = lambda v, a: v + rnd.uniform(-a, a)
    dark = spec["dark"]
    bh, bs, bl = spec["bg"]; fh, fs, fl = spec["fg"]
    bg = hsl(j(bh, 4), j(bs, .03), j(bl, .015))
    fg = readable(fh, j(fs, .03), j(fl, .02), bg, 7.0, dark)
    caret = readable(spec["hues"][0], .55, .55 if dark else .38, bg, 4.5, dark)
    def acc(i, s, l, mn=4.5):
        h = j(spec["hues"][i % len(spec["hues"])], 6)
        return readable(h, j(s, .06), j(l, .04), bg, mn, dark)
    sel_bg = hsl(j(spec["hues"][0], 5), .30, bl + (.10 if dark else -.10))
    c = {
        "heading": acc(0, .60, .62 if dark else .30),
        "emph":    acc(1, .65, .66 if dark else .34),
        "strong":  acc(2, .65, .64 if dark else .32),
        "bullet":  acc(3, .55, .62 if dark else .34),
        "link":    acc(4, .55, .64 if dark else .32),
        "image":   acc(2, .50, .62 if dark else .34),
        "entity":  acc(1, .45, .66 if dark else .38),
        "quote":   acc(0, .50, .68 if dark else .38),
        "muted":   readable(fh, .12, .55, bg, 3.0, dark),
    }
    out = []
    def block(key, **kv):
        out.append(key)
        out.extend("%s: %s" % (k.replace("_", "-"), v) for k, v in kv.items())
        out.append("")
    block("editor", foreground=fg, background=bg, caret=caret)
    block("editor-selection", foreground=fg, background=sel_bg)
    for h in ("H1", "H2", "H3", "H4", "H5", "H6"):
        block(h, foreground=c["heading"], font_style="bold")
    block("EMPH", foreground=c["emph"], font_style="italic")
    block("STRONG", foreground=c["strong"], font_style="bold")
    block("HRULE", foreground=c["muted"])
    block("LIST_BULLET", foreground=c["bullet"])
    block("LIST_ENUMERATOR", foreground=c["bullet"])
    for k in ("LINK", "AUTO_LINK_URL", "AUTO_LINK_EMAIL", "REFERENCE"):
        block(k, foreground=c["link"])
    block("IMAGE", foreground=c["image"])
    block("CODE", foreground=c["muted"])
    block("VERBATIM", foreground=c["muted"])
    block("HTML_ENTITY", foreground=c["entity"])
    block("COMMENT", foreground=c["muted"])
    block("BLOCKQUOTE", foreground=c["quote"])
    return "\n".join(out).rstrip() + "\n", fg, bg

if __name__ == "__main__":
    dest = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "MacDown", "Resources", "Themes")
    for name, spec in THEMES.items():
        text, fg, bg = build(name, spec)
        with open(os.path.join(dest, name + ".style"), "w") as f:
            f.write(text)
        print("%-16s bg #%s fg #%s contrast %.1f" % (name, bg, fg, contrast(fg, bg)))

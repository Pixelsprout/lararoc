# Builds the logo SVGs. Usage: python make_logo.py SpaceGrotesk[wght].ttf OUT_DIR
# The font is the variable Space Grotesk from github.com/google/fonts (OFL). It needs fontTools.
import sys
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen

font_path, out_dir = sys.argv[1], sys.argv[2]
font = instantiateVariableFont(TTFont(font_path), {"wght": 700})
glyphs = font.getGlyphSet()
cmap = font.getBestCmap()
hmtx = font["hmtx"]

SIZE = 60.0
SCALE = SIZE / font["head"].unitsPerEm
TRACK = -0.01 * SIZE
BASELINE = 72.0
TEXT_X = 104.0


def text_path(text, x):
    pen = SVGPathPen(glyphs)
    for ch in text:
        name = cmap[ord(ch)]
        glyphs[name].draw(TransformPen(pen, (SCALE, 0, 0, -SCALE, x, BASELINE)))
        x += hmtx[name][0] * SCALE + TRACK
    return pen.getCommands(), x


LIGHT = {"top_r": "#8257e5", "top_l": "#b79df7", "left_a": "#612bde", "left_b": "#4b3a80", "right_a": "#8257e5", "right_b": "#612bde"}
DARK = {"top_r": "#8a66de", "top_l": "#b79df7", "left_a": "#6c3bdc", "left_b": "#4b3a80", "right_a": "#8a66de", "right_b": "#6c3bdc"}


def mark(c):
    return (
        f'<polygon points="50,10 84.6,30 50,50" fill="{c["top_r"]}" stroke="{c["top_r"]}" stroke-width="0.5" stroke-linejoin="round"/>'
        f'<polygon points="50,10 50,50 15.4,30" fill="{c["top_l"]}" stroke="{c["top_l"]}" stroke-width="0.5" stroke-linejoin="round"/>'
        f'<polygon points="15.4,30 50,50 50,90" fill="{c["left_a"]}" stroke="{c["left_a"]}" stroke-width="0.5" stroke-linejoin="round"/>'
        f'<polygon points="15.4,30 50,90 15.4,70" fill="{c["left_b"]}" stroke="{c["left_b"]}" stroke-width="0.5" stroke-linejoin="round"/>'
        f'<polygon points="50,50 84.6,30 50,90" fill="{c["right_a"]}" stroke="{c["right_a"]}" stroke-width="0.5" stroke-linejoin="round"/>'
        f'<polygon points="84.6,30 84.6,70 50,90" fill="{c["right_b"]}" stroke="{c["right_b"]}" stroke-width="0.5" stroke-linejoin="round"/>'
    )


def svg(view_box, body, label):
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{view_box}" role="img" aria-label="{label}">'
        f"<title>{label}</title>{body}</svg>\n"
    )


def write(name, content):
    with open(f"{out_dir}/{name}", "w") as f:
        f.write(content)


write("laravel-roc-mark.svg", svg("10 5 80 90", mark(LIGHT), "laravel-roc"))
write("laravel-roc-mark-dark.svg", svg("10 5 80 90", mark(DARK), "laravel-roc"))

word, x = text_path("laravel", TEXT_X)
accent, x = text_path("-roc", x)
width = round(x - TRACK + 6, 1)
for name, colours, ink, accent_ink in [
    ("laravel-roc-wordmark.svg", LIGHT, "#1c1c21", "#7c38f5"),
    ("laravel-roc-wordmark-dark.svg", DARK, "#f2f2f5", "#9c7cea"),
]:
    body = mark(colours) + f'<path d="{word}" fill="{ink}"/><path d="{accent}" fill="{accent_ink}"/>'
    write(name, svg(f"10 5 {width - 10} 90", body, "laravel-roc"))

print("wordmark width", width)

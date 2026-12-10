"""The manager's shadow (entities/manager/manager.tscn, a Decal across the mat):
    python manager_shadow_tex.py <out.png>
The first design with its proportions put right (user: "I liked the original, but the proportions
were just not good"): a flat black shape with a nearly crisp edge, the jacket as a chamfered slab
running off toward the window (image top), a neck, a head, a hat brim and a dented crown at the
image bottom, toward the player. No arms, no legs, no props, no light round him.
What was wrong: the image was 280 x 520 on a 0.9 x 1.4 m decal (stretched a fifth wider), the
head was smaller than the hat's crown, the brim as wide as the shoulders and the neck as long as
the head. Now the image has the decal's shape (576 x 896) and he is drawn as an adult in a suit:
shoulders 2.6 heads wide, a short neck, a crown about as tall as the face under it. Decal 1.0 x 1.56 m.
"""
import sys
from PIL import Image, ImageDraw, ImageFilter

W, H, SS = 576, 896, 3
CX = W / 2
# Edge softness (gaussian sigma in px): nearly crisp, as the original was.
SOFT = 2.5
# Rows over which the jacket fades out at the window end, so the decal's box edge never shows
# while he slides in (at rest that end lies behind the window wall).
FADE = 90

img = Image.new("L", (W * SS, H * SS), 0)
d = ImageDraw.Draw(img)


def poly(points):
    """Points are (x from the centre line, y from the hat's end of the image), mirrored."""
    points = points + [(-x, y) for x, y in reversed(points)]
    d.polygon([((CX + x) * SS, y * SS) for x, y in points], fill=255)


def oval(y, rx, ry):
    d.ellipse([(CX - rx) * SS, (y - ry) * SS, (CX + rx) * SS, (y + ry) * SS], fill=255)


# Hat: a crown with a dent in its top, on a brim a little under twice the head's width.
poly([(0, 66), (32, 40), (64, 46), (78, 134), (0, 134)])
oval(136, 130, 22)
# Head and a short neck.
oval(180, 70, 74)
poly([(0, 226), (42, 226), (46, 276), (0, 276)])
# The jacket: sloped padded shoulders with a chamfered corner, the sides running to the window.
poly([(0, 264), (46, 264), (164, 292), (184, 320), (178, H), (0, H)])

alpha = img.resize((W, H), Image.LANCZOS).filter(ImageFilter.GaussianBlur(SOFT))
fade = Image.new("L", (W, H), 255)
fade.paste(Image.linear_gradient("L").resize((W, FADE)).transpose(Image.FLIP_TOP_BOTTOM), (0, H - FADE))
out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
out.putalpha(Image.composite(alpha, Image.new("L", (W, H), 0), fade))
# Drawn upright -> head toward the player: the image bottom is the decal's +Z.
out.transpose(Image.FLIP_TOP_BOTTOM).save(sys.argv[1])
print("wrote", sys.argv[1], out.size)

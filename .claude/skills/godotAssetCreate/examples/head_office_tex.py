# THE HEAD OFFICE lights atlas: <out>/head_office_albedo.png + head_office_emission.png
#   python head_office_tex.py <out dir> <Oswald.ttf>
# Layout (UV, v up), 512 px:
#   girders  u 0..0.5,  v 0..1      6 facets across u (one per tube side), a window per facet
#                                   every 1/24 of v, rivets between; ~1 in 5 desks dark
#   band     u 0.5..1,  v 0.875..1  cold sage/dark grey hazard stripes, grey plate with "HO-1" (no glow)
#   lens     u 0.5..0.75, v 0..0.25 cold green-white glass, ringed, lit low
#   reactor  u 0.75..1, v 0..0.25   cold blue-white, lit, brighter in the middle
#   steel    u 0.5..1,  v 0.25..0.5 plain dark sage girder paint (girder caps, no windows)
import sys, random
import numpy as np
from PIL import Image, ImageDraw, ImageFont

N = 512
OUT, FONT = sys.argv[1], sys.argv[2]
random.seed(11)
alb = np.zeros((N, N, 3)); emi = np.zeros((N, N, 3))
SAGE = np.array((0.40, 0.45, 0.41)); RIVET = np.array((0.16, 0.18, 0.17))
WIN = np.array((0.86, 0.91, 0.93)); DARK_WIN = np.array((0.10, 0.12, 0.12))


def px(u0, u1, v0, v1):
    return slice(int((1 - v1) * N), int((1 - v0) * N)), slice(int(u0 * N), int(u1 * N))


# girders
alb[px(0, 0.5, 0, 1)] = SAGE
fw = 0.5 / 6
for f in range(6):
    for r in range(24):
        v0 = r / 24
        lit = random.random() > 0.2
        s = px(f * fw + fw * 0.38, f * fw + fw * 0.62, v0 + 0.016, v0 + 0.026)   # thin window rows
        alb[s] = WIN if lit else DARK_WIN
        if lit:
            emi[s] = WIN
        rv = px(f * fw - 0.004 + (fw if f == 5 else 0) * 0, f * fw + 0.004, v0 + 0.036, v0 + 0.040)
        alb[rv] = RIVET
    alb[px(f * fw, f * fw + 0.003, 0, 1)] = RIVET * 1.2   # facet seam
alb[px(0.5, 1, 0.25, 0.5)] = SAGE

# lens: cold green-white glass, lit low (x the material's 2.2 it lands near 0.6) so it never blows out
# into a white disc facing the camera; faint concentric rings keep a texture on it
LENS_C = np.array((0.78, 0.95, 0.80))
ls = px(0.5, 0.75, 0, 0.25)
yy, xx = np.mgrid[ls[0], ls[1]]
ring = 0.85 + 0.15 * (((yy - ls[0].start) // 6) % 2)
alb[ls] = LENS_C[None, None, :] * 0.7 * ring[..., None]; emi[ls] = LENS_C[None, None, :] * 0.27 * ring[..., None]
# edge glow: one soft continuous cold band (never slots), brightest toward the tip (top of the rect)
es = px(0.5, 1, 0.5, 0.75)
yy, xx = np.mgrid[es[0], es[1]]
t = 1 - (yy - es[0].start) / (es[0].stop - es[0].start)
# the windows' cold pale white (cyan is reserved for research units)
# dark sage, lit low: closed, its rim peeks under the tips, and a pale strip there read as white crescents
glow = WIN[None, None, :] * (0.06 + 0.14 * t[..., None])
alb[es] = SAGE * 0.45; emi[es] = glow

# hazard band with the HO-1 plate
bs = px(0.5, 1, 0.875, 1)
yy, xx = np.mgrid[bs[0], bs[1]]
stripe = ((xx + yy) // 16) % 2 == 0
band = np.where(stripe[..., None], np.array((0.42, 0.48, 0.44)), np.array((0.15, 0.16, 0.16)))   # cold sage / dark grey, never B/W
alb[bs] = band
img = Image.fromarray((np.clip(alb, 0, 1) * 255).astype(np.uint8))
d = ImageDraw.Draw(img)
x0, y0 = int(0.66 * N), int(0.004 * N) + 2
x1, y1 = int(0.84 * N), int(0.125 * N) - 3
d.rectangle((x0, y0, x1, y1), fill=(118, 120, 118))
d.rectangle((x0 + 2, y0 + 2, x1 - 2, y1 - 2), outline=(20, 20, 22), width=2)
font = ImageFont.truetype(FONT, 44)
d.text(((x0 + x1) / 2, (y0 + y1) / 2 + 1), "HO-1", fill=(14, 14, 16), font=font, anchor="mm")
img.save(OUT + "/head_office_albedo.png")
Image.fromarray((np.clip(emi, 0, 1) * 255).astype(np.uint8)).save(OUT + "/head_office_emission.png")
print("ok")

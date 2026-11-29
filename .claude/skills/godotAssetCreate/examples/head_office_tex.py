# THE HEAD OFFICE lights atlas: <out>/head_office_albedo.png + head_office_emission.png
#   python head_office_tex.py <out dir> <Oswald.ttf>
# Layout (UV, v up), 512 px:
#   girders  u 0..0.5,  v 0..1      6 facets across u (one per tube side), a window per facet
#                                   every 1/24 of v, rivets between; ~1 in 5 desks dark
#   ticker   u 0.5..1,  v 0.875..1  grey ticker-tape paper, sprocket holes, punched dashes (no lettering, no glow)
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

# ticker tape (the emitter's paper feed): cold grey paper, sprocket holes along both edges, rows of punched
# dashes, no lettering and no glow. u runs along the tape, v across it.
bs = px(0.5, 1, 0.875, 1)
alb[bs] = np.array((0.62, 0.64, 0.61))
H = bs[0].stop - bs[0].start; X0 = bs[1].start; Y0 = bs[0].start
HOLE = np.array((0.07, 0.08, 0.08))
for x in range(X0 + 4, X0 + N // 2 - 4, 12):
    for y in (Y0 + 5, Y0 + H - 10):
        alb[y:y + 5, x:x + 5] = HOLE
tr = random.Random(5)
for row in range(5):
    y = Y0 + 17 + row * 7
    for x in range(X0 + 6, X0 + N // 2 - 10, 9):
        if tr.random() < 0.45:
            alb[y:y + 4, x:x + 6] = np.array((0.16, 0.17, 0.17))
img = Image.fromarray((np.clip(alb, 0, 1) * 255).astype(np.uint8))
img.save(OUT + "/head_office_albedo.png")
Image.fromarray((np.clip(emi, 0, 1) * 255).astype(np.uint8)).save(OUT + "/head_office_emission.png")
print("ok")
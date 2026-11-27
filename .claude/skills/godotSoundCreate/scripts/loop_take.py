"""Make a seamless loop from a steady take: drop `skip` s of its head (ElevenLabs loop takes still
fade in and out a little), keep `length` s, and crossfade the next `xfade` s over the start, so the
end runs straight into the start. Mono 16-bit wav in and out.

usage: loop_take.py <in.wav> <out.wav> [skip=0.3] [length=2.2] [xfade=0.4]
"""
import sys
import wave

import numpy as np

src, dst = sys.argv[1], sys.argv[2]
skip, length, xfade = (float(a) for a in (sys.argv[3:] + ["0.3", "2.2", "0.4"][len(sys.argv) - 3:])[:3])
with wave.open(src) as w:
    rate = w.getframerate()
    assert w.getnchannels() == 1 and w.getsampwidth() == 2, "mono 16-bit only"
    a = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float64)
s, n, x = int(skip * rate), int(length * rate), int(xfade * rate)
assert s + n + x <= len(a), "take too short for skip + length + xfade"
out = a[s:s + n].copy()
ramp = np.sin(np.linspace(0.0, np.pi / 2, x)) ** 2  # Equal-power-ish for correlated material.
out[:x] = a[s:s + x] * ramp + a[s + n:s + n + x] * (1.0 - ramp)
with wave.open(dst, "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(rate)
    w.writeframes(np.clip(out, -32768, 32767).astype(np.int16).tobytes())
print(f"{dst}: {n / rate:.2f}s loop")

"""Recreate the original synthesized score for the earlier Homelander intro.

Running this replaces tools/start_art/homelander/start_yarik_music.ogg with the old score.
To repack the current MK1 soundtrack, run python3 tools/make_start_packs.py homelander directly.

Written for this repository. Everything is made of sine waves and noise, there is no recording, no sample and no known melody in it.
The times are the ones of the pictures: 1.70 the tear runs down, 2.20 it comes apart, 3.40 the eyes open, 4.95 they are fully lit.

    pip install numpy scipy      (and ffmpeg)
    python3 tools/make_start_music.py"""
import os, subprocess, tempfile
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
from scipy.io import wavfile
SR = 44100; T = 8.4; N = int(SR*T); t = np.arange(N)/SR; R = np.random.default_rng(41); L, Rr = np.zeros(N), np.zeros(N)
TEAR, SPLIT, OPEN, LIT = 1.70, 2.20, 3.40, 4.95
def lp(x, f, o=2): return sosfilt(butter(o, f, 'low', fs=SR, output='sos'), x)
def hp(x, f, o=2): return sosfilt(butter(o, f, 'high', fs=SR, output='sos'), x)
def bp(x, a, b, o=2): return sosfilt(butter(o, (a, b), 'band', fs=SR, output='sos'), x)
def ramp(a, b, p=1.0): return np.clip((t-a)/(b-a), 0, 1)**p
def fall(a, tau): return np.where(t >= a, np.exp(-np.clip(t-a, 0, None)/tau), 0)
def add(x, pan=0.0, g=1.0): global L, Rr; L = L + x*g*np.sqrt((1-pan)/2)*1.414; Rr = Rr + x*g*np.sqrt((1+pan)/2)*1.414
def saw(f, ph=0, k=22):
    """a bowed string: many partials, a slow and uneven vibrato"""
    w = np.cumsum(f*(1 + .0035*np.sin(2*np.pi*5.1*t + ph) + .002*lp(R.normal(size=N), 3)*40))/SR; return sum(np.sin(2*np.pi*w*n + ph*n)/n**1.25 for n in range(1, k))
# 1. the ground: a low D with its semitone rubbing against it, it breathes and gets heavier
for f, g, p in ((36.7, .55, 0), (38.9, .30, .3), (55.0, .22, -.3), (73.4, .20, 0)): add(np.sin(2*np.pi*f*t + 1.3*np.sin(2*np.pi*.23*t))*(.35 + .65*ramp(.2, LIT, 1.4))*ramp(0, .7), p*.6, g)
add(np.tanh(2.5*lp(saw(np.full(N, 36.7), .4), 240))*.22*ramp(SPLIT, LIT, 1.2))
# 2. strings: a cluster that begins as one note and slides apart while the body does, up into the dissonance
top = LIT + .05
for i, (a, b) in enumerate(((146.8, 138.6), (146.8, 155.6), (220.0, 233.1), (220.0, 207.7), (293.7, 415.3), (293.7, 392.0), (587.3, 880.0), (587.3, 932.3))):
    k = ramp(TEAR + .1*i/8, top, 1.6); f = a*(b/a)**k; sh = 1 - .55*np.clip(np.sin(2*np.pi*(5 + 9*k)*t + i), 0, 1)*ramp(OPEN, top)   # they tremble more and more
    q = saw(f, i*1.7); o = ramp(SPLIT, top); x = lp(q, 900)*(1-o) + lp(q, 4500)*o; add(x*sh*(.10*ramp(.9, 2.4) + .90*ramp(SPLIT-.1, top, 1.7))*np.where(t < top, 1, np.exp(-(t-top)/1.1)), (-1)**i*.65, .075)
# 3. a heart that gets faster until the eyes are open
beat, gap = .55, .92
while beat < LIT - .12:
    for d, g in ((0, 1), (.17, .6)): a = np.clip(t-beat-d, 0, None); add(np.sin(2*np.pi*(46*a + 5*(1-np.exp(-a*28))))*np.exp(-a*13)*(t >= beat+d), 0, .62*g*(.55+.45*beat/LIT))
    beat += gap; gap *= .87
# 4. the tear: cloth and wet noise from top to bottom, then the hit
n = R.normal(size=N); add(bp(n, 900, 5200)*np.interp(t, (TEAR, TEAR+.12, SPLIT, SPLIT+.10), (0, .30, .9, 0), 0, 0)*(.35 + .65*(lp(np.abs(R.normal(size=N)), 38)*8 % 1)), -.15, .20)
def hit(at, g, f0=78, f1=31, tau=.85): a = np.clip(t-at, 0, None); on = t >= at; add(np.tanh(1.8*np.sin(2*np.pi*(f1*a + (f0-f1)*.07*(1-np.exp(-a/.07))))*np.exp(-a/tau))*on, 0, g); add(lp(n, 900)*np.exp(-a*16)*on, 0, g*.9); add(hp(np.roll(n, 777), 2500)*np.exp(-a*34)*on, .1, g*.20)
hit(SPLIT, .85)
# 5. metal, struck and bowed, no key at all
for at, g, ms in ((SPLIT+.03, .10, (211, 337, 549, 823, 1290, 1871)), (OPEN, .07, (173, 419, 611, 1033, 1607)), (LIT, .22, (98, 157, 263, 431, 709, 1163, 1931, 2707))):
    for i, f in enumerate(ms): a = np.clip(t-at, 0, None); add(np.sin(2*np.pi*f*a*(1+.0008*np.sin(9*a)))*np.exp(-a*(.9+.45*i))*(t >= at), (-1)**i*.5, g/(1+.35*i))
# 6. air drawn in before the eyes are fully lit, then one beat of nothing
add(bp(np.roll(n, 9999), 300, 2600)*ramp(OPEN+.3, LIT-.10, 3)*(t < LIT-.10), .3, .62); add(bp(np.roll(n, 5555), 500, 6000)*ramp(OPEN+.5, LIT-.10, 4)*(t < LIT-.10), -.3, .40)
gate = np.interp(t, (LIT-.10, LIT-.075, LIT-.01, LIT), (1, .10, .10, 1)); L *= gate; Rr *= gate
# 7. the eyes: everything at once, a low brass out of two rubbing notes that swells and dies away
hit(LIT, 1.25, 92, 27.5, 1.5)
for i, (f, g) in enumerate(((36.7, 1), (55.0, .8), (58.3, .75), (73.4, .8), (77.8, .7), (110.0, .45), (116.5, .45), (155.6, .3))):
    e = np.where(t >= LIT, np.minimum(1, (t-LIT)/.035), 0)*np.exp(-np.clip(t-LIT-.35, 0, None)/1.35); add(np.tanh(1.6*lp(saw(np.full(N, f*(1 + .002*(i % 3 - 1))), i, 30), 2600))*e, (-1)**i*.45, .20*g)
# a room of stone around it
def room(seed): q = np.random.default_rng(seed); m = int(SR*2.6); a = np.arange(m)/SR; h = q.normal(size=m)*np.exp(-a/.62); h[:int(.012*SR)] = 0; h = lp(h, 3200); return h/np.sqrt((h**2).sum())
wl, wr = fftconvolve(L, room(1))[:N], fftconvolve(Rr, room(2))[:N]; L, Rr = L + .34*wl, Rr + .34*wr
x = np.stack([L, Rr], 1); x = np.stack([hp(x[:, i], 24) for i in (0, 1)], 1); x /= np.percentile(np.abs(x), 99.7); x = np.tanh(x*1.05)*.93
x *= np.interp(t, (0, .25, T-1.5, T-.02), (0, 1, 1, 0))[:, None]; 
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
with tempfile.TemporaryDirectory() as folder:
    wavfile.write(folder + "/music.wav", SR, (x*32000).astype("i2"))
    # 24 kHz and a low quality, so it fits into one Lua file
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", folder + "/music.wav", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "0", "-ar", "24000", ROOT + "/tools/start_art/homelander/start_yarik_music.ogg"], check=True)

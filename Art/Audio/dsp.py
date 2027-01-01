"""Small offline audio tools. All times are seconds, levels are linear unless stated."""
import json
import math
from functools import lru_cache
from pathlib import Path
import subprocess
import wave
import numpy as np

HERE = Path(__file__).resolve().parent
OUT = HERE.parents[1] / 'Game' / 'assets' / 'audio'
SOURCES = json.loads((HERE / 'sources.json').read_text(encoding='utf-8-sig'))
ELEVEN = json.loads((HERE / 'ElevenLabs' / 'manifest.json').read_text(encoding='utf-8'))['sounds']
RATE = 44100
TAU = math.tau
TINY = 1.e-10


def decode(path, channels=1, filters='anull'):
    cmd = ['ffmpeg', '-v', 'error', '-nostdin', '-i', str(path), '-vn', '-af', filters,
           '-ar', str(RATE), '-ac', str(channels), '-f', 'f32le', '-']
    samples = np.frombuffer(subprocess.check_output(cmd), '<f4')
    return samples if channels == 1 else samples.reshape(-1, channels)


@lru_cache(maxsize=24)
def raw(name):
    asset = SOURCES[name]
    return decode(HERE / 'Higgsfield' / asset['file'], 2 if asset.get('force_instrumental') else 1)


@lru_cache(maxsize=18)
def eleven(name):
    # Keep both channels until the per-take fold. The V10's low end is
    # almost entirely in the side signal and would vanish in a mono decode.
    return decode(HERE / 'ElevenLabs' / ELEVEN[name]['file'], 2).astype('float64')


def n(sec):
    return int(round(sec * RATE))


def clock(sec):
    return np.arange(n(sec)) / RATE


def db(x):
    return 20 * np.log10(np.maximum(np.abs(x), TINY))


def linear(level):
    return 10 ** (level / 20)


def rms(x):
    return np.sqrt(np.mean(np.square(x)) + TINY)


def unit(x):
    return x / rms(x)


def ease(x):
    u = np.clip(x, 0., 1.)
    return u * u * (3 - 2 * u)


def band(x, lo=0., hi=None, order=4):
    hz = np.fft.rfftfreq(len(x), 1 / RATE)
    h = np.ones_like(hz)
    if lo > 0:
        h *= 1 - 1 / (1 + (hz / lo) ** order)
    if hi:
        h /= 1 + (hz / hi) ** order
    if x.ndim > 1:
        h = h[:, None]
    return np.fft.irfft(np.fft.rfft(x, axis=0) * h, len(x), axis=0)


def filtered_noise(gen, size, low, high, order=4):
    return unit(band(gen.standard_normal(size), low, high, order))


def fade(x, attack=.002, release=.01):
    out = x.copy()
    for sec, dest in [(attack, out), (release, out[::-1])]:
        if not sec:
            continue
        count = min(n(sec), len(x))
        w = ease(np.linspace(0, 1, count))
        dest[:count] *= w if x.ndim == 1 else w[:, None]
    return out


def speed(x, ratio):
    """Resample short mono textures only. Apply the anti-alias filter before decimation."""
    source = band(x, 0., RATE * .43 / ratio, 12) if ratio > 1.03 else x
    return np.interp(np.arange(0., len(source) - 1, ratio), np.arange(len(source)), source)


def bridge(a, b):
    # Constant energy, accounting for correlation of the two ends of a periodic recording.
    w = ease(np.linspace(0, 1, len(a)))
    if a.ndim > 1:
        w = w[:, None]
    rho = np.clip(np.mean(a*b)/(rms(a)*rms(b)), -.25, 1.)
    return (a*(1-w) + b*w) / np.sqrt(1 - 2*(1-rho)*w*(1-w))


def seam(x, sec=.3):
    """Make a cycle, putting the edit inside the sample rather than at its seam."""
    size = min(n(sec), len(x)//3)
    middle = x[size:-size]
    mix = bridge(x[-size:], x[:size])
    return np.roll(np.concatenate([middle, mix], axis=0), len(middle)//2, axis=0)


def wrap(x, size, offset=0):
    return x[(np.arange(size)+int(offset)) % len(x)]


def radiate(x, spread=.28, delay=.011, lo=425., hi=7400., loop=True):
    """Short, decorrelated reflections. Low end is mono, downmix recovers dry audio."""
    core = band(x, lo, hi)
    side = np.zeros_like(core)
    for lag, amp in [(1.,.83), (1.73,-.51), (2.59,.34), (3.77,-.27)]:
        k = n(delay*lag)
        if loop:
            side += amp*np.roll(core,k)
        else:
            side[k:] += amp*core[:-k]
    side *= spread
    return np.stack((x+side,x-side),axis=1)


def pan(x, pos):
    return np.stack((x*np.sqrt(1-pos), x*np.sqrt(1+pos)), axis=1)


def place(dst, src, sec, pos=0., cycle=False):
    if dst.ndim == 2 and src.ndim == 1:
        src = pan(src, pos)
    start = n(sec) % len(dst) if cycle else n(sec)
    if start >= len(dst):
        return
    count = min(len(dst)-start, len(src))
    dst[start:start+count] += src[:count]
    if cycle and len(src) > count:
        dst[:len(src)-count] += src[count:]


def power_envelope(x, sec=.06):
    # Approximate local RMS with overlapped short blocks, also at both boundaries.
    count = max(4, n(sec))
    points = np.arange(0, len(x)+count//2, count//2)
    power = np.concatenate(([0.], np.cumsum(np.pad(x.astype('float64')**2, count, mode='reflect'))))
    levels = (power[points+count+count//2] - power[points+count//2])/count
    return np.interp(np.arange(len(x)), points, np.sqrt(np.maximum(levels, TINY)))


def stable(x, amount=.72, sec=.1):
    level = power_envelope(x, sec)
    return unit(x / np.maximum(level, .24*rms(x))**amount)


def wav(name, x, level=-14., loop=False, release=.016, attack=.0008):
    # 16-bit PCM. Peak-match short transients separately from continuous beds.
    y = np.asarray(x, dtype=float)
    y -= y.mean(axis=0)
    if loop:
        y = unit(y)*linear(level)
    else:
        y = fade(y, attack, release)
        env = power_envelope(y if y.ndim == 1 else y.mean(axis=1), .07)
        y *= linear(level) / max(np.max(env), TINY)
    # Round off only extreme peaks, leave the bottom 70% of full scale linear.
    a = np.abs(y)
    y = np.sign(y) * (np.minimum(a, .67) + .27*np.tanh(np.maximum(a-.67, 0)/.27))
    assert np.isfinite(y).all() and rms(y) > .003, name
    with wave.open(str(OUT / (name+'.wav')), 'wb') as f:
        f.setparams((1 if y.ndim == 1 else 2, 2, RATE, 0, 'NONE', 'NONE'))
        f.writeframes(np.rint(y*32767).astype('<i2').tobytes())
    print('%-13s %6.2fs  rms %5.1f  peak %5.1f' % (name, len(y)/RATE, db(rms(y)), db(np.abs(y).max())))


def ogg(name, x, quality=6):
    assert x.shape[1] == 2 and np.isfinite(x).all() and np.abs(x).max() < 1.
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'f32le', '-ar', str(RATE),
                    '-ac', '2', '-i', '-', '-c:a', 'libvorbis', '-q:a', str(quality),
                    '-map_metadata', '-1', str(OUT / (name+'.ogg'))],
                   input=x.astype('<f4').tobytes(), check=True)
    print('%-13s %6.2fs  rms %5.1f  peak %5.1f' % (name, len(x)/RATE, db(rms(x)), db(np.abs(x).max())))

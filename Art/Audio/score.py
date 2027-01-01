"""Edit the four original Higgsfield instrumentals. All loop points are in bars."""
import numpy as np
from dsp import RATE, band, clock, decode, n, bridge, linear, rms, ogg, HERE, SOURCES, ease

# Cut through the upbeat leading into the first whole phrase, never through the kick.
# We keep the music at the original rate, including sub-sample bar lengths.
CUTS = [
    ('solar', 144, 48, 4, -17.9),
    ('ice',   168, 64, 4, -17.7),
    ('jungle',150, 56, 1, -17.2),
    ('melt',  136, 48, 2, -17.9)
]


def edit(signal, start, length, joint=.19):
    a, count, join = n(start), n(length), n(joint)
    assert a > join and a+count < len(signal)
    out = signal[a:a+count].copy()
    out[-join:] = bridge(out[-join:], signal[a-join:a])
    return out


def master(data, level):
    # Decode to float, which keeps the overs of the MP3. Leave plenty of room
    # for the Vorbis conversion and for the engine and transients in the mix.
    x = data.astype('float32') * (linear(level)/rms(data))
    mid = x.mean(axis=1, keepdims=True)
    x = mid + (x-mid)*1.045
    peaks = np.max(np.abs(x), axis=1)
    above = peaks > .69
    peak = peaks[above]
    x[above] *= ((.69+.168*np.tanh((peak-.69)/.168))/peak)[:, None]
    return x


MENU_BPM, MENU_BARS = 96, 32


def sustained(cue):
    """Soften percussive hits using the same spectral mask in both ears."""
    hop = RATE//60
    length = hop*4
    window = np.hanning(length+1)[:-1, None].astype('float32')
    # The 17-frame median window wraps at the musical edit.
    src = np.pad(cue, ((hop*12, hop*12), (0, 0)), mode='wrap')
    dest = np.zeros_like(src)
    slide = np.lib.stride_tricks.sliding_window_view
    windows = slide(src, length, axis=0).swapaxes(1, 2)[::hop]
    hz = np.fft.rfftfreq(length, 1/RATE)
    # Leave space for the engine underneath and the menu cues above.
    eq = np.interp(hz, [0,38,61,95,165,280,560,1250,2100,3500,5600,8200,12000,18200],
                   [0,.08,.23,.49,.79,.96,1.,.861,.55,.49,.47,.36,.19,.018])
    for start in range(8, len(windows)-8, 160):
        count = min(160, len(windows)-8-start)
        spec = np.fft.rfft(windows[start-8:start+count+8]*window, axis=1)
        mag = np.mean(abs(spec), axis=2)
        sustain = np.median(slide(mag, 17, axis=0), axis=-1)
        across = np.pad(mag[8:-8], ((0,0),(7,7)), mode='reflect')
        hit = np.median(slide(across, 15, axis=1), axis=-1)
        tone = sustain**1.65/(sustain**1.65+2.42*hit**1.65+1.e-14)
        mask = eq*(.085+.915*tone)
        frames = np.fft.irfft(spec[8:-8]*mask[:,:,None], n=length, axis=1)*window*(2./3.)
        for k, frame in enumerate(frames, start):
            dest[k*hop:k*hop+length] += frame
    return dest[hop*12:-hop*12].astype(float)


def relax(x, seconds, amount):
    """Ease sharp snare hits and phrase-level peaks without restarting the loop."""
    block = RATE//50
    power = np.mean(x.reshape(-1, block, 2)**2, axis=(1, 2))
    peak = np.maximum(np.maximum(np.roll(power, -1), np.roll(power, 1)), power)
    width = round(seconds*50)
    weight = np.hanning(2*width+1)
    smooth = np.convolve(np.pad(power, width, mode='wrap'), weight/weight.sum(), 'valid')
    ratio = (np.clip(smooth/np.maximum(peak, 1.e-9), .065, 1.))**(.5*amount)
    gain = np.interp(np.arange(len(x)), (np.arange(len(power))+.5)*block, ratio, period=len(x))
    return x*gain[:, None]


def room_mix(x):
    # Keep the pulse in the dry signal and diffuse the upper register.
    banded = band(x, 210., 5800., 6)
    dry = relax(x, .37, .82)
    noise = np.random.default_rng(314165)
    t = clock(2.4)
    room = np.empty_like(dry)
    for channel in range(2):
        dev = noise.standard_normal(len(t))*ease(t/.044)*np.exp(-3.2*t)
        source = np.fft.rfft(banded[:,channel])
        ir = np.fft.rfft(dev, n=len(x))
        room[:,channel] = np.fft.irfft(source*ir, n=len(x))
    # Centre the early reflections for mono compatibility in the garage.
    wet = .73*room+.27*room.mean(axis=1, keepdims=True)
    stereo = dry + wet*(.74*rms(dry)/rms(wet))
    stereo = .79*stereo+.21*stereo.mean(axis=1, keepdims=True)
    # Ease the louder lead phrase one bar at a time across the loop point.
    period = n(240./MENU_BPM)
    power = np.mean(stereo.reshape(-1, period, 2)**2, axis=(1, 2))
    gain = np.clip((np.median(power)/power)**.41, .47, 1.26)
    gain = np.interp(np.arange(len(x)), (np.arange(len(gain))+.5)*period, gain, period=len(x))
    return stereo*gain[:,None]


def garage():
    bar = 240./MENU_BPM
    # Slower analogue edit of the game's own instrumental in the menu alone.
    x = decode(HERE/'Higgsfield'/SOURCES['solar']['file'], 2,
               f'asetrate={round(RATE*MENU_BPM/144)},aresample={RATE}')
    cue = edit(x, 4*bar-.087, bar*MENU_BARS, .278)
    mellow = room_mix(sustained(cue))
    ogg("score0", master(mellow,-19.75), 6)


def songs():
    for index, (key, bpm, bars, start, level) in enumerate(CUTS, 1):
        seconds = 240/bpm
        x = decode(HERE/'Higgsfield'/SOURCES[key]['file'], 2,
                   'highpass=f=32,equalizer=f=203:width_type=o:w=1.18:g=-1.65,'
                   'equalizer=f=2350:width_type=o:w=1.24:g=-1.25')
        loop = edit(x, seconds*start-.063, seconds*bars)
        ogg('score%d'%index, master(loop, level), 7)

    garage()


if __name__ == '__main__':
    songs()

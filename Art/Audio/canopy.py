"""Print the near pass for the three jump encounters. Mastered dry and
mono so the in-game panner follows the animal, even in split-screen.
The first 35 ms of the jaw effect precede contact, including the air puff.
All animal sounds are from our own ElevenLabs generation (see Canopy).
"""
import numpy as np
from dsp import HERE, RATE, decode, wav, band, n, unit, ease, fade, speed, place

SOURCE = HERE / 'Canopy'
TAKES = {'tyrant0', 'tyrant1', 'tyrant2', 'jaws'}


def animal(name):
    return decode(SOURCE / (name + '.mp3'))


def bellow(track, name, rate, length, chest, rasp):
    # Keep one animal per valley. The lower register carries out over the
    # river, while the throat harmonics cut through the exhaust at takeoff.
    raw = speed(animal(name)[n(.058):], rate)[:n(length)]
    x = unit(band(raw, 45, 11400))
    x += chest*unit(band(x, 60, 184))
    x += rasp*unit(band(x, 1200, 6200))
    x *= (1.-.32*ease((np.arange(len(x))/RATE-.96)/.57))
    # A quiet, diffuse response off the opposite bank, no second attack.
    y = np.zeros(len(x)+n(.173))
    place(y, x, 0)
    for lag, amp in ((.092, .089), (.121, .048), (.167, .033)):
        place(y, band(x, 173, 3010)*amp, lag)
    wav('tyrant'+str(track), y, -13.6, attack=.017, release=.194)


def jaws():
    # A single tooth contact, with the palate impact and low resonance
    # aligned to a common transient. No successive clattering.
    dst = np.zeros(n(.50))
    raw = animal('snap0')
    other = animal('snap3')
    for src, rate, lo, hi, amp, at in (
        (raw, .82, 70, 12000, .73, .034),
        (raw, .51, 41, 237, .53, .043),
        (other, .74, 1060, 9400, .34, .033)):
        peak = int(np.argmax(np.abs(src)))
        origin = peak-n(at*rate)
        start = max(0, -origin)
        layer = speed(np.pad(src, (start,0))[max(0,origin):], rate)
        layer = band(layer, lo, hi)[:len(dst)]
        layer /= np.max(abs(layer))
        dst[:len(layer)] += fade(layer,.001,.1)*amp
    breath = band(animal('call3')[n(1.37):n(1.518)],230,5800)
    place(dst,.013*unit(fade(breath,.031,.107)),0.)
    wav('jaws',dst,-11.6,attack=.002,release=.128)


def print_takes():
    bellow(0, 'call0', .958, 2.08, .28, .13)
    bellow(1, 'call1', .885, 2.43, .23, .22)
    bellow(2, 'call2', .916, 1.91, .26, .21)
    jaws()


if __name__ == '__main__':
    print_takes()

"""Render the three original OpenPhotos instrumentals as stereo PCM, no samples.

Run this from the repository root. Each score is a distinct eight-bar loop.
For each stem in {Stillwater,Footsteps,BlueHour}, run:
python3 apps/openphotos/media/make_music.py "$stem" | ffmpeg -v error -f s16le -ar 32000 -ac 2 -i - -c:a aac -b:a 128k "apps/openphotos/Sources/Resources/$stem.m4a"
"""

from array import array
from math import sin, exp, tau
import sys

SCORES = {
    "Stillwater": (
        72, [(38, 54, 57, 61, 64), (35, 50, 54, 57, 64),
             (31, 47, 54, 57, 62), (33, 49, 52, 59, 62)],
        [0, 1.5, 2.5, 3], [3, 1, 2, 1, 4, 3, 2, 3, 1, 2, 3, 4, 3, 2, 1, 2],
    ),
    "Footsteps": (
        100, [(36, 52, 55, 59, 62), (41, 53, 57, 60, 64),
              (33, 48, 52, 55, 59), (31, 50, 55, 57, 62)],
        [0, 0.5, 1.5, 2, 2.75, 3.5], [1, 2, 3, 4, 3, 2, 1, 2, 4, 2, 1, 2],
    ),
    "BlueHour": (
        84, [(34, 50, 53, 57, 60), (38, 50, 53, 57, 64),
             (31, 46, 53, 57, 62), (36, 52, 55, 58, 62)],
        [0.25, 1, 1.75, 2.5, 3.5], [4, 2, 3, 1, 3, 4, 3, 2, 1, 2],
    ),
}

name = sys.argv[1]
tempo, harmonies, rhythm, notes = SCORES[name]
beat = 60 / tempo
rate = 32_000
frames = round(32 * beat * rate)
left = array('f', [0]) * frames
right = array('f', [0]) * frames


def note(position, pitch, gain, pan, voice):
    start = round(position * beat * rate)
    delta = tau * 440 * 2 ** ((pitch - 69) / 12) / rate
    length, attack, decay = {
        "pad": (5 * beat, .6, .23), "bell": (2.7, .012, 2.8),
        "bass": (2.9 * beat, .04, 1.4), "pluck": (.82, .005, 5.8),
    }[voice]
    steps = int(rate * length)
    for i in range(steps):
        t = i / rate
        weight = min(1, t / attack, (length - t) / (length * .28))
        envelope = gain * weight * weight * exp(-decay * t)
        phase = i * delta
        if voice == "pad":
            value = .48 * sin(phase) + .34 * sin(1.002 * phase) + .18 * sin(.998 * phase)
        elif voice == "bass":
            value = .79 * sin(phase) + .21 * sin(2 * phase)
        else:
            value = sin(phase + 1.6 * sin(2 * phase) * exp(-6 * t)) + .18 * sin(3.001 * phase)
        sample = value * envelope
        index = (start + i) % frames
        left[index] += (1 - pan) * sample
        right[index] += (1 + pan) * sample


for bar, chord in enumerate(harmonies * 2):
    downbeat = 4 * bar
    for offset, pitch in enumerate(chord[1:]):
        note(downbeat + .03 * offset, pitch, .17, (offset - 1.5) * .36, "pad")
    note(downbeat, chord[0], .29, 0, "bass")
    note(downbeat + 2.5, chord[0] + (7 if bar % 2 else 12), .18, 0, "bass")
    for index, tick in enumerate(rhythm):
        k = (bar * len(rhythm) + index + (1 if bar >= 4 else 0)) % len(notes)
        degree = notes[k]
        voice = "pluck" if name == "Footsteps" else "bell"
        note(downbeat + tick, chord[degree] + 12, .22 if index == 0 else .15,
             .25 if index % 2 else -.27, voice)
        if index in [0, 2]:
            note(downbeat + tick + .75, chord[degree] + 12, .034, .5, "bell")

scale = 18_000 / max(max(left), max(right), -min(left), -min(right))
pcm = array("h", (round(v * scale) for samples in zip(left, right) for v in samples))
if sys.byteorder != "little":
    pcm.byteswap()
sys.stdout.buffer.write(pcm.tobytes())

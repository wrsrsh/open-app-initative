"""Regenerate the original spoken cues and looping soundscapes. See docs/atlas.md."""
from io import BytesIO
import json
from pathlib import Path
import subprocess
import sys
import wave

import numpy as np
from piper_tts import PiperVoice, SynthesisConfig

TOOLS = Path(__file__).resolve().parent
OUTPUT = TOOLS.parent / 'Sources/Resources'
RATE = 22050


def encode(name, signal):
    # Mono, no clipping. All assets are local and require no audio service.
    raw = np.rint(np.clip(signal, -0.99, 0.99) * 32767).astype('<i2')
    subprocess.run([
        'ffmpeg', '-v', 'error', '-y', '-f', 's16le', '-ar', str(RATE), '-ac', '1',
        '-i', '-', '-c:a', 'aac', '-b:a', '64k', str(OUTPUT / f'{name}.m4a')
    ], input=raw.tobytes(), check=True)


def generate_voice(path, prefix='voice', filename='narration.json'):
    voice = PiperVoice.load(str(path))
    config = SynthesisConfig(length_scale=1.17, noise_scale=0.44, noise_w_scale=0.55)
    catalog = {}
    for raw in (TOOLS / 'practices.txt').read_text(encoding='utf-8').splitlines():
        cue = raw.strip()
        if not cue or cue.startswith('#'):
            continue
        if cue.startswith('['):
            key = cue[1:-1]
            if key in catalog:
                raise ValueError(f'Duplicate script id: {key}')
            catalog[key] = []
            print(key, flush=True)
            continue
        name = f'{prefix}_{key}_{len(catalog[key]):02d}'
        audio = BytesIO()
        with wave.open(audio, 'wb') as target:
            voice.synthesize_wav(cue, target, syn_config=config)
        audio.seek(0)
        with wave.open(audio, 'rb') as target:
            assert target.getframerate() == RATE and target.getsampwidth() == 2
            data = np.frombuffer(target.readframes(target.getnframes()), dtype='<i2')
        samples = data / 32768
        encode(name, samples * 0.77)
        catalog[key].append(dict(file=name, text=cue, seconds=round(len(samples) / RATE, 3)))
    (OUTPUT / filename).write_text(json.dumps(catalog, indent=2) + '\n')


def soundscape(name, frequencies, surf, rain, bells, seed):
    # Every note completes an integral number of cycles per 40 s. Noise and chimes
    # use modular offsets. The first and last samples are neighboring waveform points.
    n = RATE * 40
    t = np.arange(n) / RATE
    rng = np.random.default_rng(seed)
    tau = np.pi * 2

    def tone(hz, phase=0.0):
        return np.sin(tau * round(hz * 40) / 40 * t + phase)

    def noise(speed):
        values = rng.normal(size=40 * speed)
        return np.interp(t, np.arange(len(values)) / speed, values, period=40)

    bed = np.zeros(n)
    for index, frequency in enumerate(frequencies):
        movement = 0.5 + 0.22 * tone((index + 1) / 40, index) + 0.2 * tone(0.075, index)
        bed += (tone(frequency) + 0.24 * tone(frequency * 2.002)) * movement / (index + 2)
    bed += surf * (noise(110) * .35 + noise(850) * .14 + noise(3500) * .05) * (.65 + .35 * tone(.125))
    bed += rain * (noise(7500) * .13 + noise(1100) * .25 + noise(245) * .28)
    for i, frequency in enumerate(bells):
        delta = (t - (i + .2) * 40 / len(bells)) % 40
        shape = (1 - np.exp(-delta * 9)) * np.exp(-delta * .78)
        bed += shape * (tone(frequency) + .26 * tone(2.02 * frequency)) * .19
    bed = np.tanh(bed * (.12 / np.sqrt((bed ** 2).mean())))
    encode('bed_' + name, bed)


if __name__ == '__main__':
    OUTPUT.mkdir(parents=True, exist_ok=True)
    soundscape('dawn', [146.83, 220, 293.66, 370], .13, 0, [440, 554, 659, 494, 440], 10)
    soundscape('tide', [110, 164.81], 1.5, .08, [], 11)
    soundscape('rain', [], .19, 1.0, [], 12)
    soundscape('night', [98, 146.83, 196, 246.94, 392], .26, .05, [493.88, 293.66], 13)
    soundscape('grove', [130.81, 196, 246.94, 293.66], .34, .17, [392, 523, 784, 659, 392, 494], 14)
    soundscape('haze', [82.41, 164.81, 246.94, 329.63], .06, .16, [], 15)
    if len(sys.argv) > 1:
        generate_voice(Path(sys.argv[1]))
    if len(sys.argv) > 2:
        generate_voice(Path(sys.argv[2]), 'alternate', 'alternate.json')

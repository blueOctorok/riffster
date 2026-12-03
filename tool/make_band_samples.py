"""Builds the band's samples in assets/band from their public-domain sources.

Run it only to rebuild the files. The app never runs it.

    pip install numpy soundfile
    python tool/make_band_samples.py <folder to download into>

Every source is CC0 (public domain). assets/band/CREDITS.txt names them.
Each one is cut to start on its attack, shortened, faded out, and saved as
16-bit mono, which is the only kind of WAV the app reads.
"""

import sys
import urllib.parse
import urllib.request
import wave
from pathlib import Path

import numpy as np
import soundfile as sf

OUT = Path(__file__).resolve().parent.parent / "assets" / "band"
RATE = 44100

DRUMS = "https://raw.githubusercontent.com/sfzinstruments/karoryfer.big-rusty-drums/main/Samples/"
BASS = "https://raw.githubusercontent.com/freepats/electric-bass-YR/main/samples/finger/"
GUITAR = "https://raw.githubusercontent.com/sfzinstruments/karoryfer.emilyguitar/master/notes/"

# A drum was recorded by several microphones at once. Each list is the
# microphones to blend and how loud each one is. The overhead pair ("oh")
# is the sound of the room, which is what stops a drum sounding like a
# drum machine.
KIT = {
    "kick": (0.45, [("kick_24/kick/kick/k_vl10_rr1.flac", 1.0), ("kick_24/kick/oh/k_vl10_rr1.flac", 0.6)]),
    "snare1": (0.6, [("snare_14/center/top/sn_center_vl8_rr1.flac", 1.0), ("snare_14/center/btm/sn_center_vl8_rr1.flac", 0.3), ("snare_14/center/oh/sn_center_vl8_rr1.flac", 0.8)]),
    "snare2": (0.6, [("snare_14/center/top/sn_center_vl8_rr2.flac", 1.0), ("snare_14/center/btm/sn_center_vl8_rr2.flac", 0.3), ("snare_14/center/oh/sn_center_vl8_rr2.flac", 0.8)]),
    "hat1": (0.3, [("hihat_14/cl/cl/ht_cl_vl4_rr1.flac", 1.0), ("hihat_14/cl/oh/ht_cl_vl4_rr1.flac", 0.5)]),
    "hat2": (0.3, [("hihat_14/cl/cl/ht_cl_vl4_rr2.flac", 1.0), ("hihat_14/cl/oh/ht_cl_vl4_rr2.flac", 0.5)]),
}

# The number in each name is the note's MIDI pitch. The app plays the
# nearest one a little faster or slower to reach the notes between.
BASS_NOTES = {28: "E", 31: "G", 34: "A#", 37: "C#", 39: "D#"}
GUITAR_NOTES = {40: "e2", 45: "a2", 48: "c3", 51: "eb3", 54: "gb3", 57: "a3", 60: "c4", 63: "eb4", 66: "gb4", 69: "a4", 72: "c5", 75: "eb5"}


def fetch(url: str, folder: Path) -> np.ndarray:
    """Downloads one file once and returns it as mono samples."""
    # The folder and the file name together tell the microphones apart.
    path = folder / "_".join(urllib.parse.unquote(url).split("/")[-2:])
    if not path.exists():
        urllib.request.urlretrieve(url, path)
    sound, rate = sf.read(path, dtype="float64")
    assert rate == RATE, f"{url} is {rate} Hz"
    return sound if sound.ndim == 1 else sound.mean(axis=1)


def shaped(sound: np.ndarray, seconds: float, fade_seconds: float) -> np.ndarray:
    """Starts on the attack, ends in a fade, and peaks just under full."""
    loud = np.flatnonzero(np.abs(sound) > 0.02 * np.abs(sound).max())
    # One millisecond of lead-in keeps the very front of the attack.
    start = max(0, loud[0] - RATE // 1000)
    cut = sound[start : start + int(seconds * RATE)].copy()
    fade = min(len(cut), int(fade_seconds * RATE))
    cut[-fade:] *= np.linspace(1, 0, fade) ** 2
    return cut * (0.9 / np.abs(cut).max())


def through_a_speaker(sound: np.ndarray) -> np.ndarray:
    """Rolls off the top and the rumble, the way a guitar speaker does.

    The guitar was recorded straight from its jack, which is brighter and
    thinner than any amp. A speaker passes little above 5 kHz.
    """
    spectrum = np.fft.rfft(sound)
    hertz = np.fft.rfftfreq(len(sound), 1 / RATE)
    low_pass = 1 / np.sqrt(1 + (hertz / 5000) ** 4)
    high_pass = 1 / np.sqrt(1 + (80 / np.maximum(hertz, 1)) ** 4)
    return np.fft.irfft(spectrum * low_pass * high_pass, len(sound))


def save(name: str, sound: np.ndarray) -> None:
    with wave.open(str(OUT / f"{name}.wav"), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes((sound * 32767).round().astype("<i2").tobytes())
    print(f"{name}.wav  {len(sound) / RATE:.2f} s")


def main() -> None:
    folder = Path(sys.argv[1])
    folder.mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)
    for name, (seconds, microphones) in KIT.items():
        blend = sum(fetch(DRUMS + path, folder) * level for path, level in microphones)
        save(name, shaped(blend, seconds, 0.05))
    for midi, note in BASS_NOTES.items():
        sound = fetch(BASS + urllib.parse.quote(note) + ".flac", folder)
        save(f"bass{midi}", shaped(sound, 2.5, 0.5))
    for midi, note in GUITAR_NOTES.items():
        sound = through_a_speaker(fetch(f"{GUITAR}{note}_mf_rr1.wav", folder))
        save(f"guitar{midi}", shaped(sound, 3.0, 0.8))


if __name__ == "__main__":
    main()

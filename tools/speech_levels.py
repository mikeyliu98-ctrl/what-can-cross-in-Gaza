"""Run from the project root after changing any resident clip. Requires soundfile."""
import json
from pathlib import Path

import soundfile

# One digit of RMS amplitude every 40 ms. Ignore silence and compress vowels.
def envelope(path):
    digits = []
    with soundfile.SoundFile(path) as sound:
        assert sound.channels == 1 and sound.samplerate == 22050
        for frame in sound.blocks(blocksize=882):
            rms = float((frame ** 2).mean()) ** .5
            digits.append(str(min(9, round(max(0, rms - .009) ** .65 * 28))))
    return "".join(digits)


if __name__ == "__main__":
    lines = json.loads(Path("data/voices.json").read_text())["residents"]
    levels = {file.stem: envelope(file) for scene in lines
              for file in sorted(Path("voices").glob(scene + "_*.ogg"))}
    Path("data/speech_levels.json").write_text(json.dumps(levels, indent=2) + "\n")

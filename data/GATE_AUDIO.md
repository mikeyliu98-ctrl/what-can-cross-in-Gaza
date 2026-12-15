# Two Bus Tickets · Gate voices

The two neighbours are fictional adults. The four short Arabic replies use synthetic voices. No interview recordings appear in these clips. The lines use conversational Palestinian Arabic. A Gazan speaker has yet to review their wording, pronunciation and delivery.

| Resident | First visit | Return visit |
| --- | --- | --- |
| Red gate | [Parcel](../voices/gates/red.ogg) | [Tea](../voices/gates/evening.ogg) |
| Green gate | [Nameplates](../voices/gates/green.ogg) | [Shared stairs](../voices/gates/morning.ogg) |

## Credits

Both characters use the [ClArTTS medium ar_JO model](https://huggingface.co/rhasspy/piper-voices/blob/main/ar/ar_JO/clartts/medium/MODEL_CARD) from the [Piper voices collection](https://huggingface.co/rhasspy/piper-voices). The training corpus is the [Classical Arabic Text-to-Speech Corpus](https://www.clartts.com/), distributed under [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/). Ajinkya Kulkarni, Atharva Kulkarni, Sara Abedalmon'em Mohammad Shatnawi and Hanan Aldarmaki described the single-reader corpus in their [Interspeech 2023 paper](https://doi.org/10.21437/Interspeech.2023-2224). The corpus and model authors do not endorse this project.

The offline production used [Piper](https://github.com/OHF-Voice/piper1-gpl) with pronunciation cues, [Praat through Parselmouth](https://parselmouth.readthedocs.io/) for pitch and formants, and [FFmpeg](https://ffmpeg.org/) for filtering, short reflections and level adjustment. Each neighbour has a consistent voice setting across visits. Only the rendered recordings ship with the game.

## Replacing a line

The keys in [gate_audio.json](gate_audio.json) match the filename stems in [voices/gates](../voices/gates). Each entry pairs Arabic and English subtitles with a 25 Hz mouth animation curve. For a replacement, export a mono Ogg Vorbis file at 22,050 Hz. Call `envelope(path)` from [tools/speech_levels.py](../tools/speech_levels.py) on the final file and replace the matching `levels` string. Each digit from 0 to 9 describes the amplitude of 40 ms of sound, including the final silence.

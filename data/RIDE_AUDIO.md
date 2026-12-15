# Who Rides Tomorrow? · Day 4 voices

At the [minibus stop](../voices/ride/pickup.ogg), a cook has been waiting with his work bag. At the [breakfast table](../voices/ride/batch.ogg), the host calls for bowls as the food arrives. Both adults and their lines are fictional. The Arabic dialogue was written for the game and synthesized offline. A Gazan speaker still needs to review wording, accent and delivery.

## Credits

The recordings use [Piper](https://github.com/OHF-Voice/piper1-gpl) and two Arabic models from the [Piper voices collection](https://huggingface.co/rhasspy/piper-voices).

- The cook uses [Kareem medium](https://huggingface.co/rhasspy/piper-voices/blob/main/ar/ar_JO/kareem/medium/MODEL_CARD), which credits [Arabic TTS training](https://github.com/AliMokhammad/arabicttstrain/).
- The host uses [ClArTTS medium](https://huggingface.co/rhasspy/piper-voices/blob/main/ar/ar_JO/clartts/medium/MODEL_CARD), trained on the [Classical Arabic Text-to-Speech Corpus](https://www.clartts.com/), distributed under [Creative Commons Attribution 4.0](https://creativecommons.org/licenses/by/4.0/). Ajinkya Kulkarni, Atharva Kulkarni, Sara Abedalmon'em Mohammad Shatnawi and Hanan Aldarmaki described the corpus in their [Interspeech 2023 paper](https://doi.org/10.21437/Interspeech.2023-2224).

Each clip uses hand-written pronunciation cues. [FFmpeg](https://ffmpeg.org/) adjusts pitch, adds short outdoor reflections and balances loudness. Only the rendered recordings ship with the game. The model and corpus authors have no involvement in this project.

## Replacing a line

Each key in [ride_audio.json](ride_audio.json) matches a recording’s filename stem. Keep both Arabic and English captions available when voices are muted. Export mono Ogg Vorbis at 22,050 Hz. Run the `envelope(path)` function in [tools/speech_levels.py](../tools/speech_levels.py) on the final clip and copy its output into the corresponding `levels` field. The animation uses one digit for each 40 ms of speech or silence.

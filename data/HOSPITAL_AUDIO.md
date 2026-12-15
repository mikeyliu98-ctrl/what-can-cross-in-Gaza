# A Postcard for Salma – hospital audio

All 22 lines spoken by Rania, Hiba, Adnan, Samir and Abu Nabil are original fictional dialogue. The Arabic performances are synthetic. The characters and voices do not represent real hospital staff. Palestinian Arabic vocabulary and pronunciation vary, and the accent and delivery have yet to be reviewed by a Gazan speaker.

[Al-Ahli’s dialogue script](../hospital/postcard.gd) pairs Arabic and English subtitles. The optional recordings play locally. **R** replays the current line. **E** advances immediately. Turning off **Arabic voices** under **Effects & subtitles** keeps both languages on screen.

## Credits and production

The source for all five voices is [ClArTTS medium, ar_JO](https://huggingface.co/rhasspy/piper-voices/blob/main/ar/ar_JO/clartts/medium/MODEL_CARD) from the [Piper voices collection](https://huggingface.co/rhasspy/piper-voices). The training corpus is the [Classical Arabic Text-to-Speech Corpus (ClArTTS)](https://www.clartts.com/), distributed under [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/). The corpus comes from a single audiobook reader. Ajinkya Kulkarni, Atharva Kulkarni, Sara Abedalmon'em Mohammad Shatnawi and Hanan Aldarmaki described [ClArTTS in their Interspeech 2023 paper](https://doi.org/10.21437/Interspeech.2023-2224). The corpus and model authors do not endorse this project.

The performers share one synthetic base voice. The offline workflow used hand-vowelled pronunciation cues, [Piper](https://github.com/OHF-Voice/piper1-gpl), pitch and formant adjustment with [Praat via Parselmouth](https://parselmouth.readthedocs.io/), room reflections for indoor lines and loudness adjustment with [FFmpeg](https://ffmpeg.org/). The game contains only rendered audio. Mouth motion follows the loudness of each clip, with a subtitled fallback for missing clips. Voice timbre, pace and accent reflect the limitations of synthetic speech.

[The clip index](hospital_audio.json) maps each Arabic subtitle to the filename stem in [hospital/audio](../hospital/audio) and a 25 Hz amplitude curve. Replacements should be 22,050 Hz mono Ogg Vorbis. Use the envelope function in [tools/speech_levels.py](../tools/speech_levels.py) to recalculate the curve after changing a recording. Pad silence with zeros through the end of the imported clip.

The [Foley generator](../tools/bake_hospital_audio.gd) creates all 13 effects offline from original oscillators, filtered noise and envelopes. They include the courtyard fountain and sparrows, the street, ventilation, visitor and player footsteps, the gardener’s broom, papers and medicine bottles.

To regenerate the 16 kHz QOA sound bank, run `godot --headless --script tools/bake_hospital_audio.gd` from the project root using Godot 4.6. [sound.gd](../hospital/sound.gd) loads the packed resource and mixes its layers in response to movement and nearby activity.

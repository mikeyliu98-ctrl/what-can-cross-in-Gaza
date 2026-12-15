# One More Bowl · Kitchen audio

Sami is a fictional adult cook. His four short Arabic lines were written for the game and rendered offline. They use conversational Palestinian Arabic. A Gazan speaker has yet to review the wording, pronunciation and delivery.

| Moment | Recording |
| --- | --- |
| Recognising the dented lid | [lid.ogg](../voices/kitchen/lid.ogg) |
| Choosing what the van carries | [van.ogg](../voices/kitchen/van.ogg) |
| The bowls come back | [pots.ogg](../voices/kitchen/pots.ogg) |
| Two more cooks join the kitchen | [cooks.ogg](../voices/kitchen/cooks.ogg) |

## Credits

Sami uses the same [Kareem medium ar_JO voice](https://huggingface.co/rhasspy/piper-voices/blob/main/ar/ar_JO/kareem/medium/MODEL_CARD) as his [earlier radio lines](DIALOGUE.md). The model comes from the [Piper voices collection](https://huggingface.co/rhasspy/piper-voices) and credits [Arabic TTS training](https://github.com/AliMokhammad/arabicttstrain/). The production used [Piper](https://github.com/OHF-Voice/piper1-gpl) with hand-vowelled pronunciation cues and [FFmpeg](https://ffmpeg.org/) to adjust pitch, reflections and loudness. Only the rendered audio ships with the game.

The [two lid taps](../voices/kitchen/knock.ogg) are an original sound effect. Filtered noise gives each strike a short contact sound. Damped oscillators model a metal lid ringing at several frequencies. The second strike brings out a higher note. The taps start at 20 ms and 280 ms in the 600 ms recording.

## Editing a reply

[kitchen_audio.json](kitchen_audio.json) pairs Arabic and English subtitles with a mouth animation curve for each spoken clip. Each key matches a filename stem. The tap effect has no dialogue entry.

For replacements, export mono Ogg Vorbis at 22,050 Hz. Call `envelope(path)` from [tools/speech_levels.py](../tools/speech_levels.py) on the final recording. Store the resulting string in `levels`. Each digit from 0 to 9 describes 40 ms of sound.

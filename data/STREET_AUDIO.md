# Living City audio

## Conversations

The three partners are fictional adults. The [12 bilingual lines](street_audio.json) were written for the game. They contain no interview recordings or quotations. A Gazan speaker should review the conversational Palestinian Arabic, delivery and pronunciation. The voices are synthetic, so a returning character can sound different from an earlier chapter.

| Speaker | Lines in the [street recordings](../voices/street) |
| --- | --- |
| Adel | `departure`, `north`, `early`, `tomorrow` |
| Grocer | `grocery`, `tea`, `served`, `borrow`, `again` |
| Sami | `kept`, `empty`, `return` |

The voice recordings use [Piper](https://github.com/OHF-Voice/piper1-gpl) and [ClArTTS medium ar_JO](https://huggingface.co/rhasspy/piper-voices/blob/main/ar/ar_JO/clartts/medium/MODEL_CARD). [The Classical Arabic Text-to-Speech Corpus](https://www.clartts.com/) is licensed under [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/). Ajinkya Kulkarni, Atharva Kulkarni, Sara Abedalmon'em Mohammad Shatnawi and Hanan Aldarmaki described it in [Interspeech 2023](https://doi.org/10.21437/Interspeech.2023-2224). The project has no affiliation with these authors.

Hand-written pronunciation cues, synthesis timing, pitch adjustment, early reflections and level processing in [FFmpeg](https://ffmpeg.org/) give each part a separate delivery. The build ships the rendered recordings. The training data and models stay outside the game.

When replacing a recording, keep its key and its Arabic and English captions together. Export mono Vorbis at 22,050 Hz. Regenerate its `levels` string with `envelope(path)` in [speech_levels.py](../tools/speech_levels.py). Each digit represents 40 ms of the final audio.

## The truck and its surroundings

The [driving bank](driving.res) contains 18 original synthetic sounds generated with oscillators, resonances and filtered noise. The market murmur uses overlapping wordless tones. No third-party recordings are used in this bank.

Engine and intake follow the gearbox. Loose freight sounds depend on load and surface. Reverse adds a rising gear whine, and the brakes release air once after slowing. **X** plays one short horn. Turning off **Sudden sounds** silences the horn, gear engagement, brake release and incidental street sounds. **Quiet drive** also reduces the truck and street mix. During speech the truck and surroundings fade down so that voices are easier to hear.

The existing wind, surf and passing traffic stay in the city's soundscape. The new mix places glasses and crates at active street corners, creaks by the harbour and doves around the market. At night, insects replace the daylight market layers.

## Rebuilding and verifying

The checked-in bank uses Godot 4.6 QOA compression. Rebuilding requires Python with NumPy and SciPy. Play and export use the finished bank directly. Run from the project root with Godot 4.6 on your path.

```sh
python3 tools/bake_driving_audio.py /tmp/wcc-driving
godot --headless --script tools/bake_driving_audio.gd -- /tmp/wcc-driving
godot --headless --script tests/driving_audio.gd
godot --headless --script tests/city_audio.gd
godot --headless --script tests/explore.gd
```

The tests check the mixer, timing of decoded speech, pause behavior and existing city sounds. They cannot establish how the balance sounds on laptop speakers.

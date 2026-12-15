# Dialogue, interviews and Arabic audio

The characters and exchanges in [voices.json](voices.json) are fictional. The writing draws on details in published interviews and first-person essays. The speakers do not portray the interviewees. No interview recordings, transcripts, or voice samples from those people are included. The writers, publishers and interviewees have no involvement in this game.

## Old City visitors

The six landmark encounters in [rooms.json](rooms.json) are original fictional exchanges for the January 2023 interpretation. They have Palestinian Arabic and English text and no voice recording. The residents remember a previous subject locally. The necklace repair and tea glass at Qissariya are an invented interaction. The names, trades and conversations do not identify actual visitors or shopkeepers. These lines still need local language review.

## Places and family life

These pieces from **We Are Not Numbers** informed the scenes set in the remembered city. Some authors wrote after 2023 about earlier experiences. The map date describes the underlying street data.

| Reading | Connection to the script |
| --- | --- |
| Nisreen Al-Khatib, [The female fisher of Gaza](https://wearenotnumbers.org/the_female_fisher_of_gaza/), 23 March 2022 | Interviews about growing up around the seaport and learning to fish. The faulty motor and the novice untangling his own knots are invented. |
| [Al-Zawiya, Gaza’s magic market](https://wearenotnumbers.org/_al-zawiya_gaza_magic_market-2/), 19 July 2020 | A childhood memory of the covered market and the smell of cinnamon. In the Old City a shirt gives away where Khaled has been. |
| Nadera Raied Mushtha, [The end of the olive harvest](https://wearenotnumbers.org/the-end-of-the-olive-harvest/), 17 August 2024 | Family harvests and mint tea inspired the exchange about forgetting the mint. The author describes Shuja’iyya. The game's separate family story takes place in Zeitoun. |
| Aya Al-Hattab, [Exploring the bookstores of Gaza City](https://wearenotnumbers.org/exploring-the-bookstores-of-gaza-city/), 29 December 2024 | The social life of books, including gifts and rereading. Lina’s shared book and the double loan are fictional. |

## The shift

| Reading | Connection to the script |
| --- | --- |
| World Food Programme, [As famine grips Gaza, families turn to desperate measures to survive](https://www.wfp.org/stories/famine-grips-gaza-families-turn-desperate-measures-survive), 22 August 2025 | A family describes adding water to lentils to make them last. The script puts that detail in the setting of a fictional community kitchen. |
| World Food Programme, [As ceasefire takes hold, Gaza’s bakeries fire up to fight hunger](https://www.wfp.org/stories/ceasefire-takes-hold-gazas-bakeries-fire-fight-hunger), [Arabic edition](https://ar.wfp.org/stories/ceasefire-takes-hold-gazas-bakeries-fire-fight-hunger), 20 October 2025 | Accounts of waiting for meals and cooking with inadequate fuel informed Rana’s request for food that needs no stove. |

The dispatch board summarizes gameplay conditions. Voice notes are written in character. The routes, times, names, delivery outcomes and radio traffic are invented. [The historical reporting cards](sources.json) give context for the separate cargo and movement decisions.

## Choices and wartime conversations

[talks.json](talks.json) adds branching replies to the same fifteen residents. In January 2023 the voiced exchange stays as the first reply, and two more subtitled replies lead to other memories. In wartime each resident opens with a new line and offers three replies. The wartime scenes describe conditions reported across 2024 and 2025: displacement into tents and schools, queues for water and flour, cooking on wood fires, charging phones from solar panels, and the destruction of markets, bookshops and orchards. The people, places and events in them are invented.

Background reading for the wartime scenes:

| Reading | Connection to the script |
| --- | --- |
| UN OCHA, [Gaza Humanitarian Response Update, 13 to 19 May 2024](https://ochaopt.org/content/gaza-humanitarian-response-update-13-19-may-2024) | Water distribution points and queues. |
| UN OCHA, [Humanitarian Situation Update 190](https://www.ochaopt.org/content/humanitarian-situation-update-190-gaza-strip) | Families returning to destroyed residential areas. |
| UNRWA, [Situation Report 124](https://www.un.org/unispal/document/unrwa-situation-report-124-26jul24), 26 July 2024 | Shelters in schools and flour distributions. |
| Al-Monitor, [Gazans walk miles for bread and flour amid war shortages](https://www.al-monitor.com/originals/2024/12/gazans-walk-miles-bread-and-flour-amid-war-shortages), December 2024 | Carrying flour home on foot. |

The new lines are subtitles only and have no recorded voice. A Gazan speaker has yet to review them.

[rooms.json](rooms.json) holds the people inside homes, shops and mosque halls. Each has an opening line, three questions the player can ask in any order, and a goodbye, with separate lines for January 2023 and wartime. A mother cooks maqluba and later shelters relatives on mattresses; her husband reads the paper and later carries water from the truck; a grocer leans on his counter and later sweeps up glass; an older man reads in the mosque, which in wartime shelters a family from Beit Hanoun. These are subtitles only, written for this game.

## Performance and limitations

The script uses colloquial Palestinian Arabic with English translations. Regional vocabulary, pronunciation and conversational rhythm vary. A Gazan speaker has yet to review this rendition. It is a synthetic dub, with shared base voices and audible limitations in accent, emphasis and timing.

The 96 mono Ogg Vorbis clips were generated offline using [Piper](https://github.com/OHF-Voice/piper1-gpl), hand-vowelled pronunciation cues, and the two Arabic models below. Pitch, formants and timing were adjusted for different characters using [Praat via Parselmouth](https://parselmouth.readthedocs.io/) and FFmpeg. The game ships the rendered audio. It needs no voice service, speech models or microphone.

- [Kareem medium](https://huggingface.co/rhasspy/piper-voices/blob/main/ar/ar_JO/kareem/medium/MODEL_CARD), ar_JO, from the Piper voices collection. The model card links to [Arabic TTS training](https://github.com/AliMokhammad/arabicttstrain/).
- [ClArTTS medium](https://huggingface.co/rhasspy/piper-voices/blob/main/ar/ar_JO/clartts/medium/MODEL_CARD), ar_JO, from the Piper voices collection, used for Samer. [Classical Arabic Text-to-Speech Corpus](https://www.clartts.com/), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The lines and processed performances are original to this project.

## Editing the dialogue

Each resident exchange has three Arabic and English subtitle pairs. The middle turn belongs to the player. The corresponding files in `voices/` use the scene ID followed by `_0`, `_1_mariam`, `_1_yousef`, `_1_nour` or `_2`. Radio entries contain the speaker, Arabic and English. Their IDs match the filenames.

For a new performance, replace the relevant mono 22,050 Hz Ogg files, update the subtitles, then run `python3 tools/speech_levels.py` with the soundfile package installed. This rebuilds the amplitude curves used for jaw movement. Run `godot --headless --import` and `godot --headless --script tests/dialogue.gd` to check the imported clips and message states.

# German dictionary sources (karar 33)

Downloaded 29 November 2026 with the owner's approval. `dart run tool/build_dictionary_de.dart`
turns them into `assets/dict/{words,common}_de.bin`.

## german-wordlist — valid words

- Project: https://github.com/enz/german-wordlist (word list of the Tanglet game)
- File: `words` at commit `1071d87d9535b57b80ec076c699f2578a28ee9dc` → `words-enz.txt`
  (8,644,058 bytes, 685,829 lines). Scrabble-like rules: no names, abbreviations or outdated
  spellings; inflected forms are included.
- License: CC0 1.0 (`COPYING-enz.txt`). No notice is required; the app names it anyway.

## FrequencyWords — common words

- Project: https://github.com/hermitdave/FrequencyWords (Hermit Dave; from OpenSubtitles 2018)
- File: `content/2018/de/de_50k.txt` at commit `525f9b560de45753a5ea01069454e72e9aa541c6`
  (662,497 bytes, 50,000 lines "word count").
- License: code MIT, **content CC BY-SA 4.0**. The derived common-word list
  (`tool/dict/de/out/common.txt`) is adapted material: it must be credited (done on the app's
  licenses page, `assets/config/GERMAN_WORDLIST_LICENSE.txt`) and offered under CC BY-SA 4.0 —
  publish `common.txt` at the URL that license file names before release.

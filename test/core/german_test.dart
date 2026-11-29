// German word language (karar 33): text rules, letter codes, balance tables,
// the shipped dictionary and the blocklist.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/data/dictionary/dictionary_codec.dart';

const _de = WordLanguage.german;

void main() {
  group('German text', () {
    test('umlauts stay letters, ß becomes SS, other accents fold', () {
      expect(_de.normalize(' Straße '), 'STRASSE');
      expect(_de.normalize('GROẞ'), 'GROSS');
      expect(_de.normalize('Häuser'), 'HÄUSER');
      expect(_de.normalize('schön'), 'SCHÖN');
      expect(_de.normalize('Tür'), 'TÜR');
      expect(_de.normalize('Café'), 'CAFE');
      expect(_de.normalize('Häuser'), 'HÄUSER'); // decomposed (NFD) input
      expect(_de.normalize('Tür'), 'TÜR');
    });

    test('only German letters make a word', () {
      expect(_de.isWord('ÄPFEL'), isTrue);
      expect(_de.isWord('QUIZ'), isTrue);
      expect(_de.isWord('ÇAY'), isFalse);
      expect(_de.isWord('ŞEKER'), isFalse);
      expect(_de.isWord('E-MAIL'), isFalse);
      expect(_de.isWord(''), isFalse);
    });

    test('umlauts sort right after their vowel', () {
      expect(_de.compare('APFEL', 'ÄPFEL'), lessThan(0));
      expect(_de.compare('ÄPFEL', 'BAUM'), lessThan(0));
      expect(_de.compare('OHR', 'ÖL'), lessThan(0));
      expect(_de.compare('ÜBER', 'VASE'), lessThan(0));
    });

    test('Ä is appended to the shared codes; Ö and Ü reuse the Turkish ones', () {
      expect(Letters.codeOf('Ä'), 33);
      expect(Letters.codeOf('Ö'), TrAlphabet.codeOf('Ö'));
      expect(Letters.codeOf('Ü'), TrAlphabet.codeOf('Ü'));
      for (final w in ['ÄRGER', 'GRÖSSE', 'ÜBUNG', 'QUARK', 'XYLOFON']) {
        final k = WordKey.fromWord(w, _de);
        expect(k, isNotNull, reason: w);
        expect(WordKey.decode(k!), w);
      }
    });

    test('German is offered and found by its code', () {
      expect(WordLanguage.values, contains(_de));
      expect(WordLanguage.byCode('de'), _de);
      expect(_de.nativeName, 'Deutsch');
    });
  });

  group('German balance config', () {
    final cfg = BalanceConfig.german;

    test('letter tables cover exactly the German alphabet', () {
      expect(BalanceConfig.defaultsFor(_de), same(cfg));
      expect(cfg.letterScores.keys.toSet(), _de.letters.toSet());
      expect(cfg.letterWeights.keys.toSet(), _de.letters.toSet());
      expect(cfg.rareLetters.every(_de.isLetter), isTrue);
      expect(cfg.letterWeights.values.every((w) => w > 0), isTrue);
    });

    test('the shipped JSON is the built-in config', () {
      final json = File('assets/config/balance_de.json').readAsStringSync();
      final asset = BalanceConfig.fromJson(jsonDecode(json) as Map<String, dynamic>);
      expect(asset.language, _de);
      expect(asset.letterScores, cfg.letterScores);
      expect(asset.letterWeights, cfg.letterWeights);
      expect(asset.rareLetters, cfg.rareLetters);
    });

    test('2000 German hands use German letters and respect the hand rules', () {
      final gen = LetterGenerator(cfg);
      final hg = HandGenerator(cfg, common: SetWordDictionary.empty);
      for (var seed = 0; seed < 2000; seed++) {
        final hand = hg.generateRaw(Rng.fromSeed(seed), 0);
        final letters = [for (final p in hand) ...p.letters];
        expect(letters.every(_de.isLetter), isTrue, reason: '$hand');
        final b = gen.vowelBounds(letters.length);
        expect(letters.where(_de.isVowel).length, inInclusiveRange(b.min, b.max), reason: '$hand');
        expect(letters.where(cfg.rareLetters.contains).length, lessThanOrEqualTo(cfg.maxRarePerHand));
      }
    });
  });

  group('German dictionary', () {
    late SetWordDictionary words;
    late SetWordDictionary common;
    setUpAll(() {
      words = SetWordDictionary(DictionaryCodec.decode(File('assets/dict/words_de.bin').readAsBytesSync()));
      common = SetWordDictionary(DictionaryCodec.decode(File('assets/dict/common_de.bin').readAsBytesSync()));
    });
    bool has(SetWordDictionary d, String w) => d.containsKey(WordKey.fromWord(w, _de)!);

    test('everyday words and their inflected forms are valid', () {
      for (final w in ['HAUS', 'HÄUSER', 'GING', 'STRASSE', 'SCHÖN', 'ÜBER', 'BLUME', 'GEHEN', 'KATZEN']) {
        expect(has(words, w), isTrue, reason: w);
      }
    });

    test('common words are a subset of valid words', () {
      expect(common.keys.length, greaterThan(5000));
      expect(common.keys.length, lessThan(words.keys.length));
      expect(common.keys.every(words.containsKey), isTrue);
      for (final w in ['HAUS', 'GEHEN', 'EIS', 'BLUME']) {
        expect(has(common, w), isTrue, reason: w);
      }
    });

    test('blocklisted words are left out, innocent look-alikes stay', () {
      for (final w in ['FICKEN', 'SCHEISSE', 'ARSCH', 'NEGER', 'HURE', 'WICHSER']) {
        expect(has(words, w), isFalse, reason: w);
      }
      for (final w in ['MARSCH', 'HARSCH', 'TRANSEPT']) {
        expect(has(words, w), isTrue, reason: w);
      }
    });

    test('the published common list matches the shipped one', () {
      final published = File('sozluk/de_common.txt').readAsLinesSync().where((l) => l.isNotEmpty);
      expect(published.map((w) => WordKey.fromWord(w, _de)!).toSet(), common.keys.toSet());
    });
  });
}

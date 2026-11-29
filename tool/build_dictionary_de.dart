// Builds the German game dictionaries (karar 33).
//
//   dart run tool/build_dictionary_de.dart [--common-rank 30000]
//
// Inputs  (tool/dict/de/source/, see README.md there):
//   words-enz.txt   valid words (enz/german-wordlist, CC0): Scrabble-like rules, no names,
//                   inflected forms included
//   de_50k.txt      word frequency from subtitles (hermitdave/FrequencyWords, CC BY-SA 4.0)
// Input   tool/dict/de/blocklist_de.txt
// Outputs assets/dict/words_de.bin, assets/dict/common_de.bin   (DictionaryCodec)
//         tool/dict/de/out/{words,common,blocked}.txt and report.md (for review)
//         sozluk/de_common.txt (GitHub Pages: the CC BY-SA 4.0 adapted list must be published)
//
// Valid words: every list entry that, played as board letters (GermanLanguage.normalize: upper
// case, ß -> SS, accents other than Ä Ö Ü folded), has 3-8 letters of the German alphabet.
// Common words: the --common-rank most frequent subtitle words that are valid words.
//
// Re-runnable: same inputs -> byte-identical outputs.
import 'dart:convert';
import 'dart:io';

import 'package:harfblok/core/core.dart';
import 'package:harfblok/data/dictionary/dictionary_codec.dart';

const minLen = 3;
const maxLen = 8;
const _de = WordLanguage.german;

/// Endings an exact blocklist entry also blocks (inflections of nouns, verbs and adjectives).
const _endings = {'e', 'en', 'er', 'es', 'em', 'n', 's', 'st', 't', 'te', 'ten', 'ter', 'tes', 'et', 'ens', 'ern'};

void main(List<String> args) {
  String? opt(String name) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
  }

  final commonRank = int.parse(opt('common-rank') ?? '30000');
  final root = Directory.current.path;
  final src = '$root/tool/dict/de/source';
  final out = Directory('$root/tool/dict/de/out')..createSync(recursive: true);

  final stats = <String, int>{};
  void count(String reason) => stats[reason] = (stats[reason] ?? 0) + 1;
  List<String> lines(String path) => const LineSplitter().convert(utf8.decode(File(path).readAsBytesSync()));

  // ------------------------------------------------------------ blocklist
  // `word` blocks the word and word + an inflection ending, `word*` every word starting with it,
  // `*part` every word containing it, `!word` is never blocked. Entries are normalised like words.
  final exact = <String>{}, prefixes = <String>{}, parts = <String>{}, allowed = <String>{};
  for (final raw in lines('$root/tool/dict/de/blocklist_de.txt')) {
    final l = raw.trim();
    if (l.isEmpty || l.startsWith('#')) continue;
    if (l.startsWith('!')) {
      allowed.add(_de.normalize(l.substring(1)));
    } else if (l.startsWith('*')) {
      parts.add(_de.normalize(l.substring(1)));
    } else if (l.endsWith('*')) {
      prefixes.add(_de.normalize(l.substring(0, l.length - 1)));
    } else {
      exact.add(_de.normalize(l));
    }
  }
  bool isBlocked(String w) {
    if (allowed.contains(w)) return false;
    if (exact.contains(w)) return true;
    for (final e in exact) {
      if (w.startsWith(e) && _endings.contains(w.substring(e.length).toLowerCase())) return true;
    }
    return prefixes.any(w.startsWith) || parts.any(w.contains);
  }

  // --------------------------------------------------------- valid words
  final words = <String>{};
  final blocked = <String>{};
  for (final raw in lines('$src/words-enz.txt')) {
    if (raw.trim().isEmpty) continue;
    final w = _de.normalize(raw);
    if (!_de.isWord(w)) {
      count('skip: hyphen / digit / other letter');
      continue;
    }
    if (w.length < minLen || w.length > maxLen) {
      count('skip: length');
      continue;
    }
    if (isBlocked(w)) {
      blocked.add(w);
      continue;
    }
    words.add(w);
  }

  // -------------------------------------------------------- common words
  final common = <String>{};
  var rank = 0;
  for (final raw in lines('$src/de_50k.txt')) {
    if (++rank > commonRank) break;
    final t = raw.trim().split(' ').first;
    final w = _de.normalize(t);
    if (words.contains(w)) common.add(w);
  }

  // -------------------------------------------------------------- output
  final sortedWords = words.toList()..sort(_de.compare);
  final sortedCommon = common.toList()..sort(_de.compare);
  final sortedBlocked = blocked.toList()..sort(_de.compare);
  int key(String w) => WordKey.fromWord(w, _de)!;
  final wordKeys = sortedWords.map(key).toList()..sort();
  final commonKeys = sortedCommon.map(key).toList()..sort();
  File('$root/assets/dict/words_de.bin').writeAsBytesSync(DictionaryCodec.encode(wordKeys));
  File('$root/assets/dict/common_de.bin').writeAsBytesSync(DictionaryCodec.encode(commonKeys));
  String text(List<String> ws) => '${ws.join('\n')}\n';
  File('${out.path}/words.txt').writeAsStringSync(text(sortedWords));
  File('${out.path}/common.txt').writeAsStringSync(text(sortedCommon));
  File('$root/sozluk/de_common.txt').writeAsStringSync(text(sortedCommon)); // published (CC BY-SA 4.0)
  File('${out.path}/blocked.txt').writeAsStringSync(text(sortedBlocked));

  Map<int, int> byLength(Iterable<String> ws) {
    final m = <int, int>{for (var l = minLen; l <= maxLen; l++) l: 0};
    for (final w in ws) {
      m[w.length] = m[w.length]! + 1;
    }
    return m;
  }

  final wl = byLength(words), cl = byLength(common);
  final report = StringBuffer()
    ..writeln('# German dictionary report')
    ..writeln()
    ..writeln('Sources: enz/german-wordlist (CC0) for valid words; common words are the $commonRank most '
        'frequent words of hermitdave/FrequencyWords `de_50k` (CC BY-SA 4.0) that are valid words.')
    ..writeln()
    ..writeln('| Letters | All words | Common |')
    ..writeln('|---|---|---|');
  for (var l = minLen; l <= maxLen; l++) {
    report.writeln('| $l | ${wl[l]} | ${cl[l]} |');
  }
  report
    ..writeln('| **Total** | **${words.length}** | **${common.length}** |')
    ..writeln()
    ..writeln('## Left out')
    ..writeln()
    ..writeln('- blocklist (see blocked.txt): ${blocked.length}');
  for (final e in (stats.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))) {
    report.writeln('- ${e.key}: ${e.value}');
  }
  File('${out.path}/report.md').writeAsStringSync(report.toString());
  stdout.write(report);
}

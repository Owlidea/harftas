// Ad wording guard (karar 34). A rewarded control names its reward, and its
// badge carries the noun REKLAM / AD / WERBUNG: that is the whole disclosure.
// No text in any language asks the player to watch anything ('izle',
// 'watch', 'video', 'ansehen'…), and no text calls an ad short. Checked over
// every user-visible string (labels, toasts, notifications, screen-reader
// labels): the three ARB files.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _locales = ['tr', 'en', 'de'];

/// A word: letters and their combining marks.
final _word = RegExp(r'[\p{L}\p{M}]+', unicode: true);

/// Lower case by the rules of [locale]: Turkish 'İ' is 'i' and 'I' is 'ı'.
String _lower(String s, String locale) =>
    (locale == 'tr' ? s.replaceAll('İ', 'i').replaceAll('I', 'ı') : s).toLowerCase();

/// User-visible strings of app_[locale].arb by key; '@' metadata is skipped.
Map<String, String> _strings(String locale) {
  final json = jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync()) as Map<String, dynamic>;
  return {
    for (final e in json.entries)
      if (!e.key.startsWith('@')) e.key: e.value as String,
  };
}

/// Whole phrases that may contain an otherwise banned word. 'İzleme
/// Şeffaflığı' is Apple's App Tracking Transparency in Turkish ('izleme' as
/// in tracking), should a string ever have to name it.
const _allowedPhrases = {'tr': 'İzleme Şeffaflığı'};

/// Why [value] (in [locale]) breaks the rule, or null.
String? _violation(String value, String locale) {
  final allowed = _allowedPhrases[locale];
  final text = _lower(allowed == null ? value : value.replaceAll(allowed, ' '), locale);
  final words = [for (final m in _word.allMatches(text)) m[0]!];
  for (final w in words) {
    if (w.startsWith('watch') || w.startsWith('video')) return "'$w'";
    // 'izle' and its forms (izleyerek, izlenir…); 'seyret' means the same. Whole
    // words only, so 'temizlenir' (continueHint) stays legal.
    if (locale == 'tr' && (w.startsWith('izle') || w.startsWith('seyret'))) return "'$w'";
    if (locale == 'de' &&
        const ['ansehen', 'anschauen', 'angucken', 'anzusehen', 'anzuschauen', 'anzugucken'].any(w.startsWith)) {
      return "'$w'";
    }
  }
  if (locale == 'de' && text.contains('sieh dir')) return "'sieh dir'";
  // An ad is never described as short.
  final mentionsAd = words.any(
    (w) => switch (locale) {
      'tr' => w.startsWith('reklam'),
      'en' => w == 'ad' || w == 'ads' || w.startsWith('advert'),
      _ => w.startsWith('werb'), // Werbung, Werbe-ID, werbefrei
    },
  );
  const short = {'tr': 'kısa', 'en': 'short', 'de': 'kurz'};
  if (mentionsAd && words.any((w) => w.startsWith(short[locale]!))) return "'${short[locale]}' with an ad";
  return null;
}

void main() {
  test('no string asks the player to watch anything, or calls an ad short', () {
    final hits = <String>[];
    for (final locale in _locales) {
      for (final e in _strings(locale).entries) {
        final why = _violation(e.value, locale);
        if (why != null) hits.add('app_$locale.arb ${e.key}: $why in "${e.value}"');
      }
    }
    expect(hits, isEmpty, reason: 'Name the reward; the REKLAM / AD / WERBUNG badge is the disclosure (karar 34).');
  });

  test('every locale has the disclosure nouns and screen-reader texts', () {
    for (final locale in _locales) {
      final s = _strings(locale);
      for (final key in const ['adTag', 'adA11y', 'premiumTag', 'premiumA11y']) {
        expect(s[key], isNotNull, reason: '$key in app_$locale.arb');
        expect(s[key]!.trim(), isNotEmpty, reason: '$key in app_$locale.arb');
        expect(_violation(s[key]!, locale), isNull, reason: '$key in app_$locale.arb');
      }
    }
  });

  test('the guard catches the wording it bans, and only whole words', () {
    expect(_violation('Devam Et · reklam izle', 'tr'), isNotNull);
    expect(_violation('REKLAMI İZLE', 'tr'), isNotNull, reason: 'Turkish capitals: İ is i');
    expect(_violation('Reklam izleyerek kazan', 'tr'), isNotNull);
    expect(_violation('Kısa bir reklam, 1 güçlendirici', 'tr'), isNotNull);
    expect(_violation('Continue · watch an ad', 'en'), isNotNull);
    expect(_violation('Watch a short video', 'en'), isNotNull);
    expect(_violation('Short ad, 1 power-up', 'en'), isNotNull);
    expect(_violation('Werbung ansehen, Serie retten', 'de'), isNotNull);
    expect(_violation('Sieh dir Werbung an', 'de'), isNotNull);
    expect(_violation('Kurze Werbung, 1 Power-up', 'de'), isNotNull);

    expect(_violation('En dolu 2 satır temizlenir. Oyun başına bir kez.', 'tr'), isNull);
    expect(_violation('Uygulama İzleme Şeffaflığı izni', 'tr'), isNull);
    expect(_violation('Short words count too', 'en'), isNull, reason: "'short' is only banned next to an ad");
    expect(_violation('Reklam', 'tr'), isNull);
  });
}

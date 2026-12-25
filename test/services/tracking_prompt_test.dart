// The iOS tracking prompt (ATT) speaks the player's language. Its purpose
// text is Turkish in Info.plist and English and German in en.lproj and
// de.lproj InfoPlist.strings, which the Xcode project builds into the app as
// one localized resource. Like every user-visible text, none of them asks the
// player to watch anything (karar 34).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _key = 'NSUserTrackingUsageDescription';

/// The tracking purpose in Info.plist.
String? _plistText() =>
    RegExp('<key>$_key</key>\\s*<string>([^<]*)</string>')
        .firstMatch(File('ios/Runner/Info.plist').readAsStringSync())
        ?.group(1);

/// The tracking purpose in [lang].lproj/InfoPlist.strings, or null.
String? _stringsText(String lang) {
  final file = File('ios/Runner/$lang.lproj/InfoPlist.strings');
  if (!file.existsSync()) return null;
  return RegExp('"$_key"\\s*=\\s*"((?:[^"\\\\]|\\\\.)*)"\\s*;').firstMatch(file.readAsStringSync())?.group(1);
}

/// The body of the pbxproj object `<id> /* <comment> */ = { ... };` whose
/// comment is [comment] and whose isa is [isa]; null if there is none.
String? _object(String pbxproj, String comment, String isa) {
  final m = RegExp('\\t\\t(\\w+) /\\* ${RegExp.escape(comment)} \\*/ = \\{\\s*isa = $isa;([\\s\\S]*?)\\n\\t\\t\\};')
      .firstMatch(pbxproj);
  return m == null ? null : '${m.group(1)}\n${m.group(2)}';
}

void main() {
  test('Turkish in Info.plist, English and German beside it', () {
    final tr = _plistText();
    expect(tr, isNotNull);
    expect(tr, startsWith('Bu izin yalnızca reklamların'));
    final en = _stringsText('en');
    final de = _stringsText('de');
    expect(en, "This is only used to make ads more relevant to you. The game works the same if you don't allow it.");
    expect(
      de,
      'Wird nur genutzt, um dir passendere Werbung zu zeigen. Das Spiel funktioniert genauso, wenn du es nicht erlaubst.',
    );
  });

  test('the Xcode project builds InfoPlist.strings (en, de) into the Runner app', () {
    final pbxproj = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    final group = _object(pbxproj, 'InfoPlist.strings', 'PBXVariantGroup');
    expect(group, isNotNull, reason: 'a localized InfoPlist.strings variant group');
    final groupId = group!.split('\n').first;
    for (final lang in const ['en', 'de']) {
      final ref = RegExp(
        '\\t\\t(\\w+) /\\* $lang \\*/ = \\{isa = PBXFileReference; [^\\n]*path = $lang\\.lproj/InfoPlist\\.strings;',
      ).firstMatch(pbxproj);
      expect(ref, isNotNull, reason: '$lang file reference');
      expect(group, contains('${ref!.group(1)} /* $lang */'), reason: '$lang in the variant group');
      expect(File('ios/Runner/$lang.lproj/InfoPlist.strings').existsSync(), isTrue);
    }
    // In the Runner group, next to Info.plist.
    expect(_object(pbxproj, 'Runner', 'PBXGroup'), contains('$groupId /* InfoPlist.strings */'));
    // Copied by the Runner target's Resources phase.
    final buildFile = RegExp(
      '(\\w+) /\\* InfoPlist.strings in Resources \\*/ = \\{isa = PBXBuildFile; fileRef = $groupId ',
    ).firstMatch(pbxproj);
    expect(buildFile, isNotNull, reason: 'a build file for the variant group');
    final target = _object(pbxproj, 'Runner', 'PBXNativeTarget')!;
    final phaseId = RegExp(r'(\w+) /\* Resources \*/').firstMatch(target)!.group(1)!;
    final phase = RegExp(
      '\\t\\t$phaseId /\\* Resources \\*/ = \\{\\s*isa = PBXResourcesBuildPhase;([\\s\\S]*?)\\n\\t\\t\\};',
    ).firstMatch(pbxproj)!.group(1)!;
    expect(phase, contains('${buildFile!.group(1)} /* InfoPlist.strings in Resources */'));
  });

  test('no tracking text asks the player to watch anything', () {
    final texts = {'tr': _plistText()!, 'en': _stringsText('en')!, 'de': _stringsText('de')!};
    final banned = RegExp(
      r'\b(izle|seyret|watch|video|ansehen|anschauen|angucken|anzusehen|sieh dir)',
      caseSensitive: false,
    );
    for (final e in texts.entries) {
      expect(banned.hasMatch(e.value), isFalse, reason: '${e.key}: ${e.value}');
    }
  });
}

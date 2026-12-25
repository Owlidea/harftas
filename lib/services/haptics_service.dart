import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What a moment should feel like (spec 10). [SystemHaptics] tunes each kind
/// to the platform; a refused move is never the long vibrate() buzz.
enum HapticKind {
  /// A piece lands; a joker letter is set; a reward chimes in.
  place,

  /// One word pops; a power-up works.
  word,

  /// Two or more words pop in one move: stronger than [word].
  combo,

  /// A move the game refused.
  invalid,

  /// A piece let go over the board where it does not fit: a gentle no.
  softInvalid,

  /// A piece is picked up, or the dragged piece snaps onto a new cell.
  snap,

  /// A real win: the board emptied, a new record.
  success,

  /// A tapped placement that does not fit.
  warning,

  /// Buttons and picking a piece by tap.
  button,
}

abstract interface class HapticsService {
  set enabled(bool v);
  void play(HapticKind kind);
}

/// Flutter's platform haptics, tuned per platform:
///
/// | kind        | iOS                  | Android                          |
/// |-------------|----------------------|----------------------------------|
/// | place       | light impact         | light impact                     |
/// | word        | medium impact        | medium impact                    |
/// | combo       | heavy impact         | two medium impacts, [comboGap]   |
/// | success     | success notification | vibrate()                        |
/// | warning     | warning notification | medium impact                    |
/// | invalid     | medium impact        | medium impact                    |
/// | softInvalid | light impact         | light impact                     |
/// | snap        | selection click      | nothing                          |
/// | button      | selection click      | selection click                  |
///
/// Android's heavy impact is a faint tick on most phones, so a combo there is
/// two firm taps; its notification haptics act only on API 30+, so a win
/// there is the plain vibrate(), the only long buzz in the game. Android's
/// selection click is too coarse to repeat on every cell of a drag. Other
/// platforms (the web build) take the Android column.
class SystemHaptics implements HapticsService {
  bool _enabled = true;

  /// The pause between the two taps of an Android combo.
  static const Duration comboGap = Duration(milliseconds: 70);

  @override
  set enabled(bool v) => _enabled = v;

  @override
  void play(HapticKind kind) {
    if (!_enabled) return;
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    switch (kind) {
      case HapticKind.place:
        HapticFeedback.lightImpact();
      case HapticKind.word:
        HapticFeedback.mediumImpact();
      case HapticKind.combo:
        if (ios) {
          HapticFeedback.heavyImpact();
        } else {
          HapticFeedback.mediumImpact();
          Timer(comboGap, () {
            if (_enabled) HapticFeedback.mediumImpact();
          });
        }
      case HapticKind.success:
        if (ios) {
          HapticFeedback.successNotification();
        } else {
          HapticFeedback.vibrate();
        }
      case HapticKind.warning:
        if (ios) {
          HapticFeedback.warningNotification();
        } else {
          HapticFeedback.mediumImpact();
        }
      case HapticKind.invalid:
        HapticFeedback.mediumImpact();
      case HapticKind.softInvalid:
        HapticFeedback.lightImpact();
      case HapticKind.snap:
        if (ios) HapticFeedback.selectionClick();
      case HapticKind.button:
        HapticFeedback.selectionClick();
    }
  }
}

class NoHaptics implements HapticsService {
  @override
  set enabled(bool v) {}
  @override
  void play(HapticKind kind) {}
}

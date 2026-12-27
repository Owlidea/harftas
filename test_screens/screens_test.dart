// Renders every main screen to PNG (docs/screenshots/) for visual review.
//
//   flutter test test_screens
//
// Not part of the default `flutter test` run (lives outside test/).
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/data/repositories.dart';
import 'package:harfblok/data/storage/json_store.dart';
import 'package:harfblok/data/storage/storage_backend.dart';
import 'package:harfblok/progress/profile.dart';
import 'package:harfblok/progress/progression.dart';
import 'package:harfblok/progress/streak.dart';
import 'package:harfblok/progress/summaries.dart';
import 'package:harfblok/services/ads_service.dart';
import 'package:harfblok/services/analytics.dart';
import 'package:harfblok/services/audio_service.dart';
import 'package:harfblok/services/consent_service.dart';
import 'package:harfblok/services/crash_reporter.dart';
import 'package:harfblok/services/haptics_service.dart';
import 'package:harfblok/services/notification_service.dart';
import 'package:harfblok/services/purchase_service.dart';
import 'package:harfblok/config/asset_paths.dart';
import 'package:harfblok/ui/components/app_icon.dart';
import 'package:harfblok/ui/components/game_look.dart';
import 'package:harfblok/ui/components/sprite_anim.dart';
import 'package:harfblok/ui/components/widgets.dart';
import 'package:harfblok/ui/game/board_art.dart';
import 'package:harfblok/ui/game/board_view.dart';
import 'package:harfblok/ui/game/fx_art.dart';
import 'package:harfblok/ui/game/game_controller.dart';
import 'package:harfblok/ui/game/tile_art.dart';
import 'package:harfblok/ui/screens/daily_screen.dart';
import 'package:harfblok/ui/screens/game_screen.dart';
import 'package:harfblok/ui/screens/intro_screen.dart';
import 'package:harfblok/ui/screens/missions_screen.dart';
import 'package:harfblok/ui/screens/settings_screen.dart';
import 'package:harfblok/ui/screens/store_screen.dart';
import 'package:harfblok/ui/screens/wordbook_stats_screens.dart';
import 'package:harfblok/ui/theme/app_theme.dart';
import 'package:harfblok/ui/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

final _now = DateTime.utc(2026, 11, 13, 9, 30);
const _outDir = 'docs/screenshots';

/// Real glyphs instead of test boxes: the app's own font (Nunito, full Turkish
/// coverage incl. ₺), registered exactly as the app does. Glyphs it lacks
/// (→ ↓ ✓) show as boxes here; on devices the system font fills them in.
Future<void> _loadFont() => loadAppFonts();

/// Example Kelime Defteri words and a last game's two words, per word language.
const _sampleWords = {
  'tr': ['KAR', 'ELMA', 'KALEM', 'ARABA', 'NAR', 'TAŞ', 'KİTAP', 'DENİZ', 'SALI', 'ÇAY', 'İNEK', 'ERİK'],
  'en': ['SUN', 'APPLE', 'LEMON', 'HOUSE', 'RUN', 'TEA', 'BOOK', 'RIVER', 'GREEN', 'CAT', 'PLANET', 'CLOUD'],
  'de': ['EIS', 'APFEL', 'BLUME', 'HAUS', 'GAS', 'TEE', 'BUCH', 'WASSER', 'SONNE', 'KATZE', 'GARTEN', 'WOLKE'],
};
const _lastGameWords = {
  'tr': [WordResult('KAR', 3), WordResult('ARABA', 14)],
  'en': [WordResult('SUN', 3), WordResult('LEMON', 21)],
  'de': [WordResult('EIS', 3), WordResult('BLUME', 21)],
};

Future<AppModel> _model(Directory dir, {required bool dark, String lang = 'tr'}) async {
  const crash = ConsoleCrashReporter();
  final store = JsonStore(MemoryBackend(), crash: crash);
  final services = AppServices(
    games: GameRepository(store),
    profiles: ProfileRepository(store),
    audio: SilentAudioService(),
    haptics: NoHaptics(),
    analytics: MemoryAnalytics(),
    crash: crash,
    ads: FakeAdsService(),
    purchases: FakePurchaseService(),
    notifications: NoopNotifications(),
    consent: NoConsentNeeded(),
  );
  final m = AppModel(services, clock: () => _now);
  await m.init(rootBundle);
  m.settings = AppSettings(themeMode: dark ? AppThemeMode.dark : AppThemeMode.light);
  await m.setWordLanguage(WordLanguage.byCode(lang)!);
  // Some history so screens are not empty.
  final today = m.today;
  m.profile.tutorialDone = true;
  m.profile.introSeen = true;
  await m.ensureAds(); // past the tutorial: consent asked, rewarded offers shown
  for (var i = 1; i <= 9; i++) {
    final d = today.addDays(-i);
    m.profile.daily[d.toString()] = DailyResult(
      score: 150 + i * 23,
      words: 8 + i,
      longestLength: 4 + i % 3,
      streakAfter: 10 - i,
    );
  }
  m.profile.streak = m.profile.streak.complete(today.addDays(-2)).streak.complete(today.addDays(-1)).streak;
  for (final w in _sampleWords[lang]!) {
    m.wordbook.add(w, w.length * 2, today.addDays(-3));
  }
  Progression.applyGameEnd(
    m.profile,
    m.wordbook,
    GameSummary(
      mode: GameMode.classic,
      score: 640,
      moves: 70,
      duration: const Duration(minutes: 4),
      words: _lastGameWords[lang]!,
      usedPowerups: false,
      bestStreak: 6,
      boardClears: 0,
      continued: false,
    ),
    today,
  );
  return m;
}

/// Store card captions per language: (raw shot, headline, subline).
const _cardCaptions = {
  'tr': [
    ('2_oyun', 'Blokları diz,\nkelimeyi patlat', 'Soldan sağa ya da yukarıdan aşağıya'),
    ('3_kombo', 'Tek hamlede iki kelime: kombo!', 'Seri yap, çarpanı büyüt'),
    ('4_gunluk_bulmaca', 'Her gün yeni\nbir bulmaca', 'Herkes aynı bloklarla oynar'),
    ('5_gorevler', 'Görevler, seviyeler, ödüller', 'Her gün yeni hedefler'),
    ('6_kelime_defteri', 'Kurduğun her kelime defterinde', ''),
    ('7_temalar', 'Sana uyan tema, rahat oyun', 'Renk körlüğü ve sol el desteği'),
    ('1_ana_ekran', '3 dilde oyna', 'Türkçe, İngilizce, Almanca · internetsiz'),
  ],
  'en': [
    ('2_oyun', 'Place blocks,\npop words', 'Read left to right or top to bottom'),
    ('3_kombo', 'Two words at once: combo!', 'Chain words, grow your multiplier'),
    ('4_gunluk_bulmaca', 'A new puzzle\nevery day', 'Everyone plays the same blocks'),
    ('5_gorevler', 'Missions, levels, rewards', 'New goals every day'),
    ('6_kelime_defteri', 'Every word in your Word Book', ''),
    ('7_temalar', 'Your theme, your way', 'Colour-blind and left-handed modes'),
    ('1_ana_ekran', 'Play in 3 languages', 'English, German, Turkish · offline'),
  ],
  'de': [
    ('2_oyun', 'Blöcke setzen,\nWörter knacken', 'Von links nach rechts oder von oben nach unten'),
    ('3_kombo', 'Zwei Wörter auf einmal: Kombo!', 'Wörter in Folge, Multiplikator steigt'),
    ('4_gunluk_bulmaca', 'Jeden Tag ein\nneues Rätsel', 'Alle spielen dieselben Blöcke'),
    ('5_gorevler', 'Missionen, Level, Belohnungen', 'Jeden Tag neue Ziele'),
    ('6_kelime_defteri', 'Jedes Wort in deiner Wortsammlung', ''),
    ('7_temalar', 'Dein Design, dein Spiel', 'Farbenblind- und Linkshänder-Modus'),
    ('1_ana_ekran', 'In 3 Sprachen spielen', 'Deutsch, Englisch, Türkisch · offline'),
  ],
};

/// One store card: the game's emerald ground, a caption in the display face
/// and the screenshot in a dark phone frame with a gold rim.
class _StoreCard extends StatelessWidget {
  const _StoreCard({required this.shot, required this.title, required this.subtitle});

  final ui.Image shot;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final w = size.width, h = size.height;
    final titleSize = w * 0.088;
    return GameBackdrop(
      child: LayoutBuilder(
        builder: (context, _) {
          // The phone fills what the caption leaves, keeping the shot's shape.
          final top = h * 0.045;
          final captionH = titleSize * 1.1 * 2 + (subtitle.isEmpty ? 0 : w * 0.05) + h * 0.035;
          final phoneH = h - top - captionH - h * 0.03;
          final phoneW = phoneH * shot.width / shot.height;
          final bezel = phoneW * 0.026;
          final radius = phoneW * 0.13;
          return Stack(
            children: [
              // Warm light behind the phone.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, 0.35),
                      radius: 0.75,
                      colors: [GameLook.goldPale.withValues(alpha: 0.16), GameLook.goldPale.withValues(alpha: 0)],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: w * 0.06,
                right: w * 0.06,
                top: top,
                height: captionH,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedText(title, size: titleSize, maxLines: 2, strokeWidth: titleSize * 0.2),
                    if (subtitle.isNotEmpty) ...[
                      SizedBox(height: w * 0.018),
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: 'AppFont',
                          fontWeight: FontWeight.w800,
                          fontSize: w * 0.04,
                          height: 1.15,
                          color: GameLook.goldPale,
                          shadows: const [Shadow(color: Color(0x99000000), offset: Offset(0, 1.5), blurRadius: 3)],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Positioned(
                left: (w - phoneW) / 2,
                top: top + captionH,
                width: phoneW,
                height: phoneH,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: GameLook.ink,
                    borderRadius: BorderRadius.circular(radius),
                    border: Border.all(color: GameLook.goldDeep, width: 1.6),
                    boxShadow: const [BoxShadow(color: Color(0x8C000000), blurRadius: 28, offset: Offset(0, 14))],
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(bezel),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(radius - bezel),
                      child: RawImage(image: shot, fit: BoxFit.cover, filterQuality: FilterQuality.high),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The game's tagline per language (header and search pictures).
const _taglines = {
  'tr': 'Blokları diz, kelimeyi patlat',
  'en': 'Place blocks, pop words',
  'de': 'Blöcke setzen, Wörter knacken',
};

/// A screenshot in the store cards' phone: dark bezel, gold rim, shadow.
class _Phone extends StatelessWidget {
  const _Phone({required this.shot, required this.height});
  final ui.Image shot;
  final double height;

  @override
  Widget build(BuildContext context) {
    final width = height * shot.width / shot.height;
    final bezel = width * 0.026;
    final radius = width * 0.13;
    return SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: GameLook.ink,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: GameLook.goldDeep, width: 1.6),
          boxShadow: const [BoxShadow(color: Color(0x8C000000), blurRadius: 28, offset: Offset(0, 14))],
        ),
        child: Padding(
          padding: EdgeInsets.all(bezel),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius - bezel),
            child: RawImage(image: shot, fit: BoxFit.cover, filterQuality: FilterQuality.high),
          ),
        ),
      ),
    );
  }
}

/// Header: logo and tagline in the middle (it survives any crop), a phone on
/// each side. Search: logo and tagline on top, three phones under them.
class _StoreBanner extends StatelessWidget {
  const _StoreBanner({required this.logo, required this.shots, required this.tagline, required this.search});
  final ui.Image logo;
  final List<ui.Image> shots;
  final String tagline;
  final bool search;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final w = size.width, h = size.height;
    // The Play feature graphic (1024x500) is narrower than the header: a
    // smaller title and the phones nearer the edges keep them apart.
    final narrow = !search && w / h < 2.2;
    final logoH = search ? h * 0.2 : (narrow ? h * 0.28 : h * 0.34);
    final logoW = logoH * logo.width / logo.height;
    final title = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        RawImage(image: logo, width: logoW, height: logoH, filterQuality: FilterQuality.high),
        SizedBox(height: h * 0.04),
        OutlinedText(tagline, size: search ? h * 0.055 : (narrow ? h * 0.054 : h * 0.064)),
      ],
    );
    final glow = DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, search ? 0.3 : 0),
          radius: 0.7,
          colors: [GameLook.goldPale.withValues(alpha: 0.14), GameLook.goldPale.withValues(alpha: 0)],
        ),
      ),
    );
    if (!search) {
      final phoneH = h * 1.05;
      return GameBackdrop(
        child: Stack(
          children: [
            Positioned.fill(child: glow),
            Positioned(left: w * (narrow ? 0.015 : 0.05), top: h * 0.1, child: _Phone(shot: shots[0], height: phoneH)),
            Positioned(right: w * (narrow ? 0.015 : 0.05), top: h * 0.16, child: _Phone(shot: shots[1], height: phoneH)),
            Center(child: title),
          ],
        ),
      );
    }
    final phoneH = h * 0.78;
    return GameBackdrop(
      child: Stack(
        children: [
          Positioned.fill(child: glow),
          Positioned(left: 0, right: 0, top: h * 0.06, child: Center(child: title)),
          Positioned(
            left: 0,
            right: 0,
            top: h * 0.42,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, s) in shots.indexed) ...[
                  if (i > 0) SizedBox(width: w * 0.04),
                  Padding(
                    padding: EdgeInsets.only(top: i == 1 ? 0 : h * 0.05),
                    child: _Phone(shot: s, height: phoneH),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// More Kelime Defteri words for the store pictures, so its list is full.
const _moreWords = {
  'tr': ['SÜT', 'KUŞ', 'GÜL', 'BAL', 'YOL', 'DAĞ', 'GÖL', 'SES', 'OKUL', 'KAPI', 'MASA', 'BULUT', 'ORMAN', 'KELİME', 'BAHÇE'],
  'en': ['CAR', 'DOG', 'HAT', 'SKY', 'MAP', 'PEN', 'ICE', 'OWL', 'LAMP', 'BIRD', 'TREE', 'MOON', 'WATER', 'GARDEN', 'STONE'],
  'de': ['OHR', 'ARM', 'TAG', 'ZUG', 'RAD', 'BAD', 'HUT', 'TOR', 'BERG', 'BAUM', 'MOND', 'TISCH', 'VOGEL', 'STRAND', 'LAMPE'],
};

/// A player some weeks in, for the store pictures: level 7, a 12-day streak
/// and a fuller Kelime Defteri.
void _season(AppModel m, String lang) {
  final today = m.today;
  var st = const DailyStreak();
  for (var i = 12; i >= 1; i--) {
    st = st.complete(today.addDays(-i)).streak;
  }
  m.profile.streak = st;
  for (final (i, w) in _moreWords[lang]!.indexed) {
    m.wordbook.add(w, w.length * 2, today.addDays(-4 - i % 9));
  }
  Progression.addXp(m.profile, 4800);
}

/// Holds the best word-making piece of the hand over the board, as a finger
/// would: the board lights the word it makes and shows its points.
Future<void> _holdOverWord(WidgetTester tester, GameController c, AppModel m) async {
  final e = m.engine!;
  final s = c.state;
  (int, int, int)? best;
  var bs = -1;
  for (var p = 0; p < 3; p++) {
    final piece = s.hand[p];
    if (piece == null) continue;
    for (final pos in Placement.positions(s.grid, piece.shape)) {
      final pv = e.preview(s, p, pos.x, pos.y)!;
      if (pv.hits.isEmpty) continue;
      // Longest word first; off the top rows, so its '+N' has room above it.
      final v =
          pv.hits.map((h) => h.word.length).reduce((a, b) => a > b ? a : b) * 1000 +
          (pos.y >= 2 ? 500 : 0) +
          pv.score.total;
      if (v > bs) {
        bs = v;
        best = (p, pos.x, pos.y);
      }
    }
  }
  if (best == null) return;
  final (p, x, y) = best;
  // Held a little above its cells, as a finger does: it still snaps there.
  final to = _dragPointerFor(c, p, x, y) - Offset(0, c.geometry!.step * 0.4);
  final from = tester.getCenter(find.byType(HandSlot).at(p));
  c.startDrag(p, from);
  for (var i = 1; i <= 12; i++) {
    final t = Curves.easeInOut.transform(i / 12);
    c.updateDrag(Offset.lerp(from, to, t)!);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(milliseconds: 300));
}

/// The finger position that drops hand piece [p] with its top-left cell on
/// (x, y): the inverse of GameController.dragTopLeft.
Offset _dragPointerFor(GameController c, int p, int x, int y) {
  final g = c.geometry!;
  final shape = c.state.hand[p]!.shape;
  final scaled = g.pieceSize(shape, Motion.dragScale);
  final size = g.pieceSize(shape);
  final tl = Offset(g.rect.left + g.padding + x * g.step, g.rect.top + g.padding + y * g.step);
  final dragTopLeft = tl - Offset(scaled.width - size.width, scaled.height - size.height) / 2;
  return dragTopLeft + Offset(scaled.width / 2, Motion.dragLift + scaled.height);
}

/// For the store: a tidy board (few stray letters) whose hand can make a long
/// word, from the greedy bot's games over several seeds and lengths.
GameState _showcaseBoard(AppModel m) {
  final e = m.engine!;
  GameState? best;
  var bs = -1 << 30;
  for (var seed = 1; seed <= 40; seed++) {
    for (final moves in const [6, 8, 10, 12]) {
      final s = _midGame(m, moves, seed: seed);
      if (s.isOver) continue;
      var filled = 0;
      for (var i = 0; i < 64; i++) {
        if (s.grid.isFilled(i)) filled++;
      }
      var longest = 0;
      for (var p = 0; p < 3; p++) {
        final piece = s.hand[p];
        if (piece == null) continue;
        for (final pos in Placement.positions(s.grid, piece.shape)) {
          if (pos.y < 2) continue;
          final pv = e.preview(s, p, pos.x, pos.y)!;
          for (final h in pv.hits) {
            if (h.word.length > longest) longest = h.word.length;
          }
        }
      }
      if (longest < 4) continue;
      // A long word first, then a board with some play on it but no clutter.
      final v = longest * 100 - (filled - 9).abs() * 6;
      if (v > bs) {
        bs = v;
        best = s;
      }
    }
  }
  return best ?? _midGame(m, 15);
}

/// A mid-game classic state built by a greedy bot.
GameState _midGame(AppModel m, int moves, {int seed = 42}) {
  final e = m.engine!;
  var s = e.newGame(seed: seed, mode: GameMode.classic, startedAt: _now, powerups: Map.of(m.profile.powerups));
  for (var i = 0; i < moves && !s.isOver; i++) {
    PlaceAction? best;
    var bs = -1;
    for (var p = 0; p < 3; p++) {
      final piece = s.hand[p];
      if (piece == null) continue;
      for (final pos in Placement.positions(s.grid, piece.shape)) {
        final v = e.preview(s, p, pos.x, pos.y)!.score.total;
        if (v > bs) {
          bs = v;
          best = PlaceAction(p, pos.x, pos.y);
        }
      }
    }
    if (best == null) {
      if (s.status == GameStatus.stuck) s = e.apply(s, const EndAction()).state;
      break;
    }
    s = e.apply(s, best).state;
  }
  return s;
}

// ignore_for_file: invalid_use_of_visible_for_testing_member
void main() {
  setUpAll(() async {
    // All entrance animations finished.
    var fakeMs = 1e9;
    GameController.debugNow = () => fakeMs += 1000;
    await _loadFont();
    await AssetIndex.load();
    await TileArt.load();
    await FxArt.load();
    await BoardArt.load();
    Directory(_outDir).createSync(recursive: true);
  });

  Future<void> shot(WidgetTester tester, GlobalKey key, String name) async {
    await tester.pump(const Duration(milliseconds: 1500));
    final images = find.byType(Image).evaluate();
    await tester.runAsync(() async {
      await Future.wait([
        for (final element in images)
          if ((element.widget as Image).image is AssetImage) precacheImage((element.widget as Image).image, element),
      ]);
    });
    await tester.pump();
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$_outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testWidgets('screens $mode', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('hb');
      final m = (await tester.runAsync(() => _model(dir, dark: dark)))!;
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: HarfBlokApp(model: m, locale: const Locale('tr')),
        ),
      );
      await tester.pump();
      await shot(tester, key, '01_home_$mode');

      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);

      // Daily gift: the chip on the home screen opens the sheet.
      await tester.tap(find.text('Hediye'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1400));
      await shot(tester, key, '14_daily_gift_$mode');
      nav.pop();
      await tester.pump(const Duration(milliseconds: 600));

      Future<void> open(Widget w, String name) async {
        nav.push(MaterialPageRoute(builder: (_) => w));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        await shot(tester, key, name);
        nav.pop();
        await tester.pump(const Duration(milliseconds: 600));
      }

      final g = _midGame(m, 14);
      nav.push(GameScreen.route(g));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await shot(tester, key, '02_game_$mode');

      // Board sprite effects frozen mid-flight (tile pop, dust puff, hammer,
      // joker, combo) over the real board.
      final c = (tester.state(find.byType(GameScreen)) as dynamic).c as GameController;
      final geo = c.geometry!;
      final clock = GameController.debugNow;
      const t = 5e9;
      GameController.debugNow = () => t;
      c.boardFx
        ..add(BoardFx(FxArt.sheet(FxArt.tilePop)!, geo.cellRect(1, 5).center, geo.cell * 2.6, t - 200))
        ..add(BoardFx(FxArt.sheet(FxArt.hammer)!, geo.cellRect(6, 1).center, geo.cell * 3.2, t - 300))
        ..add(BoardFx(FxArt.sheet(FxArt.joker)!, geo.cellRect(3, 3).center, geo.cell * 3.0, t - 230));
      c.comboFx = ComboFx(3, Offset(geo.rect.width * 0.66, geo.rect.height * 0.80), t - 330);
      c.frame.value++;
      await shot(tester, key, '11_board_fx_$mode');
      c.boardFx.clear();
      c.comboFx = null;
      GameController.debugNow = clock;

      // Board surface styles (level rewards).
      m.profile.unlockedBoardStyles.addAll(BoardArt.styles);
      for (final id in BoardArt.styles.skip(1)) {
        await tester.runAsync(() => m.updateSettings(m.settings.copyWith(boardStyleId: id)));
        await tester.pump();
        await shot(tester, key, '12_board_${id}_$mode');
      }
      await tester.runAsync(() => m.updateSettings(m.settings.copyWith(boardStyleId: 'plain')));
      await tester.pump();
      nav.pop();
      await tester.pump(const Duration(milliseconds: 600));

      final over = _midGame(m, 400);
      nav.push(GameScreen.route(over));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      await shot(tester, key, '03_game_over_$mode');
      nav.pop();
      await tester.pump(const Duration(milliseconds: 600));

      // First-run intro, pages 1 and 3.
      nav.push(IntroScreen.route(firstRun: true));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await shot(tester, key, '00_intro1_$mode');
      await tester.drag(find.byType(PageView), const Offset(-400, 0));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.drag(find.byType(PageView), const Offset(-400, 0));
      await tester.pump(const Duration(milliseconds: 600));
      await shot(tester, key, '00_intro3_$mode');
      nav.pop();
      await tester.pump(const Duration(milliseconds: 600));

      await open(const DailyScreen(), '04_daily_$mode');

      // A streak lost three days ago (shield spent): the rewarded repair offer.
      final streak = m.profile.streak;
      m.profile.streak = DailyStreak(
        current: 9,
        best: 9,
        lastPlayed: m.today.addDays(-3),
        shieldMonthUsed: m.today.monthKey,
      );
      await open(const DailyScreen(), '13_streak_repair_$mode');
      m.profile.streak = streak;
      await open(const MissionsScreen(), '05_missions_$mode');
      await open(const WordbookScreen(), '06_wordbook_$mode');
      await open(const SettingsScreen(), '07_settings_$mode');
      await open(const StatsScreen(), '08_stats_$mode');
      await open(const StoreScreen(), '09_store_$mode');
      m.dispose();
    });
  }

  // Mid-flight frames of the celebration sprite sheets on the dark board colour.
  testWidgets('celebrations', (tester) async {
    tester.view.physicalSize = const Size(340 * 3 * 2, 340 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: key,
          child: const ColoredBox(
            color: Color(0xFF16203A),
            child: Row(
              children: [
                SpriteAnim(AssetPaths.fxBoardClear, size: 340),
                SpriteAnim(AssetPaths.fxNewRecord, size: 340),
                SpriteAnim(AssetPaths.fxLevelUp, size: 340),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1500)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 520));
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$_outDir/10_celebrations.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    await tester.pump(const Duration(seconds: 2));
  });

  // The real resolve timeline, stepped with a fake clock: a combo move, the
  // hammer and the joker, one PNG per step in build/fx_frames (not committed).
  // Lets the effects be judged in motion without a device.
  testWidgets('effect timelines', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('hb');
    final m = (await tester.runAsync(() => _model(dir, dark: false)))!;
    final out = Directory('build/fx_frames')..createSync(recursive: true);
    final clock = GameController.debugNow;
    var now = 7e9;
    GameController.debugNow = () => now;
    addTearDown(() => GameController.debugNow = clock);

    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: HarfBlokApp(model: m, locale: const Locale('tr')),
      ),
    );
    await tester.pump();
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    final (start, move) = _comboMove(m);
    nav.push(GameScreen.route(start));
    await tester.pump();
    now += 2000;
    await tester.pump(const Duration(seconds: 2));
    final c = (tester.state(find.byType(GameScreen)) as dynamic).c as GameController;

    Future<void> frames(String name, int count, int stepMs) async {
      for (var i = 0; i < count; i++) {
        await tester.runAsync(() async {
          final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await b.toImage(pixelRatio: 1);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          File('${out.path}/${name}_${i.toString().padLeft(2, '0')}.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        });
        now += stepMs;
        await tester.pump(Duration(milliseconds: stepMs));
      }
    }

    Future<void> settle() async {
      now += 3000;
      await tester.pump(const Duration(seconds: 3));
    }

    // 1. A placement that explodes two words at once.
    final first = start.hand[move.pieceIndex]!.shape.cells.first;
    c
      ..tapPiece(move.pieceIndex)
      ..tapCell(Grid.indexOf(move.x + first.dx, move.y + first.dy));
    await tester.pump();
    await frames('word', 18, 80);
    await settle();

    // 2. Hammer on a filled cell.
    final filled = [
      for (var i = 0; i < 64; i++)
        if (c.state.grid.isFilled(i)) i,
    ];
    if (filled.isNotEmpty && c.state.powerup(PowerupType.hammer) > 0) {
      c
        ..tapPowerup(PowerupType.hammer)
        ..tapCell(filled[filled.length ~/ 2]);
      await tester.pump();
      await frames('hammer', 12, 70);
      await settle();
    }

    // 3. Joker on an empty cell.
    final empty = [
      for (var i = 0; i < 64; i++)
        if (!c.state.grid.isFilled(i)) i,
    ];
    if (empty.isNotEmpty && c.state.powerup(PowerupType.joker) > 0) {
      // Straight to the letter choice: going through tapCell would open the picker sheet over the board.
      c
        ..jokerCell = empty[empty.length ~/ 2]
        ..chooseJokerLetter('A');
      await tester.pump();
      await frames('joker', 10, 70);
      await settle();
    }
    GameController.debugNow = clock;
    m.dispose();
  });

  // Store screenshots at the stores' own sizes, light theme, into
  // docs/magaza-ham/<device>/. Run on demand:
  //   STORE_SHOTS=1 flutter test test_screens
  // iPhone 6.3" 1206x2622 (required by App Store Connect), 6.9" 1320x2868
  // (optional), iPad 13" 2064x2752, Play phone 1242x2208 (Play requires 16:9
  // or 9:16). The owner frames them with captions
  // (docs/magaza_ekran_goruntuleri.md).
  // One set per word language (UI in the same language) into
  // docs/magaza-ham/<lang>/<device>/; STORE_LANGS (default tr,en,de) and
  // STORE_DEVICES (default iphone-6.9,iphone-6.3,play-telefon) narrow it.
  final storeShots = Platform.environment['STORE_SHOTS'] == '1';
  final storeLangs = (Platform.environment['STORE_LANGS'] ?? 'tr,en,de').split(',');
  final storeDevices = (Platform.environment['STORE_DEVICES'] ?? 'iphone-6.9,iphone-6.3,play-telefon').split(',');
  for (final lang in storeLangs) {
    for (final (device, logical, dpr) in const [
      ('iphone-6.3', Size(402, 874), 3.0), // App Store's required size (2026): 1206x2622
      ('iphone-6.9', Size(440, 956), 3.0),
      ('ipad-13', Size(1032, 1376), 2.0),
      ('play-telefon', Size(414, 736), 3.0), // Play phone screenshots must be 9:16: 1242x2208
    ]) {
      testWidgets('store shots $lang $device', skip: !storeShots || !storeDevices.contains(device), (tester) async {
        tester.view.physicalSize = logical * dpr;
        tester.view.devicePixelRatio = dpr;
        if (device.startsWith('iphone')) {
          // An iPhone's status bar and home indicator: the store frame draws
          // them over these safe areas (store_premium_test.dart).
          final pad = FakeViewPadding(top: 62 * dpr, bottom: 34 * dpr);
          tester.view
            ..padding = pad
            ..viewPadding = pad;
        }
        addTearDown(tester.view.reset);
        final out = Directory('docs/magaza-ham/$lang/$device')..createSync(recursive: true);
        final dir = Directory.systemTemp.createTempSync('hb');
        final m = (await tester.runAsync(() => _model(dir, dark: false, lang: lang)))!;
        _season(m, lang);
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: HarfBlokApp(model: m, locale: Locale(lang)),
          ),
        );
        await tester.pump();
        final nav = tester.state<NavigatorState>(find.byType(Navigator).first);

        Future<void> save(String name, {bool settle = true}) async {
          if (settle) await tester.pump(const Duration(milliseconds: 1500));
          final images = find.byType(Image).evaluate();
          await tester.runAsync(() async {
            await Future.wait([
              for (final element in images)
                if ((element.widget as Image).image is AssetImage)
                  precacheImage((element.widget as Image).image, element),
            ]);
          });
          await tester.pump();
          await tester.runAsync(() async {
            final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final img = await b.toImage(pixelRatio: dpr);
            final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
            File('${out.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
          });
        }

        Future<void> open(Widget w, String name) async {
          nav.push(MaterialPageRoute(builder: (_) => w));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          await save(name);
          nav.pop();
          await tester.pump(const Duration(milliseconds: 600));
        }

        await save('1_ana_ekran');

        // The logo alone on a clear ground, for the header and search pictures.
        if (device == 'iphone-6.9') {
          final logoKey = GlobalKey();
          nav.push(
            PageRouteBuilder<void>(
              opaque: false,
              pageBuilder: (_, _, _) => Center(
                child: RepaintBoundary(key: logoKey, child: const Logo(height: 140)),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 1500));
          await tester.runAsync(() async {
            final b = logoKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final img = await b.toImage(pixelRatio: 5);
            final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
            File('docs/magaza-ham/$lang/logo.png').writeAsBytesSync(bytes!.buffer.asUint8List());
          });
          nav.pop();
          await tester.pump(const Duration(milliseconds: 600));
        }

        // A piece held over the board where it makes a word, on a fake clock.
        final clock = GameController.debugNow;
        var now = 9e9;
        GameController.debugNow = () => now;
        nav.push(GameScreen.route(_showcaseBoard(m))); // tidy board, a long word to make
        await tester.pump();
        now += 2000;
        await tester.pump(const Duration(seconds: 2));
        {
          final c = (tester.state(find.byType(GameScreen)) as dynamic).c as GameController;
          await _holdOverWord(tester, c, m);
          await save('2_oyun', settle: false);
          c.cancelDrag();
        }
        now += 1000;
        await tester.pump(const Duration(seconds: 1));
        nav.pop();
        await tester.pump(const Duration(milliseconds: 600));

        // A real two-word move, caught mid-explosion on a fake clock.
        final (start, move) = _comboMove(m);
        nav.push(GameScreen.route(start));
        await tester.pump();
        now += 2000;
        await tester.pump(const Duration(seconds: 2));
        final c = (tester.state(find.byType(GameScreen)) as dynamic).c as GameController;
        final first = start.hand[move.pieceIndex]!.shape.cells.first;
        c
          ..tapPiece(move.pieceIndex)
          ..tapCell(Grid.indexOf(move.x + first.dx, move.y + first.dy));
        await tester.pump();
        // 560 ms in: both words are bursting and the ×2 badge is up.
        final placedAt = now;
        while (now < placedAt + 560) {
          now += 40;
          await tester.pump(const Duration(milliseconds: 40));
        }
        await save('3_kombo', settle: false);
        now += 4000;
        await tester.pump(const Duration(seconds: 4));
        GameController.debugNow = clock;
        nav.pop();
        // Let the move's mission and level toasts play out before the next shots.
        for (var i = 0; i < 50; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }

        await open(const DailyScreen(), '4_gunluk_bulmaca');
        await open(const MissionsScreen(), '5_gorevler');
        await open(const WordbookScreen(), '6_kelime_defteri');
        await open(const SettingsScreen(), '7_temalar');
        m.dispose();
      });
    }
  }

  // Store cards: each raw shot in a phone frame on the game's own emerald
  // ground, with a caption in its display face. Drawn by the app's code, no
  // generated art. Reads docs/magaza-ham/<lang>/<device>/ (store shots first),
  // writes docs/magaza-1.2/<lang>/<device>/NN-<shot>.png:
  //   STORE_CARDS=1 flutter test test_screens --plain-name "store cards"
  final storeCards = Platform.environment['STORE_CARDS'] == '1';
  for (final lang in storeLangs) {
    for (final (device, logical, dpr) in const [
      ('iphone-6.3', Size(402, 874), 3.0),
      ('iphone-6.9', Size(440, 956), 3.0),
      ('play-telefon', Size(414, 736), 3.0),
    ]) {
      testWidgets('store cards $lang $device', skip: !storeCards || !storeDevices.contains(device), (tester) async {
        tester.view.physicalSize = logical * dpr;
        tester.view.devicePixelRatio = dpr;
        addTearDown(tester.view.reset);
        final src = 'docs/magaza-ham/$lang/$device';
        final out = Directory('docs/magaza-1.2/$lang/$device')..createSync(recursive: true);
        for (final (i, (shot, title, subtitle)) in _cardCaptions[lang]!.indexed) {
          final bytes = File('$src/$shot.png').readAsBytesSync();
          final image = (await tester.runAsync(() async {
            final codec = await ui.instantiateImageCodec(bytes);
            return (await codec.getNextFrame()).image;
          }))!;
          final key = GlobalKey();
          await tester.pumpWidget(
            RepaintBoundary(
              key: key,
              child: MediaQuery(
                data: MediaQueryData(size: logical, devicePixelRatio: dpr),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: DefaultTextStyle(
                    style: const TextStyle(fontFamily: 'AppFont'),
                    child: _StoreCard(shot: image, title: title, subtitle: subtitle),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.runAsync(() async {
            final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final img = await b.toImage(pixelRatio: dpr);
            final png = await img.toByteData(format: ui.ImageByteFormat.png);
            final n = (i + 1).toString().padLeft(2, '0');
            File('${out.path}/$n-$shot.png').writeAsBytesSync(png!.buffer.asUint8List());
          });
          image.dispose();
        }
      });
    }
  }

  // App Store header (3840x1646), search result (3840x2560) and Play feature
  // graphic (1024x500) pictures: the
  // logo and tagline between phones showing the game, on the emerald ground.
  // Needs the store shots of iphone-6.9 (and their logo.png) first:
  //   STORE_BANNERS=1 flutter test test_screens --plain-name "store banners"
  final storeBanners = Platform.environment['STORE_BANNERS'] == '1';
  for (final lang in storeLangs) {
    for (final (kind, logical) in const [('header', Size(1280, 1646 / 3)), ('search', Size(1280, 2560 / 3)), ('feature', Size(1024 / 3, 500 / 3))]) {
      testWidgets('store banners $lang $kind', skip: !storeBanners, (tester) async {
        const dpr = 3.0;
        tester.view.physicalSize = logical * dpr;
        tester.view.devicePixelRatio = dpr;
        addTearDown(tester.view.reset);
        final src = 'docs/magaza-ham/$lang';
        Future<ui.Image> load(String path) async => (await tester.runAsync(() async {
          final codec = await ui.instantiateImageCodec(File(path).readAsBytesSync());
          return (await codec.getNextFrame()).image;
        }))!;
        final logo = await load('$src/logo.png');
        final shots = [
          for (final s in kind == 'search' ? ['4_gunluk_bulmaca', '2_oyun', '3_kombo'] : ['2_oyun', '3_kombo'])
            await load('$src/iphone-6.9/$s.png'),
        ];
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MediaQuery(
              data: MediaQueryData(size: logical, devicePixelRatio: dpr),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: _StoreBanner(logo: logo, shots: shots, tagline: _taglines[lang]!, search: kind == 'search'),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(() async {
          final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await b.toImage(pixelRatio: dpr);
          final png = await img.toByteData(format: ui.ImageByteFormat.png);
          final out = Directory('docs/magaza-1.2/$lang')..createSync(recursive: true);
          final name = switch (kind) {
            'header' => '08-urun-sayfasi-baslik-3840x1646',
            'search' => '09-arama-sonucu-3840x2560',
            _ => '10-play-one-cikan-gorsel-1024x500',
          };
          File('${out.path}/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
        });
      });
    }
  }

  // Raw App Preview footage per word language: 886x1920, 30 fps, H.264 with a
  // silent stereo track (App Store Connect wants an audio track), ~27 s, into
  // docs/magaza-video/<lang>/. The app is drawn by its own code on a fake
  // clock; frames go straight to ffmpeg. Run on demand:
  //   PREVIEW_VIDEO=1 flutter test test_screens --plain-name "preview video"
  final previewVideo = Platform.environment['PREVIEW_VIDEO'] == '1';
  for (final lang in storeLangs) {
    testWidgets('preview video $lang', skip: !previewVideo, timeout: const Timeout(Duration(minutes: 20)), (
      tester,
    ) async {
      const logical = Size(443, 960), dpr = 2.0, fps = 30;
      tester.view.physicalSize = logical * dpr;
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);
      final out = Directory('docs/magaza-video/$lang')..createSync(recursive: true);
      final dir = Directory.systemTemp.createTempSync('hb');
      final m = (await tester.runAsync(() => _model(dir, dark: false, lang: lang)))!;
      _season(m, lang);
      final clock = GameController.debugNow;
      var now = 9e9;
      GameController.debugNow = () => now;
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: HarfBlokApp(model: m, locale: Locale(lang)),
        ),
      );
      await tester.pump();
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);

      final ff = (await tester.runAsync(
        () => Process.start('ffmpeg', [
          '-y', '-loglevel', 'error',
          '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', '886x1920', '-r', '$fps', '-i', '-',
          '-f', 'lavfi', '-i', 'anullsrc=channel_layout=stereo:sample_rate=44100',
          '-shortest', '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-profile:v', 'high', '-level', '4.0',
          '-crf', '16', '-r', '$fps', '-c:a', 'aac', '-b:a', '128k', '-movflags', '+faststart',
          '${out.path}/app_preview_$lang.mp4',
        ]),
      ))!;

      Future<void> precache() async {
        final images = find.byType(Image).evaluate().toList();
        await tester.runAsync(() async {
          await Future.wait([
            for (final element in images)
              if ((element.widget as Image).image is AssetImage) precacheImage((element.widget as Image).image, element),
          ]);
        });
      }

      Future<void> frame() async {
        now += 1000 / fps;
        await tester.pump(const Duration(microseconds: 1000000 ~/ fps));
        await tester.runAsync(() async {
          final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await b.toImage(pixelRatio: dpr);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
          img.dispose();
          ff.stdin.add(bytes!.buffer.asUint8List());
          await ff.stdin.flush();
        });
      }

      Future<void> hold(double seconds) async {
        for (var i = 0; i < (seconds * fps).round(); i++) {
          await frame();
        }
      }

      Future<void> push(Widget w, double seconds) async {
        nav.push(MaterialPageRoute(builder: (_) => w));
        await tester.pump();
        await precache();
        await hold(seconds);
        nav.pop();
        await hold(0.5);
      }

      // 1. Straight into a classic game (its push is not filmed): the greedy
      // bot drags pieces as a finger would, preferring words and combos.
      nav.push(GameScreen.route(_midGame(m, 8)));
      await tester.pump();
      now += 700;
      await tester.pump(const Duration(milliseconds: 700));
      await precache();
      await hold(0.6);
      final c = (tester.state(find.byType(GameScreen)) as dynamic).c as GameController;
      final e = m.engine!;
      for (var move = 0; move < 10; move++) {
        final s = c.state;
        if (s.isOver) break;
        (int, int, int)? best;
        var bs = -1;
        for (var p = 0; p < 3; p++) {
          final piece = s.hand[p];
          if (piece == null) continue;
          for (final pos in Placement.positions(s.grid, piece.shape)) {
            final pv = e.preview(s, p, pos.x, pos.y)!;
            final v = pv.hits.length * 10000 + pv.score.total;
            if (v > bs) {
              bs = v;
              best = (p, pos.x, pos.y);
            }
          }
        }
        if (best == null) break;
        final (p, x, y) = best;
        final from = tester.getCenter(find.byType(HandSlot).at(p));
        final to = _dragPointerFor(c, p, x, y);
        var picked = c.startDrag(p, from);
        if (!picked) {
          await hold(0.3); // a fresh hand is still being dealt
          picked = c.startDrag(p, from);
        }
        if (picked) {
          await hold(0.07);
          const steps = 15; // half a second, on a gentle arc
          for (var i = 1; i <= steps; i++) {
            final t = Curves.easeInOutCubic.transform(i / steps);
            c.updateDrag(Offset.lerp(from, to, t)! - Offset(0, math.sin(t * math.pi) * 36));
            await frame();
          }
          await hold(0.12);
          c.endDrag();
        } else {
          final first = s.hand[p]!.shape.cells.first;
          c
            ..tapPiece(p)
            ..tapCell(Grid.indexOf(x + first.dx, y + first.dy));
        }
        await hold(1.15);
      }
      await hold(0.4);
      nav.pop();
      await hold(0.6);

      // 2. Daily Puzzle and Kelime Defteri, then Home to close.
      await push(const DailyScreen(), 2.4);
      await push(const WordbookScreen(), 1.8);
      await hold(1.6);

      await tester.runAsync(() async {
        await ff.stdin.close();
        expect(await ff.exitCode, 0);
      });
      GameController.debugNow = clock;
      m.dispose();
    });
  }
}

/// A classic position (reached by a greedy bot) and a placement in it that
/// explodes at least two words.
(GameState, PlaceAction) _comboMove(AppModel m) {
  final e = m.engine!;
  // The best-looking combo over many seeds: long words on a tidy board.
  (GameState, PlaceAction)? found;
  var fs = -1 << 30;
  for (var seed = 1; seed < 400 && (found == null || seed <= 60); seed++) {
    var s = e.newGame(seed: seed, mode: GameMode.classic, startedAt: _now, powerups: Map.of(m.profile.powerups));
    for (var i = 0; i < 60 && !s.isOver; i++) {
      PlaceAction? best;
      var bs = -1;
      for (var p = 0; p < 3; p++) {
        final piece = s.hand[p];
        if (piece == null) continue;
        for (final pos in Placement.positions(s.grid, piece.shape)) {
          final pv = e.preview(s, p, pos.x, pos.y)!;
          if (pv.hits.length >= 2) {
            var filled = 0;
            for (var c = 0; c < 64; c++) {
              if (s.grid.isFilled(c)) filled++;
            }
            final letters = pv.hits.fold<int>(0, (a, h) => a + h.word.length);
            final v = letters * 10 - filled * 3;
            if (v > fs) {
              fs = v;
              found = (s, PlaceAction(p, pos.x, pos.y));
            }
          }
          if (pv.score.total > bs) {
            bs = pv.score.total;
            best = PlaceAction(p, pos.x, pos.y);
          }
        }
      }
      if (best == null) break;
      s = e.apply(s, best).state;
    }
  }
  if (found != null) return found;
  throw StateError('no combo position found');
}

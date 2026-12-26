// Every grant reaches the running game (karar 26). A classic game in progress
// owns its power-up counts and copies them over the profile after each move,
// so a power-up that reached only the profile is gone after the next move.
// So the game screen takes grants into its game at once
// (AppModel.inventoryVersion, GameController.adoptGrants), grants that arrive
// while the app is still starting wait for the saved game to be restored, and
// Devam Et brings back what the game-over sheet paid out.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/config/app_info.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/data/repositories.dart';
import 'package:harfblok/data/storage/json_store.dart';
import 'package:harfblok/data/storage/storage_backend.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/progress/levels.dart';
import 'package:harfblok/progress/profile.dart';
import 'package:harfblok/services/ads_service.dart';
import 'package:harfblok/services/crash_reporter.dart';
import 'package:harfblok/services/purchase_service.dart';
import 'package:harfblok/ui/components/app_icon.dart';
import 'package:harfblok/ui/game/board_view.dart';
import 'package:harfblok/ui/game/stuck_panel.dart';
import 'package:harfblok/ui/game/game_controller.dart';
import 'package:harfblok/ui/screens/game_screen.dart';
import 'package:harfblok/ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_rig.dart';

final _now = DateTime.utc(2026, 11, 24, 9);
const _tr = Locale('tr');
final _l = lookupL10n(_tr);

/// What the crash reporter was told, by reason.
class _Crashes implements CrashReporter {
  final reasons = <String?>[];
  @override
  void record(Object error, StackTrace? stack, {String? reason, bool fatal = false}) => reasons.add(reason);
  @override
  void log(String message) {}
}

/// rootBundle with the dictionaries of [language] (all of them when null)
/// held back until [open]: the app is up and its profile loaded, but the
/// saved classic game is not restored yet.
class _HeldBundle extends AssetBundle {
  _HeldBundle({this.language});
  final String? language;
  final _open = Completer<void>();

  void open() => _open.complete();

  @override
  Future<ByteData> load(String key) async {
    final held = key.startsWith('assets/dict/') && (language == null || key.endsWith('_$language.bin'));
    if (held) await _open.future;
    return rootBundle.load(key);
  }
}

/// rootBundle whose dictionaries do not load.
class _BrokenBundle extends AssetBundle {
  @override
  Future<ByteData> load(String key) async {
    if (key.startsWith('assets/dict/')) throw FlutterError('no dictionary: $key');
    return rootBundle.load(key);
  }
}

JsonStore _store([MemoryBackend? backend]) =>
    JsonStore(backend ?? MemoryBackend(), crash: const ConsoleCrashReporter());

/// A classic game left in progress in [store] by an earlier launch, one move
/// in; returns it as saved.
Future<GameState> _leaveGameInProgress(JsonStore store) async {
  final first = await buildTestApp(store: store, clock: () => _now);
  first.newClassicGame();
  final s = await playOneMove(first);
  first.dispose();
  return s;
}

/// A pack purchase of [productId] an earlier launch started and left open
/// (its payment waited for approval), saved in [store]'s profile: the store's
/// history grants one purchase of it ([_approved]).
Future<void> _openAttempt(JsonStore store, String productId) async {
  final profiles = ProfileRepository(store);
  final p = await profiles.loadProfile();
  p.packAttempts.add(PackAttempt(id: 'pending-$productId', productId: productId, startedAt: _now));
  await profiles.saveProfile(p);
}

/// The purchase the store's history lists once that payment is approved.
PackRecord _approved(String productId) =>
    PackRecord(productId, transactionId: 'approved-$productId', purchasedAt: _now);

/// Storage that stops writing once [writesLeft] runs out, as an app closed
/// right then would: what was written stays, the rest never lands.
class _ClosingBackend extends MemoryBackend {
  int? writesLeft;
  @override
  Future<void> write(String name, String value) async {
    final left = writesLeft;
    if (left != null) {
      if (left <= 0) return;
      writesLeft = left - 1;
    }
    await super.write(name, value);
  }
}

/// Lets [init] run until [done] (it may wait on real dictionary decoding).
Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 500 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(done(), isTrue, reason: 'startup got stuck');
}

/// Waits, in real time, until the move [c] resolves has finished.
Future<void> _settled(GameController c) async {
  for (var i = 0; i < 200 && c.phase == UiPhase.resolving; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  expect(c.phase, isNot(UiPhase.resolving));
}

/// Places the first piece that fits, with the taps a player makes: the piece,
/// then the cell under its first square.
void _tapFirstFit(GameController c) {
  final s = c.state;
  for (var p = 0; p < s.hand.length; p++) {
    final piece = s.hand[p];
    if (piece == null) continue;
    final pos = Placement.positions(s.grid, piece.shape);
    if (pos.isEmpty) continue;
    final first = piece.shape.cells.first;
    c.tapPiece(p);
    c.tapCell(Grid.indexOf(pos.first.x + first.dx, pos.first.y + first.dy));
    expect(c.state.actions.last, isA<PlaceAction>(), reason: 'the tap placed the piece');
    return;
  }
  fail('nothing fits');
}

/// A classic game where nothing fits, with 1 Joker left: the board is full
/// but for single holes, and each piece in hand needs four cells.
GameState _stuckGame(AppModel m) {
  final e = m.engine!;
  Piece piece(ShapeFamily f) {
    final shape = ShapeCatalog.byFamily[f]!.first;
    return Piece(shape, List.filled(shape.size, 'E'));
  }

  final s = e.newGame(
    seed: 5,
    mode: GameMode.classic,
    startedAt: m.clock(),
    powerups: {PowerupType.refresh: 0, PowerupType.joker: 1, PowerupType.hammer: 0},
  );
  return e.revalidate(
    s.copyWith(
      grid: Grid.fromRows([
        '.EEE.EEE',
        'EEEEEEEE',
        'EE.EEE.E',
        'EEEEEEEE',
        '.EEE.EEE',
        'EEEEEEEE',
        'EE.EEE.E',
        'EEEEEEEE',
      ]),
      hand: <Piece?>[piece(ShapeFamily.i4), piece(ShapeFamily.o4), piece(ShapeFamily.i4)],
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('an open game takes grants at once', () {
    test('a power-up added while the game is open is usable at once and survives the next move', () async {
      final m = await buildTestApp(clock: () => _now);
      final c = GameController(app: m, state: m.newClassicGame());
      addTearDown(c.dispose);
      var notified = 0;
      c.addListener(() => notified++);
      final start = c.state.powerup(PowerupType.hammer);

      final version = m.inventoryVersion.value;
      m.addPowerup(PowerupType.hammer, 2);
      expect(m.inventoryVersion.value, version + 1);
      expect(c.state.powerup(PowerupType.hammer), start + 2, reason: 'in the game now, not after a move');
      expect(c.phase, UiPhase.idle);
      expect(notified, 1, reason: 'the screen redraws the bar');

      _tapFirstFit(c);
      expect(c.state.powerup(PowerupType.hammer), start + 2);
      expect(m.profile.powerups[PowerupType.hammer], start + 2, reason: 'the save after the move keeps it');
      await _settled(c);
      expect(c.phase, UiPhase.idle);
      expect(m.savedClassic!.powerup(PowerupType.hammer), start + 2);
      // The game explains its own counts: a replay agrees.
      final s = c.state;
      final replayed = m.engine!.replay(
        seed: s.seed,
        mode: s.mode,
        startedAt: s.startedAt,
        initialPowerups: s.initialPowerups,
        actions: s.actions,
      );
      expect(replayed.powerup(PowerupType.hammer), start + 2);
      m.dispose();
    });

    test('a pack bought while the game is open reaches it', () async {
      final purchases = FakePurchaseService(clock: () => _now);
      final m = await buildTestApp(purchases: purchases, clock: () => _now);
      final c = GameController(app: m, state: m.newClassicGame());
      addTearDown(c.dispose);
      final start = Map.of(c.state.powerups);

      expect(await m.buy(AppInfo.productPowerupsSmall, entry: 'refill'), PurchaseOutcome.purchased);
      await Future<void>.delayed(Duration.zero);
      for (final t in PowerupType.values) {
        expect(c.state.powerup(t), start[t]! + AppInfo.powerupsSmallAmount, reason: t.name);
      }
      _tapFirstFit(c);
      for (final t in PowerupType.values) {
        expect(m.profile.powerups[t], start[t]! + AppInfo.powerupsSmallAmount, reason: 'after a move: ${t.name}');
      }
      m.dispose();
    });

    test('a stuck game stays stuck, shows the new count, and can use it', () async {
      final m = await buildTestApp(clock: () => _now);
      final stuck = _stuckGame(m);
      expect(stuck.status, GameStatus.stuck);
      await m.saveGame(stuck, null);
      final c = GameController(app: m, state: m.savedClassic!);
      addTearDown(c.dispose);
      expect(c.phase, UiPhase.stuck);
      var notified = 0;
      c.addListener(() => notified++);

      m.addPowerup(PowerupType.hammer);
      expect(c.phase, UiPhase.stuck, reason: 'a grant moves no tile');
      expect(c.state.status, GameStatus.stuck);
      expect(c.state.powerup(PowerupType.hammer), 1);
      expect(c.state.powerup(PowerupType.joker), 1);
      expect(notified, 1);

      // The panel's Çekiç row works now: it breaks a tile and is spent.
      c.tapPowerup(PowerupType.hammer);
      expect(c.phase, UiPhase.pickHammerCell);
      c.tapCell(Grid.indexOf(1, 0));
      expect(c.state.actions.last, isA<HammerAction>());
      expect(c.state.powerup(PowerupType.hammer), 0);
      expect(m.profile.powerups[PowerupType.hammer], 0);
      await _settled(c);
      expect(c.phase, UiPhase.stuck, reason: 'one hole more is still too small for the hand');
      m.dispose();
    });

    test('a grant never changes the phase mid-move, mid-drag or mid-pick', () async {
      final m = await buildTestApp(clock: () => _now);
      final c = GameController(app: m, state: m.newClassicGame());
      addTearDown(c.dispose);
      var refresh = c.state.powerup(PowerupType.refresh);

      void grant(UiPhase during) {
        m.addPowerup(PowerupType.refresh);
        refresh++;
        expect(c.phase, during, reason: 'still $during');
        expect(c.state.powerup(PowerupType.refresh), refresh, reason: 'taken during $during');
      }

      // While a move resolves.
      _tapFirstFit(c);
      expect(c.phase, UiPhase.resolving);
      grant(UiPhase.resolving);
      await _settled(c);
      expect(c.phase, UiPhase.idle);

      // While a piece is dragged (no board measured: it hovers off the board).
      final piece = c.state.hand.indexWhere((p) => p != null);
      expect(c.startDrag(piece, Offset.zero), isTrue);
      grant(UiPhase.dragging);
      c.cancelDrag();
      expect(c.phase, UiPhase.idle);

      // While a Çekiç target is picked.
      c.tapPowerup(PowerupType.hammer);
      grant(UiPhase.pickHammerCell);
      c.tapPowerup(PowerupType.hammer); // put it back
      expect(c.phase, UiPhase.idle);

      // While the Joker's letter is picked.
      c.tapPowerup(PowerupType.joker);
      c.tapCell(List.generate(64, (i) => i).firstWhere((i) => !c.state.grid.isFilled(i)));
      expect(c.phase, UiPhase.pickJokerLetter);
      grant(UiPhase.pickJokerLetter);
      c.chooseJokerLetter(null);
      expect(c.phase, UiPhase.idle);

      expect(m.profile.powerups[PowerupType.refresh], refresh);
      m.dispose();
    });

    test('a tutorial board takes no grants', () async {
      final m = await buildTestApp(clock: () => _now);
      final s = m.newClassicGame();
      final c = GameController(app: m, state: s, tutorial: true);
      addTearDown(c.dispose);
      var notified = 0;
      c.addListener(() => notified++);

      m.addPowerup(PowerupType.hammer, 2);
      expect(m.savedClassic!.powerup(PowerupType.hammer), s.powerup(PowerupType.hammer) + 2);
      expect(identical(c.state, s), isTrue, reason: 'the tutorial keeps its own board');
      expect(c.adoptGrants(), isFalse);
      expect(notified, 0);
      m.dispose();
    });

    test('the daily puzzle, which has no power-ups, takes none', () async {
      final m = await buildTestApp(clock: () => _now);
      final daily = await m.dailyGame();
      final c = GameController(app: m, state: daily, dailyDay: m.today);
      addTearDown(c.dispose);
      m.newClassicGame(); // a classic game paused meanwhile gets the grant
      m.addPowerup(PowerupType.joker);
      expect(identical(c.state, daily), isTrue);
      expect(c.state.powerups.values, everyElement(0));
      expect(m.savedClassic!.actions.single, isA<GrantAction>());
      m.dispose();
    });

    test('a closed game no longer listens', () async {
      final m = await buildTestApp(clock: () => _now);
      final c = GameController(app: m, state: m.newClassicGame());
      final s = c.state;
      c.dispose();
      m.addPowerup(PowerupType.hammer);
      expect(identical(c.state, s), isTrue);
      expect(m.savedClassic!.actions.single, isA<GrantAction>(), reason: 'the saved game has it for next time');
      m.dispose();
    });

    test('Devam Et brings back what the game-over sheet paid: a 2× XP level-up reward', () async {
      final m = await buildTestApp(clock: () => _now);
      // One XP short of level 2, whose reward is a Çekiç.
      m.profile.totalXp = Levels.xpToNext(1) - 1;
      expect(Levels.rewardFor(2).powerup, PowerupType.hammer);
      final over = finishedClassicGame(m);
      await m.saveGame(over, null); // the last move: saved, and no game runs any more
      final c = GameController(app: m, state: over);
      addTearDown(c.dispose);
      expect(m.savedClassic, isNull);
      final before = over.powerup(PowerupType.hammer);

      expect(await c.doubleXp(), RewardOutcome.rewarded);
      expect(Levels.fromTotalXp(m.profile.totalXp).level, 2);
      expect(m.profile.powerups[PowerupType.hammer], before + 1);
      expect(c.state.powerup(PowerupType.hammer), before, reason: 'a finished game takes no grants');

      expect(await c.continueGame(), RewardOutcome.rewarded);
      expect(c.state.continueUsed, isTrue);
      expect(c.state.powerup(PowerupType.hammer), before + 1, reason: 'in the game Devam Et brought back');
      expect(m.profile.powerups[PowerupType.hammer], before + 1, reason: 'not undone by its save');
      expect(identical(m.savedClassic, c.state), isTrue);
      await _settled(c);
      expect(c.phase, UiPhase.idle);
      _tapFirstFit(c);
      expect(m.profile.powerups[PowerupType.hammer], before + 1, reason: 'nor by the next move');
      m.dispose();
    });
  });

  group('grants during startup wait for the saved game', () {
    test('a pack the store delivers at launch lands in the restored game and survives its next move', () async {
      final store = _store();
      final left = await _leaveGameInProgress(store);
      await _openAttempt(store, AppInfo.productPowerupsSmall);
      final crashes = _Crashes();
      final m = await buildTestApp(
        store: store,
        crash: crashes,
        // The store's history at launch lists the pack whose payment was
        // approved while the app was closed.
        purchases: FakePurchaseService(history: [_approved(AppInfo.productPowerupsSmall)]),
        clock: () => _now,
      );
      final s = m.savedClassic!;
      expect(s.seed, left.seed, reason: 'the saved game was restored');
      expect(s.actions.whereType<GrantAction>(), hasLength(1));
      for (final t in PowerupType.values) {
        expect(s.powerup(t), left.powerup(t) + AppInfo.powerupsSmallAmount, reason: t.name);
      }
      final stored = await store.read('game_classic', GameState.fromJson);
      expect(stored!.actions.whereType<GrantAction>(), hasLength(1), reason: 'saved with the game');

      await playOneMove(m);
      for (final t in PowerupType.values) {
        expect(m.profile.powerups[t], left.powerup(t) + AppInfo.powerupsSmallAmount, reason: 'after a move: ${t.name}');
      }
      expect(crashes.reasons, isEmpty);
      m.dispose();
    });

    test('while the dictionaries load: Premium at once; the gifts and a pack reach the saved game', () async {
      final store = _store();
      final left = await _leaveGameInProgress(store);
      final purchases = FakePurchaseService(grantOnInit: [AppInfo.productRemoveAds], clock: () => _now);
      final bundle = _HeldBundle();
      final m = newTestModel(store: store, purchases: purchases, clock: () => _now);
      final starting = m.init(bundle);
      await _until(() => m.profileLoaded);
      await Future<void>.delayed(Duration.zero);
      expect(m.ready, isFalse);
      expect(m.savedClassic, isNull, reason: 'not restored yet');
      expect(m.profile.adsRemoved, isTrue, reason: 'a flag does not wait');
      expect(m.profile.unlockedThemes, contains(PremiumPerks.themeId), reason: 'nor does its theme');

      // The gift chip and the Shop work meanwhile.
      final gift = m.openDailyGift()!;
      expect(await m.buy(AppInfo.productPowerupsSmall, entry: 'store'), PurchaseOutcome.purchased);
      await Future<void>.delayed(Duration.zero);
      final other = PowerupType.values.firstWhere((t) => t != gift);
      expect(
        m.profile.powerups[gift],
        left.powerup(gift) + PremiumPerks.dailyGift + AppInfo.powerupsSmallAmount,
        reason: "the gift (an owner's two) and the pack are in the profile at once",
      );
      expect(
        m.profile.powerups[other],
        left.powerup(other) + AppInfo.powerupsSmallAmount,
        reason: 'the welcome gift waits for the saved game',
      );
      expect(m.premiumWelcomePending, isFalse);

      bundle.open();
      await starting;
      expect(m.ready, isTrue);
      final s = m.savedClassic!;
      expect(s.seed, left.seed);
      expect(
        s.actions.whereType<GrantAction>(),
        hasLength(2),
        reason: 'what the profile gained meanwhile (the gift, the pack), then the welcome gift',
      );
      expect(m.premiumWelcomePending, isTrue, reason: 'Home says it');
      int want(PowerupType t) =>
          left.powerup(t) +
          PremiumPerks.welcomeEach +
          AppInfo.powerupsSmallAmount +
          (t == gift ? PremiumPerks.dailyGift : 0);
      for (final t in PowerupType.values) {
        expect(s.powerup(t), want(t), reason: t.name);
        expect(m.profile.powerups[t], want(t), reason: t.name);
      }
      await playOneMove(m);
      for (final t in PowerupType.values) {
        expect(m.profile.powerups[t], want(t), reason: 'after a move: ${t.name}');
      }
      m.dispose();
    });

    test('Play waits for the saved game, even one in another word language', () async {
      final store = _store();
      final first = await buildTestApp(store: store, clock: () => _now);
      await first.setWordLanguage(WordLanguage.english);
      first.newClassicGame();
      final left = await playOneMove(first);
      await first.setWordLanguage(WordLanguage.turkish); // new games in Turkish again
      first.dispose();

      final bundle = _HeldBundle(language: 'en');
      final m = newTestModel(store: store, clock: () => _now);
      final starting = m.init(bundle);
      await _until(() => m.engine != null);
      expect(m.wordLanguage, WordLanguage.turkish);
      expect(m.ready, isFalse, reason: 'a new game now would take the place of the English one');
      bundle.open();
      await starting;
      expect(m.ready, isTrue);
      expect(m.savedClassic!.seed, left.seed);
      expect(m.savedClassic!.language, 'en');
      m.dispose();
    });

    test('a grant during a failed load reaches the game the retry restores', () async {
      final store = _store();
      final left = await _leaveGameInProgress(store);
      await _openAttempt(store, AppInfo.productPowerupsSmall);
      final crashes = _Crashes();
      final m = newTestModel(
        store: store,
        crash: crashes,
        purchases: FakePurchaseService(history: [_approved(AppInfo.productPowerupsSmall)]),
        clock: () => _now,
      );
      await m.init(_BrokenBundle());
      expect(m.loadError, isNotNull);
      expect(crashes.reasons, ['data load']);
      expect(m.ready, isFalse);
      for (final t in PowerupType.values) {
        expect(m.profile.powerups[t], left.powerup(t) + AppInfo.powerupsSmallAmount, reason: 'saved with the ledger');
      }

      await m.loadData(rootBundle); // Tekrar dene
      expect(m.loadError, isNull);
      expect(m.ready, isTrue);
      expect(m.savedClassic!.seed, left.seed);
      await playOneMove(m);
      for (final t in PowerupType.values) {
        expect(m.profile.powerups[t], left.powerup(t) + AppInfo.powerupsSmallAmount, reason: t.name);
      }
      expect(crashes.reasons, ['data load']);
      m.dispose();
    });

    test('with no game left running, a launch grant goes to the profile and the next game', () async {
      // The app closed on a game-over sheet: that game is recorded on launch.
      final backend = MemoryBackend();
      final first = await buildTestApp(store: _store(backend), clock: () => _now);
      await first.saveGame(finishedClassicGame(first), null);
      first.dispose();
      final copy = MemoryBackend()..data.addAll(backend.data);

      final without = await buildTestApp(store: _store(copy), clock: () => _now);
      await _openAttempt(_store(backend), AppInfo.productPowerupsLarge);
      final m = await buildTestApp(
        store: _store(backend),
        purchases: FakePurchaseService(history: [_approved(AppInfo.productPowerupsLarge)]),
        clock: () => _now,
      );
      expect(m.recoveredResult, isNotNull, reason: 'recorded on launch');
      expect(m.savedClassic, isNull);
      final next = m.newClassicGame();
      for (final t in PowerupType.values) {
        final want = without.profile.powerups[t]! + AppInfo.powerupsLargeAmount;
        expect(m.profile.powerups[t], want, reason: t.name);
        expect(next.powerup(t), want, reason: 'the next game starts with it: ${t.name}');
      }
      without.dispose();
      m.dispose();

      // And with no saved game at all: a new install whose pack, bought
      // during its first launch, the store lists at the next one.
      final freshStore = _store();
      await _openAttempt(freshStore, AppInfo.productPowerupsSmall);
      final fresh = await buildTestApp(
        store: freshStore,
        purchases: FakePurchaseService(history: [_approved(AppInfo.productPowerupsSmall)]),
        clock: () => _now,
      );
      final starter = PlayerProfile.starterPowerups + AppInfo.powerupsSmallAmount;
      expect(fresh.profile.powerups.values, everyElement(starter));
      expect(fresh.newClassicGame().powerups.values, everyElement(starter));
      fresh.dispose();
    });

    test('a gift taken while the dictionaries load survives the app closing before the game is back', () async {
      final backend = MemoryBackend();
      final left = await _leaveGameInProgress(_store(backend));
      final bundle = _HeldBundle();
      final m = newTestModel(store: _store(backend), clock: () => _now);
      unawaited(m.init(bundle));
      await _until(() => m.profileLoaded);
      final gift = m.openDailyGift()!;
      await pumpEventQueue();
      m.dispose(); // closed while the dictionaries still load

      final next = await buildTestApp(store: _store(backend), clock: () => _now);
      final s = next.savedClassic!;
      expect(s.seed, left.seed);
      expect(s.powerup(gift), left.powerup(gift) + 1, reason: 'the restore hands the game what the profile holds');
      await playOneMove(next);
      expect(next.profile.powerups[gift], left.powerup(gift) + 1, reason: 'not undone by the next move');
      expect(next.dailyGiftAvailable, isFalse, reason: 'taken once');
      next.dispose();
    });

    test('closed right after the grant\'s first write: the pack is in, once, at the next launch', () async {
      final backend = _ClosingBackend();
      final left = await _leaveGameInProgress(_store(backend));
      final purchases = FakePurchaseService(clock: () => _now)..nextOutcome = PurchaseOutcome.pending;
      final m = await buildTestApp(store: _store(backend), purchases: purchases, clock: () => _now);
      expect(m.savedClassic!.seed, left.seed);
      expect(await m.buy(AppInfo.productPowerupsSmall, entry: 'store'), PurchaseOutcome.pending);
      await pumpEventQueue();

      backend.writesLeft = 1; // the app is closed as the grant is saved
      purchases.deliverLater(AppInfo.productPowerupsSmall);
      await pumpEventQueue();
      m.dispose();
      backend.writesLeft = null;

      final next = await buildTestApp(
        store: _store(backend),
        purchases: FakePurchaseService(history: purchases.history, clock: () => _now),
        clock: () => _now,
      );
      final s = next.savedClassic!;
      expect(s.seed, left.seed);
      for (final t in PowerupType.values) {
        expect(s.powerup(t), left.powerup(t) + AppInfo.powerupsSmallAmount, reason: 'once, in the game: ${t.name}');
      }
      expect(next.profile.packAttempts, isEmpty);
      next.dispose();
    });

    test('closed right after a power-up is used: it is never given back', () async {
      final backend = _ClosingBackend();
      final left = await _leaveGameInProgress(_store(backend));
      final m = await buildTestApp(store: _store(backend), clock: () => _now);
      final had = m.savedClassic!.powerup(PowerupType.refresh);
      expect(had, greaterThan(0));
      final used = m.engineFor(left.language)!.apply(m.savedClassic!, const RefreshAction()).state;
      backend.writesLeft = 1; // closed as the move is saved
      unawaited(m.saveGame(used, null));
      await pumpEventQueue();
      m.dispose();
      backend.writesLeft = null;

      final next = await buildTestApp(store: _store(backend), clock: () => _now);
      final s = next.savedClassic!;
      final spent = s.actions.whereType<RefreshAction>().length - left.actions.whereType<RefreshAction>().length;
      expect(s.powerup(PowerupType.refresh) + spent, had, reason: 'used and gone, or not used: never both');
      next.dispose();
    });
  });

  group('the game screen', () {
    setUpAll(() async {
      await loadAppFonts(); // the test font's square glyphs would overflow
      await AssetIndex.load();
      var fakeMs = 1e9;
      GameController.debugNow = () => fakeMs += 1000;
    });
    tearDownAll(() => GameController.debugNow = null);

    Future<AppModel> home(WidgetTester tester, {PurchaseService? purchases}) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final m = (await tester.runAsync(() => buildTestApp(purchases: purchases, clock: () => _now)))!;
      m.profile
        ..tutorialDone = true
        ..introSeen = true;
      await tester.pumpWidget(HarfBlokApp(model: m, locale: _tr));
      await tester.pump(const Duration(milliseconds: 1500));
      return m;
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    /// Opens [s] on the game screen; returns the screen's controller.
    Future<GameController> play(WidgetTester tester, GameState s) async {
      tester.state<NavigatorState>(find.byType(Navigator).first).push(GameScreen.route(s));
      await settle(tester);
      return tester.widget<BoardView>(find.byType(BoardView)).controller;
    }

    testWidgets('a pack bought with the game open is on the bar at once and stays after a move', (tester) async {
      final semantics = tester.ensureSemantics();
      final purchases = FakePurchaseService();
      final m = await home(tester, purchases: purchases);
      final c = await play(tester, m.newClassicGame());
      final start = c.state.powerup(PowerupType.hammer);
      Finder hammer(int n) => find.bySemanticsLabel(_l.a11yPowerup(_l.powerupHammer, n));
      expect(hammer(start), findsOneWidget);

      // An in-game offer sells it with the game open.
      expect(await m.buy(AppInfo.productPowerupsSmall, entry: 'refill'), PurchaseOutcome.purchased);
      // The grant lands, and the next frame shows it (a still board asks for
      // no frame before, 1.2).
      await tester.pump();
      await tester.pump();
      final now = start + AppInfo.powerupsSmallAmount;
      expect(hammer(now), findsOneWidget, reason: 'on the bar without a move');

      _tapFirstFit(c);
      await settle(tester);
      expect(c.phase, UiPhase.idle);
      expect(hammer(now), findsOneWidget, reason: 'kept after the move');
      expect(m.profile.powerups[PowerupType.hammer], now);

      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });

    testWidgets('stuck: a grant shows on the panel at once and its tile works', (tester) async {
      final semantics = tester.ensureSemantics();
      final m = await home(tester);
      await m.saveGame(_stuckGame(m), null);
      final c = await play(tester, m.savedClassic!);
      expect(c.phase, UiPhase.stuck);
      expect(find.byType(StuckPanel), findsOneWidget);
      expect(find.text(_l.stuckTitle), findsOneWidget);
      Finder tile(String name, int n, String desc) => find.bySemanticsLabel('${_l.a11yPowerup(name, n)}. $desc');
      // None left: the tile offers more (the refill sheet) instead of a 0.
      expect(find.bySemanticsLabel('${_l.a11yPowerupEmpty(_l.powerupHammer)} ${_l.powerupHammerDesc}'), findsOneWidget);
      expect(tile(_l.powerupHammer, 0, _l.powerupHammerDesc), findsNothing);

      m.addPowerup(PowerupType.hammer);
      await tester.pump();
      expect(c.phase, UiPhase.stuck, reason: 'still stuck: a grant moves no tile');
      expect(tile(_l.powerupJoker, 1, _l.powerupJokerDesc), findsOneWidget);
      final hammer = tile(_l.powerupHammer, 1, _l.powerupHammerDesc);
      expect(hammer, findsOneWidget, reason: 'the tile can be used now');

      await tester.tap(hammer);
      await tester.pump();
      expect(c.phase, UiPhase.pickHammerCell);
      expect(find.text(_l.hammerPickCell), findsOneWidget);

      semantics.dispose();
      expect(tester.takeException(), isNull);
      m.dispose();
    });
  });
}

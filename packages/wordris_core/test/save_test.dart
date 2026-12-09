import 'dart:convert';

import 'package:test/test.dart';
import 'package:wordris_core/wordris_core.dart';

/// A store of strings, as the device keeps them.
class _Strings {
  final Map<String, String> values = {};

  SaveVault vault() =>
      SaveVault(read: (key) => values[key], write: (k, v) => values[k] = v);
}

/// A save with something in every group.
SaveGame _played({required int Function() today}) {
  final game = SaveGame.fresh(today: today);
  final progress = game.progress;
  progress.startAttempt(1);
  progress.completeLevel(1, stars: 3, moves: 4, score: 20);
  progress.startAttempt(2);
  progress.recordLoss(2);
  progress.startAttempt(2);
  progress.completeLevel(2, stars: 2, moves: 9, score: 31, continued: true);
  progress.unlockThrough(6);
  progress.recordBonus(1, BonusTier.silver, 104);
  progress.recordEndless(
    'tr',
    const EndlessRecord(score: 140, stage: 4, words: 17),
  );
  progress.freeContinueUsed = true;
  progress.countRewardedAd();
  progress.countRewardedAd();

  final jokers = game.jokers;
  jokers.giveLessonGift(JokerKind.hint);
  jokers.claimDailyGift(today());
  jokers.adWatchedFor(JokerKind.wild, today());
  jokers.levelWon(
    1,
    stars: 3,
    firstCompletion: true,
    firstTry: true,
    usedJoker: false,
  );
  jokers.longWordMade();

  game.stats
    ..wordsMade(['KAR', 'MASA', 'KALEMLİK'], 'tr')
    ..chainMade(3)
    ..endlessGameEnded()
    ..dayPlayed(today());
  game.tutorialSeen.addAll({'joker_hint', 'endless_intro'});
  return game;
}

void main() {
  const day = 20000;

  group('save and load', () {
    test('every group reads back as it was written', () {
      final strings = _Strings();
      final written = _played(today: () => day);
      strings.vault().store(written);

      final load = strings.vault().load(today: () => day);
      expect(load.problem, isNull);
      final game = load.game;
      expect(game.toJson(), written.toJson());

      final progress = game.progress;
      expect(progress.nextLevel, 6);
      expect(progress.level(1)?.stars, 3);
      expect(progress.level(1)?.firstTry, isTrue);
      expect(progress.level(2)?.bestScore, 31);
      expect(progress.level(2)?.firstTry, isFalse);
      expect(progress.attempts(2), 2);
      expect(progress.bonus(1)?.tier, BonusTier.silver);
      expect(progress.endlessBest('tr')?.stage, 4);
      expect(progress.freeContinueUsed, isTrue);
      expect(progress.rewardedAdsToday, 2);

      final jokers = game.jokers;
      expect(jokers.stock(JokerKind.hint), 2);
      expect(jokers.stock(JokerKind.wild), 1);
      expect(jokers.threeStarCount, 1);
      expect(jokers.streakCount, 1);
      expect(jokers.longWordCount, 1);
      expect(jokers.giftCycleDay, 1);
      // Taken once: not again, today or after a reload.
      expect(jokers.giftWaits(day), isFalse);
      expect(jokers.giveLessonGift(JokerKind.hint), isNull);
      expect(jokers.adCanPayFor(JokerKind.wild, day), isFalse);

      final stats = game.stats;
      expect(stats.totalWords, 3);
      expect(stats.wordsOfLength(3), 1);
      expect(stats.wordsOfLength(7), 1);
      expect(stats.longestWord, 'KALEMLİK');
      expect(stats.longestWordLanguage, 'tr');
      expect(stats.bestChain, 3);
      expect(stats.endlessGames, 1);
      expect(stats.streakOn(day), 1);
      expect(game.tutorialSeen, {'joker_hint', 'endless_intro'});
    });

    test('a first visit starts a fresh save without a problem', () {
      final load = _Strings().vault().load(today: () => day);
      expect(load.problem, isNull);
      expect(load.startedOver, isFalse);
      expect(load.game.progress.nextLevel, 1);
      expect(load.game.createdDay, day);
    });

    test('changes reach the listener', () {
      final game = SaveGame.fresh(today: () => day);
      var changes = 0;
      game.onChange = () => changes++;
      game.progress.startAttempt(1);
      game.jokers.grant(JokerKind.eraser, JokerSource.ad);
      game.stats.wordsMade(['KAR'], 'tr');
      expect(changes, 3);
    });

    test('a reset leaves neither the save nor its backup', () {
      final strings = _Strings();
      final vault = strings.vault();
      vault.store(_played(today: () => day));
      vault.store(_played(today: () => day)..progress.unlockThrough(9));
      vault.reset(SaveGame.fresh(today: () => day));

      strings.values['save.v1'] = 'cut sh';
      final load = strings.vault().load(today: () => day);
      expect(load.fromBackup, isTrue);
      expect(load.game.progress.nextLevel, 1);
    });
  });

  group('broken saves', () {
    test('an unreadable save falls back to the previous good one', () {
      final strings = _Strings();
      final vault = strings.vault();
      vault.store(_played(today: () => day));
      vault.store(_played(today: () => day)..progress.unlockThrough(9));
      expect(strings.values['save.v1.bak'], isNotNull);

      strings.values['save.v1'] = '{"v":1,"progress":';
      final load = strings.vault().load(today: () => day);
      expect(load.problem, SaveProblem.corrupt);
      expect(load.fromBackup, isTrue);
      expect(load.startedOver, isFalse);
      expect(load.game.progress.nextLevel, 6);
    });

    test('with the backup broken too, the game starts over', () {
      final strings = _Strings()
        ..values['save.v1'] = 'not json'
        ..values['save.v1.bak'] = '[1, 2, 3]';
      final load = strings.vault().load(today: () => day);
      expect(load.problem, SaveProblem.corrupt);
      expect(load.startedOver, isTrue);
      expect(load.game.progress.nextLevel, 1);
      expect(load.game.jokers.stock(JokerKind.hint), 0);
    });

    for (final (name, text) in [
      ('a field of the wrong type', '{"v":1,"progress":{"nextLevel":"7"}}'),
      ('a level record cut short', '{"v":1,"progress":{"levels":{"3":{}}}}'),
      (
        'a stock that is not a number',
        '{"v":1,"jokers":{"stock":{"hint":[]}}}',
      ),
      ('no version', '{"progress":{"nextLevel":7}}'),
      ('a list', '[]'),
      ('an empty text', ''),
    ]) {
      test('$name starts over without throwing', () {
        final strings = _Strings()..values['save.v1'] = text;
        final load = strings.vault().load(today: () => day);
        expect(load.startedOver, isTrue);
        expect(load.problem, SaveProblem.corrupt);
        expect(load.game.progress.nextLevel, 1);
      });
    }

    test('a store that refuses to read or write does not stop the game', () {
      final vault = SaveVault(
        read: (_) => throw StateError('private browsing'),
        write: (_, _) => throw StateError('quota'),
      );
      final load = vault.load(today: () => day);
      expect(load.game.progress.nextLevel, 1);
      vault.store(load.game);
    });
  });

  group('versions', () {
    test('a save from a newer version starts over', () {
      final newer = _played(today: () => day).toJson()
        ..['v'] = SaveGame.version + 1;
      final strings = _Strings()..values['save.v1'] = jsonEncode(newer);
      final load = strings.vault().load(today: () => day);
      expect(load.problem, SaveProblem.version);
      expect(load.startedOver, isTrue);
      expect(load.game.progress.nextLevel, 1);
    });

    test('a save from before the first version starts over', () {
      final older = _played(today: () => day).toJson()..['v'] = 0;
      final strings = _Strings()..values['save.v1'] = jsonEncode(older);
      final load = strings.vault().load(today: () => day);
      expect(load.problem, SaveProblem.version);
      expect(load.game.progress.nextLevel, 1);
    });

    test('a save without the fields added later reads them as zero', () {
      final strings = _Strings()
        ..values['save.v1'] = jsonEncode({
          'v': 1,
          'progress': {'nextLevel': 12},
        });
      final load = strings.vault().load(today: () => day);
      expect(load.problem, isNull);
      expect(load.game.progress.nextLevel, 12);
      expect(load.game.stats.totalWords, 0);
      expect(load.game.jokers.giftWaits(day), isTrue);
    });
  });

  group('days', () {
    test('the daily streak grows on the next day and ends after a gap', () {
      final stats = PlayerStats()..dayPlayed(day);
      stats.dayPlayed(day);
      expect(stats.streakOn(day), 1);
      stats.dayPlayed(day + 1);
      expect(stats.streakOn(day + 1), 2);
      expect(stats.streakOn(day + 2), 2);
      // A day missed.
      expect(stats.streakOn(day + 3), 0);
      stats.dayPlayed(day + 3);
      expect(stats.streakOn(day + 3), 1);
      expect(stats.bestStreak, 2);
    });

    test('a clock set back changes neither the streak nor the counters', () {
      var today = day + 1;
      final game = SaveGame.fresh(today: () => today);
      game.stats
        ..dayPlayed(day)
        ..dayPlayed(day + 1);
      game.progress.countRewardedAd();
      game.jokers.adWatchedFor(JokerKind.hint, today);

      today = day - 5;
      game.stats.dayPlayed(today);
      expect(game.stats.streakOn(day + 1), 2);
      expect(game.progress.rewardedAdsToday, 1);
      expect(game.jokers.adJokersOn(today), 1);
      expect(game.jokers.giftWaits(today), isTrue);
      game.jokers.claimDailyGift(day + 1);
      expect(game.jokers.giftWaits(today), isFalse);
    });

    test('the daily counters start over on a new day, after a reload too', () {
      var today = day;
      final strings = _Strings();
      final game = _played(today: () => today);
      strings.vault().store(game);

      today = day + 1;
      final next = strings.vault().load(today: () => today).game;
      expect(next.progress.rewardedAdsToday, 0);
      expect(next.jokers.adJokersOn(today), 0);
      expect(next.jokers.giftWaits(today), isTrue);
      expect(next.jokers.claimDailyGift(today)?.cycleDay, 2);
      expect(next.stats.streakOn(today), 1);
      next.stats.dayPlayed(today);
      expect(next.stats.streakOn(today), 2);
    });

    test('the gift cycle starts over after a day without a visit', () {
      final strings = _Strings();
      strings.vault().store(_played(today: () => day));
      final later = strings.vault().load(today: () => day + 2).game;
      expect(later.jokers.claimDailyGift(day + 2)?.cycleDay, 1);
      expect(later.stats.streakOn(day + 2), 0);
    });
  });
}

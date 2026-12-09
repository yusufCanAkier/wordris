import 'package:test/test.dart';
import 'package:wordris_core/wordris_core.dart';

void main() {
  group('an ad between two games', () {
    late DateTime now;
    late InterstitialPacer pacer;

    void wait(Duration time) => now = now.add(time);

    setUp(() {
      now = DateTime(2026, 12, 9, 14);
      pacer = InterstitialPacer(clock: () => now);
    });

    test('does not come in the first levels', () {
      wait(const Duration(hours: 1));

      expect(pacer.allows(completedLevels: 0), isFalse);
      expect(
        pacer.allows(completedLevels: GameConfig.adsAfterLevel - 1),
        isFalse,
      );
      expect(pacer.allows(completedLevels: GameConfig.adsAfterLevel), isTrue);
    });

    test('does not come in the first four minutes after opening the app', () {
      expect(pacer.allows(completedLevels: 40), isFalse);

      wait(const Duration(minutes: 3, seconds: 59));
      expect(pacer.allows(completedLevels: 40), isFalse);

      wait(const Duration(seconds: 1));
      expect(pacer.allows(completedLevels: 40), isTrue);
    });

    test('leaves ninety seconds between two ads', () {
      wait(const Duration(minutes: 10));
      expect(pacer.allows(completedLevels: 40), isTrue);
      pacer.adShown();

      expect(pacer.allows(completedLevels: 40), isFalse);
      wait(const Duration(seconds: 89));
      expect(pacer.allows(completedLevels: 40), isFalse);
      wait(const Duration(seconds: 1));
      expect(pacer.allows(completedLevels: 40), isTrue);
    });

    test('asking does not count as an ad', () {
      wait(const Duration(minutes: 10));

      expect(pacer.allows(completedLevels: 40), isTrue);
      expect(pacer.allows(completedLevels: 40), isTrue);
    });

    test('waits anew after an ad shown early, as a rewarded one is', () {
      wait(const Duration(minutes: 3, seconds: 30));
      pacer.adShown();

      wait(const Duration(seconds: 60));
      expect(pacer.allows(completedLevels: 40), isFalse);
      wait(const Duration(seconds: 30));
      expect(pacer.allows(completedLevels: 40), isTrue);
    });

    test('a clock set back delays an ad by no more than the usual waits', () {
      wait(const Duration(minutes: 10));
      pacer.adShown();

      wait(const Duration(days: -2));
      expect(pacer.allows(completedLevels: 40), isFalse);
      wait(GameConfig.interstitialFirstAfter);
      expect(pacer.allows(completedLevels: 40), isTrue);
    });
  });
}

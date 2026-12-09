import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';
import 'package:wordris/app/feedback/key_value_store.dart';
import 'package:wordris/app/feedback/key_value_store_native.dart';
import 'package:wordris/app/feedback/settings.dart';
import 'package:wordris/app/launch_options.dart';
import 'package:wordris/app/wordris_app.dart';
import 'package:wordris_core/wordris_core.dart';

/// The device's preferences as the tests see them; they outlive the stores
/// opened on them the way the device outlives the app.
final class _Device extends InMemorySharedPreferencesAsync {
  _Device([super.data = const {}]) : super.withData();

  bool refusesReads = false;
  bool refusesWrites = false;
  bool neverAnswers = false;
  final written = <String>[];

  @override
  Future<Set<String>> getKeys(
    GetPreferencesParameters parameters,
    SharedPreferencesOptions options,
  ) {
    if (neverAnswers) return Completer<Set<String>>().future;
    if (refusesReads) throw StateError('no preferences');
    return super.getKeys(parameters, options);
  }

  @override
  Future<bool> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) {
    if (refusesWrites) throw StateError('disk full');
    written.add(key);
    return super.setString(key, value, options);
  }

  Future<Map<String, Object>> get contents => getPreferences(
    const GetPreferencesParameters(filter: PreferencesFilters()),
    const SharedPreferencesOptions(),
  );
}

_Device _useDevice([Map<String, Object> data = const {}]) {
  final device = _Device(data);
  SharedPreferencesAsyncPlatform.instance = device;
  return device;
}

void main() {
  group('the store of the native apps', () {
    test('opens on the app preferences outside the browser', () async {
      _useDevice();

      final store = await openKeyValueStore();

      expect(store, isA<PrefsKeyValueStore>());
      expect((store as PrefsKeyValueStore).isPersistent, isTrue);
    });

    test('what is written is there after the app is closed', () async {
      _useDevice();

      final first = await PrefsKeyValueStore.open();
      expect(first.read('lang'), isNull);
      first.write('lang', 'tr');
      first.write('sound', 'off');
      // Read back at once, before the device has answered.
      expect(first.read('lang'), 'tr');
      await pumpEventQueue();

      final second = await PrefsKeyValueStore.open();
      expect(second.read('lang'), 'tr');
      expect(second.read('sound'), 'off');
      expect(second.read('haptics'), isNull);
    });

    test('the last of several writes to a key wins', () async {
      _useDevice();

      final store = await PrefsKeyValueStore.open();
      store.write('lang', 'tr');
      store.write('lang', 'en');
      store.write('lang', 'tr');
      await pumpEventQueue();

      expect((await PrefsKeyValueStore.open()).read('lang'), 'tr');
    });

    test('keeps its keys apart with the wordris prefix', () async {
      final device = _useDevice({
        'wordris.lang': 'en',
        'lang': 'de',
        'AppleLanguages': ['tr-TR'],
        'wordris.sound': 3,
      });

      final store = await PrefsKeyValueStore.open();
      expect(store.read('lang'), 'en');
      expect(store.read('AppleLanguages'), isNull);
      // Something that is not text is not ours.
      expect(store.read('sound'), isNull);

      store.write('haptics', 'off');
      await pumpEventQueue();
      expect(device.written, ['wordris.haptics']);
      expect((await device.contents)['lang'], 'de');
    });

    test('the settings and the save survive a restart', () async {
      _useDevice();

      final first = await PrefsKeyValueStore.open();
      AppSettings(first)
        ..soundOn = false
        ..gameLanguage = 'tr';
      final played = SaveGame.fresh(today: () => 100);
      played.stats.wordsMade(['KALEM', 'İĞNE'], 'tr');
      SaveVault(read: first.read, write: first.write).store(played);
      await pumpEventQueue();

      final second = await PrefsKeyValueStore.open();
      final settings = AppSettings(second);
      expect(settings.soundOn, isFalse);
      expect(settings.hapticsOn, isTrue);
      expect(settings.gameLanguage, 'tr');
      final load = SaveVault(
        read: second.read,
        write: second.write,
      ).load(today: () => 101);
      expect(load.problem, isNull);
      expect(load.game.stats.totalWords, 2);
      expect(load.game.stats.longestWord, 'KALEM');
      expect(load.game.createdDay, 100);
    });

    test('the backup of the save is kept on the device too', () async {
      final device = _useDevice();

      final store = await PrefsKeyValueStore.open();
      final vault = SaveVault(read: store.read, write: store.write);
      final game = SaveGame.fresh(today: () => 100);
      vault.store(game);
      game.stats.wordsMade(['KALEM'], 'tr');
      vault.store(game);
      await pumpEventQueue();

      expect(
        (await device.contents).keys,
        containsAll(['wordris.save.v1', 'wordris.save.v1.bak']),
      );
    });

    test('a device that cannot be read gives a store for the visit', () async {
      final device = _useDevice({'wordris.lang': 'en'})..refusesReads = true;

      final store = await PrefsKeyValueStore.open();
      expect(store.isPersistent, isFalse);
      expect(store.read('lang'), isNull);
      store.write('lang', 'tr');
      expect(store.read('lang'), 'tr');
      await pumpEventQueue();

      // What was on the device is left alone, for the next start.
      expect(device.written, isEmpty);
      device.refusesReads = false;
      expect((await PrefsKeyValueStore.open()).read('lang'), 'en');
    });

    test('a device that never answers does not hold the app up', () async {
      _useDevice().neverAnswers = true;

      final store = await PrefsKeyValueStore.open(
        timeout: const Duration(milliseconds: 20),
      );

      expect(store.isPersistent, isFalse);
      store.write('lang', 'tr');
      expect(store.read('lang'), 'tr');
    });

    test('a refused write stays in memory and does not throw', () async {
      final device = _useDevice()..refusesWrites = true;

      final store = await PrefsKeyValueStore.open();
      store.write('lang', 'tr');
      await pumpEventQueue();
      expect(store.read('lang'), 'tr');

      device.refusesWrites = false;
      expect((await PrefsKeyValueStore.open()).read('lang'), isNull);
    });
  });

  testWidgets('the app keeps its save in the store it is started with', (
    tester,
  ) async {
    _useDevice();
    final store = await tester.runAsync(PrefsKeyValueStore.open);

    await tester.pumpWidget(
      WordrisApp(store: store, launchOptions: const LaunchOptions()),
    );
    // The first day's gift is booked as the home screen opens.
    await tester.pump();

    final saved = store!.read('save.v1');
    expect(saved, isNotNull);
    await tester.runAsync(pumpEventQueue);
    final reopened = await tester.runAsync(PrefsKeyValueStore.open);
    expect(reopened!.read('save.v1'), saved);
  });
}

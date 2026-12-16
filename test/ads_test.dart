import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wordris/app/kit/kit.dart';
import 'package:wordris/app/services/ad_ids.dart';
import 'package:wordris/app/services/ad_network.dart';
import 'package:wordris/app/services/ad_network_native.dart';
import 'package:wordris/app/services/interstitial_ads.dart';
import 'package:wordris/app/services/network_ads.dart';
import 'package:wordris/app/services/rewarded_ads.dart';

class _FakeAd implements LoadedAd {
  _FakeAd(this.kind, this._network);

  final AdKind kind;
  final _FakeNetwork _network;
  bool disposed = false;

  @override
  Future<AdOutcome> show() async {
    _network.log.add('show ${kind.name}');
    if (_network.showFails) throw StateError('cannot show');
    await _network.onScreen?.future;
    return _network.outcome;
  }

  @override
  void dispose() => disposed = true;
}

/// Stands in for the ad company's software and writes down what it was
/// asked to do.
class _FakeNetwork implements AdNetwork {
  final log = <String>[];
  final ads = <_FakeAd>[];

  bool formDue = false;
  bool canRequest = true;
  bool privacyOptions = false;
  TrackingChoice tracked = TrackingChoice.refused;

  /// What the player answers when the phone asks.
  TrackingChoice answer = TrackingChoice.allowed;

  /// Whether a load finds an ad.
  bool fill = true;

  /// Everything throws.
  bool broken = false;
  bool showFails = false;
  AdOutcome outcome = AdOutcome.rewarded;

  /// When set, loading waits for it.
  Completer<void>? loadGate;

  /// When set, an ad stays on screen until it completes.
  Completer<void>? onScreen;

  Iterable<String> get loads => log.where((line) => line.startsWith('load '));

  void _did(String what) {
    log.add(what);
    if (broken) throw StateError('no network');
  }

  @override
  Future<void> refreshConsent() async => _did('refresh');

  @override
  Future<bool> consentFormDue() async => formDue;

  @override
  Future<void> showConsentForm() async {
    _did('form');
    formDue = false;
  }

  @override
  Future<bool> canRequestAds() async => canRequest;

  @override
  Future<bool> privacyOptionsDue() async => privacyOptions;

  @override
  Future<void> showPrivacyOptions() async => _did('privacy options');

  @override
  Future<TrackingChoice> tracking() async => tracked;

  @override
  Future<TrackingChoice> askTracking() async {
    _did('ask tracking');
    return tracked = answer;
  }

  @override
  Future<void> start() async => _did('start');

  @override
  Future<void> setMuted(bool muted) async => _did(muted ? 'mute' : 'unmute');

  @override
  Future<LoadedAd?> load(AdKind kind, {required bool personalised}) async {
    _did('load ${kind.name}${personalised ? ' personalised' : ''}');
    await loadGate?.future;
    if (!fill) return null;
    final ad = _FakeAd(kind, this);
    ads.add(ad);
    return ad;
  }
}

/// A screen with nothing on it, for the ads to show their notices over.
Future<BuildContext> _pumpEmptyScreen(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: SizedBox.expand())),
  );
  return tester.element(find.byType(Scaffold));
}

Finder _key(String key) => find.byKey(ValueKey(key));

void main() {
  late _FakeNetwork network;
  late DateTime now;
  var enabled = true;
  var muted = false;
  var closed = 0;

  NetworkAds adsOf(_FakeNetwork network) {
    final ads = NetworkAds(
      network,
      enabled: () => enabled,
      muted: () => muted,
      clock: () => now,
      onAdClosed: () => closed++,
    );
    addTearDown(ads.dispose);
    return ads;
  }

  setUp(() {
    network = _FakeNetwork();
    now = DateTime(2026, 12, 9, 14);
    enabled = true;
    muted = false;
    closed = 0;
  });

  group('before the ads are on', () {
    test('nothing is asked and nothing is loaded', () async {
      enabled = false;
      final ads = adsOf(network);

      await ads.prepare();

      expect(network.log, isEmpty);
      expect(ads.isReady, isFalse);
    });

    testWidgets('no ad is shown, asked for or not', (tester) async {
      enabled = false;
      final ads = adsOf(network);
      final context = await _pumpEmptyScreen(tester);

      expect(await ads.settle(context), isFalse);
      expect(await ads.showIfReady(context), InterstitialResult.off);
      expect(await ads.show(context, placement: 'mixer'), AdResult.failed);
      expect(network.log, isEmpty);
    });
  });

  group('getting the ads going', () {
    test(
      'with nothing to ask, starts them and loads one of each kind',
      () async {
        final ads = adsOf(network);
        var changes = 0;
        ads.addListener(() => changes++);

        await ads.prepare();
        await pumpEventQueue();

        expect(network.log, [
          'refresh',
          'start',
          'unmute',
          'load rewarded',
          'load interstitial',
        ]);
        expect(ads.isReady, isTrue);
        expect(changes, greaterThan(0));
      },
    );

    test('happens once, however often it is asked for', () async {
      final ads = adsOf(network);

      await Future.wait([ads.prepare(), ads.prepare()]);
      await ads.prepare();
      await pumpEventQueue();

      expect(network.log.where((line) => line == 'start'), hasLength(1));
      expect(network.loads, hasLength(2));
    });

    test('ads play without sound when the game\'s sound is off', () async {
      muted = true;
      final ads = adsOf(network);
      await ads.prepare();
      expect(network.log, contains('mute'));

      muted = false;
      ads.soundChanged();
      await pumpEventQueue();

      expect(network.log.last, 'unmute');
    });

    testWidgets('the tracking question waits for a quiet moment and comes '
        'after a word on what it is about', (tester) async {
      network.tracked = TrackingChoice.notAsked;
      final ads = adsOf(network);
      final context = await _pumpEmptyScreen(tester);

      await ads.prepare();
      expect(network.log, ['refresh']);

      final settled = ads.settle(context);
      await tester.pumpAndSettle();
      expect(_key('tracking-explainer'), findsOneWidget);
      expect(network.log, ['refresh']);

      await tester.tap(_key('tracking-explainer-continue'));
      await tester.pumpAndSettle();

      expect(await settled, isTrue);
      expect(_key('tracking-explainer'), findsNothing);
      expect(network.log, [
        'refresh',
        'ask tracking',
        'start',
        'unmute',
        'load rewarded personalised',
        'load interstitial personalised',
      ]);
      // Asked once.
      expect(await ads.settle(context), isFalse);
    });

    testWidgets('the word before the question cannot be put aside', (
      tester,
    ) async {
      network.tracked = TrackingChoice.notAsked;
      final ads = adsOf(network);
      final context = await _pumpEmptyScreen(tester);
      await ads.prepare();
      unawaited(ads.settle(context));
      await tester.pumpAndSettle();

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(_key('tracking-explainer'), findsOneWidget);
      expect(
        find.descendant(
          of: _key('tracking-explainer'),
          matching: find.byWidgetPredicate(
            (widget) => widget is PillButton || widget is LinkButton,
          ),
        ),
        findsOneWidget,
      );
      expect(
        tester.getSize(_key('tracking-explainer-continue')).height,
        greaterThanOrEqualTo(44),
      );
    });

    testWidgets('where consent is due its form comes first', (tester) async {
      network
        ..formDue = true
        ..tracked = TrackingChoice.notAsked
        ..answer = TrackingChoice.refused;
      final ads = adsOf(network);
      final context = await _pumpEmptyScreen(tester);
      await ads.prepare();
      expect(network.log, ['refresh']);

      final settled = ads.settle(context);
      await tester.pumpAndSettle();
      expect(network.log, ['refresh', 'form']);
      await tester.tap(_key('tracking-explainer-continue'));
      await tester.pumpAndSettle();

      expect(await settled, isTrue);
      expect(network.log, [
        'refresh',
        'form',
        'ask tracking',
        'start',
        'unmute',
        'load rewarded',
        'load interstitial',
      ]);
    });

    test('a player who has not allowed tracking gets ads that are not '
        'chosen for them', () async {
      network.tracked = TrackingChoice.refused;
      await adsOf(network).prepare();
      await pumpEventQueue();
      expect(network.loads, ['load rewarded', 'load interstitial']);

      final allowed = _FakeNetwork()..tracked = TrackingChoice.allowed;
      await adsOf(allowed).prepare();
      await pumpEventQueue();
      expect(allowed.loads, [
        'load rewarded personalised',
        'load interstitial personalised',
      ]);
    });

    testWidgets('no ad is asked for while an answer is missing; the next '
        'quiet moment tries again', (tester) async {
      network.canRequest = false;
      final ads = adsOf(network);
      final context = await _pumpEmptyScreen(tester);

      await ads.prepare();
      expect(network.log, ['refresh']);

      network.canRequest = true;
      expect(await ads.settle(context), isFalse);
      await tester.pump();

      expect(network.log, containsAllInOrder(['refresh', 'refresh', 'start']));
      expect(ads.isReady, isTrue);
    });

    testWidgets('a network that fails leaves the game without ads, and '
        'unharmed', (tester) async {
      network.broken = true;
      final ads = adsOf(network);
      final context = await _pumpEmptyScreen(tester);

      await ads.prepare();
      expect(await ads.settle(context), isFalse);
      expect(await ads.showIfReady(context), InterstitialResult.notReady);
      final shown = ads.show(context, placement: 'mixer');
      await tester.pumpAndSettle();

      expect(await shown, AdResult.failed);
      expect(ads.isReady, isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  group('a rewarded ad', () {
    testWidgets('watched to the end is rewarded, and the next is loaded', (
      tester,
    ) async {
      final ads = adsOf(network);
      final context = await _pumpEmptyScreen(tester);
      await ads.prepare();
      await tester.pump();
      network.onScreen = Completer();

      final shown = ads.show(context, placement: 'mixer');
      await tester.pump();
      expect(network.log.last, 'show rewarded');
      expect(ads.isReady, isFalse);
      expect(closed, 0);

      network.onScreen!.complete();
      expect(await shown, AdResult.rewarded);
      await tester.pump();

      expect(closed, 1);
      expect(network.ads.first.disposed, isTrue);
      expect(network.loads.last, 'load rewarded');
      expect(ads.isReady, isTrue);
    });

    testWidgets('closed early is not rewarded', (tester) async {
      final ads = adsOf(network);
      final context = await _pumpEmptyScreen(tester);
      await ads.prepare();
      await tester.pump();
      network.outcome = AdOutcome.closed;

      expect(await ads.show(context, placement: 'joker'), AdResult.dismissed);
      expect(closed, 1);
    });

    testWidgets('that cannot be put on screen counts as not loaded', (
      tester,
    ) async {
      final ads = adsOf(network);
      final context = await _pumpEmptyScreen(tester);
      await ads.prepare();
      await tester.pump();
      network.showFails = true;

      expect(await ads.show(context, placement: 'continue'), AdResult.failed);
      expect(network.ads.first.disposed, isTrue);
    });

    testWidgets('that is not loaded is waited for, for five seconds at most', (
      tester,
    ) async {
      network.loadGate = Completer();
      final ads = adsOf(network);
      final context = await _pumpEmptyScreen(tester);
      await ads.prepare();
      await tester.pump();
      expect(ads.isReady, isFalse);

      AdResult? result;
      unawaited(
        ads.show(context, placement: 'mixer').then((value) => result = value),
      );
      await tester.pump(const Duration(milliseconds: 4900));
      expect(_key('ad-loading'), findsOneWidget);
      expect(find.text('Reklam yükleniyor…'), findsOneWidget);
      expect(result, isNull);

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      expect(result, AdResult.failed);
      expect(_key('ad-loading'), findsNothing);
      expect(network.log, isNot(contains('show rewarded')));
    });

    testWidgets('that loads while it is waited for is shown', (tester) async {
      network.loadGate = Completer();
      final ads = adsOf(network);
      final context = await _pumpEmptyScreen(tester);
      await ads.prepare();
      await tester.pump();

      AdResult? result;
      unawaited(
        ads.show(context, placement: 'mixer').then((value) => result = value),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(_key('ad-loading'), findsOneWidget);
      network.loadGate!.complete();
      await tester.pumpAndSettle();

      expect(result, AdResult.rewarded);
      expect(_key('ad-loading'), findsNothing);
    });

    testWidgets('asked for before anything was settled asks first', (
      tester,
    ) async {
      network.tracked = TrackingChoice.notAsked;
      final ads = adsOf(network);
      final context = await _pumpEmptyScreen(tester);

      AdResult? result;
      unawaited(
        ads.show(context, placement: 'mixer').then((value) => result = value),
      );
      await tester.pumpAndSettle();
      expect(_key('tracking-explainer'), findsOneWidget);
      await tester.tap(_key('tracking-explainer-continue'));
      await tester.pumpAndSettle();

      expect(result, AdResult.rewarded);
      expect(network.log, containsAllInOrder(['ask tracking', 'start']));
    });

    testWidgets('is one at a time', (tester) async {
      final ads = adsOf(network);
      final context = await _pumpEmptyScreen(tester);
      await ads.prepare();
      await tester.pump();
      network.onScreen = Completer();

      final first = ads.show(context, placement: 'mixer');
      await tester.pump();

      expect(await ads.show(context, placement: 'mixer'), AdResult.failed);
      expect(await ads.showIfReady(context), InterstitialResult.notReady);
      network.onScreen!.complete();
      expect(await first, AdResult.rewarded);
    });
  });

  group('loading', () {
    testWidgets('is tried again later when there was no ad, ever more '
        'rarely', (tester) async {
      network.fill = false;
      final ads = adsOf(network);
      await ads.prepare();
      await tester.pump();
      expect(network.loads, hasLength(2));

      await tester.pump(const Duration(seconds: 29));
      expect(network.loads, hasLength(2));
      await tester.pump(const Duration(seconds: 2));
      expect(network.loads, hasLength(4));

      // Twice as long the second time.
      await tester.pump(const Duration(seconds: 55));
      expect(network.loads, hasLength(4));
      network.fill = true;
      await tester.pump(const Duration(seconds: 10));
      expect(network.loads, hasLength(6));
      expect(ads.isReady, isTrue);

      // Loaded: nothing more is asked for.
      await tester.pump(const Duration(minutes: 30));
      expect(network.loads, hasLength(6));
    });

    testWidgets('an ad kept for too long is not shown; a new one is loaded', (
      tester,
    ) async {
      final ads = adsOf(network);
      final context = await _pumpEmptyScreen(tester);
      await ads.prepare();
      await tester.pump();
      expect(ads.isReady, isTrue);

      now = now.add(const Duration(minutes: 51));
      expect(ads.isReady, isFalse);
      expect(await ads.showIfReady(context), InterstitialResult.notReady);
      await tester.pump();

      expect(network.log, isNot(contains('show interstitial')));
      expect(
        network.ads.where((ad) => ad.kind == AdKind.interstitial),
        hasLength(2),
      );
      expect(network.ads.first.disposed || network.ads[1].disposed, isTrue);
      expect(await ads.showIfReady(context), InterstitialResult.shown);
    });
  });

  group('an ad between two games', () {
    testWidgets('is shown when one is loaded', (tester) async {
      final ads = adsOf(network);
      final context = await _pumpEmptyScreen(tester);
      await ads.prepare();
      await tester.pump();
      network.outcome = AdOutcome.closed;

      expect(await ads.showIfReady(context), InterstitialResult.shown);
      await tester.pump();

      expect(network.log, contains('show interstitial'));
      expect(closed, 1);
      expect(network.loads.last, 'load interstitial');
    });

    testWidgets('is never waited for', (tester) async {
      network.loadGate = Completer();
      final ads = adsOf(network);
      final context = await _pumpEmptyScreen(tester);
      await ads.prepare();
      await tester.pump();

      expect(await ads.showIfReady(context), InterstitialResult.notReady);
      expect(_key('ad-loading'), findsNothing);
    });
  });

  group('the privacy options', () {
    test(
      'are offered where the player must be able to change the answer',
      () async {
        final ads = adsOf(network);
        var changes = 0;
        ads.addListener(() => changes++);
        expect(ads.hasPrivacyOptions, isFalse);

        network.privacyOptions = true;
        await ads.prepare();

        expect(ads.hasPrivacyOptions, isTrue);
        expect(changes, greaterThan(0));

        await ads.showPrivacyOptions();
        expect(network.log, contains('privacy options'));
      },
    );
  });

  group('the ad identifiers', () {
    final file = File('ios/AdIdentity.xcconfig');

    test('in the repository are Google\'s test identifiers', () {
      final values = RegExp(
        r'^\s*(WORDRIS_\w+)\s*=\s*(\S+)',
        multiLine: true,
      ).allMatches(file.readAsStringSync()).map((match) => match.group(2)!);

      expect(values, hasLength(3));
      for (final value in values) {
        expect(value, startsWith('ca-app-pub-3940256099942544'));
      }
      final ids = AdIds.parse(file.readAsStringSync());
      expect(ids.appId, AdIds.test.appId);
      expect(ids.usable, isTrue);
      expect(ids.rewarded, AdIds.test.rewarded);
      expect(ids.interstitial, AdIds.test.interstitial);
    });

    test('are read from the file the app is built with', () {
      final ids = AdIds.parse('''
// A comment.
WORDRIS_ADMOB_APP_ID = ca-app-pub-1234567890123456~1234567890
WORDRIS_AD_REWARDED = ca-app-pub-1234567890123456/1111111111
  WORDRIS_AD_INTERSTITIAL=ca-app-pub-1234567890123456/2222222222
''');

      expect(ids.appId, 'ca-app-pub-1234567890123456~1234567890');
      expect(ids.usable, isTrue);
      expect(ids.of(AdKind.rewarded), 'ca-app-pub-1234567890123456/1111111111');
      expect(
        ids.of(AdKind.interstitial),
        'ca-app-pub-1234567890123456/2222222222',
      );
    });

    test('fall back to the test units when missing or malformed', () {
      final ids = AdIds.parse('''
WORDRIS_AD_REWARDED = ca-app-pub-123/1
// WORDRIS_AD_INTERSTITIAL = ca-app-pub-1234567890123456/2222222222
''');

      expect(ids.rewarded, AdIds.test.rewarded);
      expect(ids.interstitial, AdIds.test.interstitial);
    });

    test('are unusable without a well-formed app identifier', () {
      const units =
          'WORDRIS_AD_REWARDED = ca-app-pub-1234567890123456/1111111111\n'
          'WORDRIS_AD_INTERSTITIAL = ca-app-pub-1234567890123456/2222222222\n';
      const app = 'ca-app-pub-1234567890123456~1234567890';

      for (final line in [
        '',
        'WORDRIS_ADMOB_APP_ID =',
        'WORDRIS_ADMOB_APP_ID = ',
        '// WORDRIS_ADMOB_APP_ID = $app',
        r'WORDRIS_ADMOB_APP_ID = $(WORDRIS_ADMOB_APP_ID)',
        'WORDRIS_ADMOB_APP_ID = ca-app-pub-1234567890123456/1111111111',
        'WORDRIS_ADMOB_APP_ID = ca-app-pub-123~1',
        'WORDRIS_ADMOB_APP_ID = $app\nWORDRIS_ADMOB_APP_ID = $app',
      ]) {
        final ids = AdIds.parse('$line\n$units');

        expect(ids.appId, isNull, reason: line);
        expect(ids.usable, isFalse, reason: line);
      }
      expect(AdIds.parse('WORDRIS_ADMOB_APP_ID = $app\n$units').usable, isTrue);
      expect(AdIds.none.usable, isFalse);
      expect(AdIds.test.usable, isTrue);
    });

    group('that are unusable', () {
      late List<String> channels;

      setUp(() {
        TestWidgetsFlutterBinding.ensureInitialized();
        channels = [];
        TestDefaultBinaryMessengerBinding
            .instance
            .defaultBinaryMessenger
            .allMessagesHandler = (channel, handler, message) async {
          channels.add(channel);
          return null;
        };
      });

      tearDown(() {
        TestDefaultBinaryMessengerBinding
                .instance
                .defaultBinaryMessenger
                .allMessagesHandler =
            null;
      });

      test('keep every call away from Google\'s software', () async {
        final network = GoogleAdNetwork(readIds: () async => AdIds.none);
        final calls = <String, Future<Object?> Function()>{
          'refreshConsent': network.refreshConsent,
          'consentFormDue': network.consentFormDue,
          'showConsentForm': network.showConsentForm,
          'canRequestAds': network.canRequestAds,
          'privacyOptionsDue': network.privacyOptionsDue,
          'showPrivacyOptions': network.showPrivacyOptions,
          'start': network.start,
          'setMuted': () => network.setMuted(true),
          'load rewarded': () =>
              network.load(AdKind.rewarded, personalised: false),
          'load interstitial': () =>
              network.load(AdKind.interstitial, personalised: true),
        };

        for (final MapEntry(key: name, value: call) in calls.entries) {
          await expectLater(
            call(),
            throwsA(isA<AdsUnavailable>()),
            reason: name,
          );
        }
        expect(channels, isEmpty);
      });

      test('leave the game without ads, and without an error', () async {
        final ads = NetworkAds(
          GoogleAdNetwork(readIds: () async => AdIds.none),
          enabled: () => true,
          muted: () => false,
        );
        addTearDown(ads.dispose);

        await ads.prepare();
        await ads.prepare();

        expect(ads.isReady, isFalse);
        expect(
          channels.where((channel) => channel.contains('google_mobile_ads')),
          isEmpty,
        );
      });

      test('are what a build whose file cannot be read has', () async {
        final network = GoogleAdNetwork();

        await expectLater(network.start(), throwsA(isA<AdsUnavailable>()));
        expect(
          channels.where((channel) => channel.contains('google_mobile_ads')),
          isEmpty,
        );
      });
    });

    group('of a cloud build', () {
      const real = {
        'WORDRIS_ADMOB_APP_ID': 'ca-app-pub-1234567890123456~1234567890',
        'WORDRIS_AD_REWARDED': 'ca-app-pub-1234567890123456/1111111111',
        'WORDRIS_AD_INTERSTITIAL': 'ca-app-pub-1234567890123456/2222222222',
      };
      late Directory folder;
      late File copy;

      setUp(() {
        folder = Directory.systemTemp.createTempSync('wordris_ad_ids');
        copy = file.copySync('${folder.path}/AdIdentity.xcconfig');
      });

      tearDown(() => folder.deleteSync(recursive: true));

      ProcessResult write(Map<String, String> variables) => Process.runSync(
        'sh',
        ['ios/ci_scripts/write_ad_identity.sh', copy.path],
        environment: variables,
        includeParentEnvironment: false,
      );

      test('stay the test identifiers when none are given', () {
        final result = write({'PATH': Platform.environment['PATH']!});

        expect(result.exitCode, 0);
        expect(result.stdout, contains('UYARI'));
        expect(copy.readAsStringSync(), file.readAsStringSync());
      });

      test('stop the build when none are given and the file of the '
          'repository is not whole', () {
        final whole = file.readAsStringSync();
        final broken = [
          whole.replaceFirst(
            RegExp(r'^WORDRIS_ADMOB_APP_ID.*$', multiLine: true),
            'WORDRIS_ADMOB_APP_ID =',
          ),
          whole.replaceFirst(
            RegExp(r'^WORDRIS_ADMOB_APP_ID.*\n', multiLine: true),
            '',
          ),
          whole.replaceFirst(
            RegExp(r'^WORDRIS_AD_REWARDED.*$', multiLine: true),
            'WORDRIS_AD_REWARDED = ca-app-pub-123/1',
          ),
        ];

        for (final text in broken) {
          expect(text, isNot(whole));
          copy.writeAsStringSync(text);

          final result = write({'PATH': Platform.environment['PATH']!});

          expect(result.exitCode, 1, reason: text);
          expect(result.stdout, contains('HATA'));
          expect(copy.readAsStringSync(), text);
        }
      });

      test('are taken without the blank space pasted around them', () {
        final result = write({
          'PATH': Platform.environment['PATH']!,
          'WORDRIS_ADMOB_APP_ID': ' ${real['WORDRIS_ADMOB_APP_ID']}\n',
          'WORDRIS_AD_REWARDED': '${real['WORDRIS_AD_REWARDED']}\r\n',
          'WORDRIS_AD_INTERSTITIAL': '\t${real['WORDRIS_AD_INTERSTITIAL']} ',
        });

        expect(result.exitCode, 0, reason: '${result.stdout}');
        final ids = AdIds.parse(copy.readAsStringSync());
        expect(ids.appId, real['WORDRIS_ADMOB_APP_ID']);
        expect(ids.rewarded, real['WORDRIS_AD_REWARDED']);
        expect(ids.interstitial, real['WORDRIS_AD_INTERSTITIAL']);
        expect(copy.readAsStringSync(), isNot(contains('\r')));
      });

      test('are the ones given, which are not printed', () {
        final result = write({'PATH': Platform.environment['PATH']!, ...real});

        expect(result.exitCode, 0, reason: '${result.stdout}');
        final ids = AdIds.parse(copy.readAsStringSync());
        expect(ids.appId, real['WORDRIS_ADMOB_APP_ID']);
        expect(ids.rewarded, real['WORDRIS_AD_REWARDED']);
        expect(ids.interstitial, real['WORDRIS_AD_INTERSTITIAL']);
        expect(
          copy.readAsStringSync(),
          contains('WORDRIS_ADMOB_APP_ID = ${real['WORDRIS_ADMOB_APP_ID']}'),
        );
        expect(
          '${result.stdout}${result.stderr}',
          isNot(contains('1234567890')),
        );
      });

      test('stop the build when some are missing or malformed', () {
        final path = {'PATH': Platform.environment['PATH']!};
        final wrong = [
          {...real}..remove('WORDRIS_AD_INTERSTITIAL'),
          {...real, 'WORDRIS_ADMOB_APP_ID': real['WORDRIS_AD_REWARDED']!},
          {...real, 'WORDRIS_AD_REWARDED': 'ca-app-pub-123/1'},
          {...real, 'WORDRIS_AD_REWARDED': real['WORDRIS_AD_INTERSTITIAL']!},
          {...real, 'WORDRIS_ADMOB_APP_ID': ''},
          {
            ...real,
            'WORDRIS_ADMOB_APP_ID': 'x\n${real['WORDRIS_ADMOB_APP_ID']}',
          },
          {
            ...real,
            'WORDRIS_AD_INTERSTITIAL': 'ca-app-pub-9999999999999999/2222222222',
          },
        ];

        for (final variables in wrong) {
          final result = write({...path, ...variables});

          expect(result.exitCode, 1, reason: '$variables');
          expect(result.stdout, contains('HATA'));
          expect(copy.readAsStringSync(), file.readAsStringSync());
          expect(folder.listSync(), hasLength(1));
        }
      });
    });
  });
}

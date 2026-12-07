import 'dart:async';

import 'package:easy_flutter_ads/easy_flutter_ads.dart';
import 'package:easy_flutter_ads/src/core/ad_runtime.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// A loaded ad without the SDK: only what the manager touches is real.
class _FakeAd extends Fake implements InterstitialAd {
  bool disposed = false;

  @override
  set onPaidEvent(OnPaidEventCallback? callback) {}

  @override
  Future<void> dispose() async => disposed = true;
}

/// Interstitials that load at once and whose show call and callbacks are in
/// the test's hands: the show call may never answer, and the ad opens and
/// closes only when the test says so.
class _ScriptedManager extends FullScreenAdManager<InterstitialAd> {
  _ScriptedManager(super.runtime);

  final ad = _FakeAd();
  FullScreenContentCallback<InterstitialAd>? callback;
  Future<void> Function() onShow = () async {};

  @override
  EasyAdFormat get format => EasyAdFormat.interstitial;

  @override
  String get adUnitId => 'test-unit';

  @override
  Duration get ttl => const Duration(minutes: 50);

  @override
  Future<InterstitialAd?> performLoad(
          String adUnitId, AdRequest request) async =>
      ad;

  @override
  void assignCallback(
    InterstitialAd ad,
    FullScreenContentCallback<InterstitialAd> callback,
  ) =>
      this.callback = callback;

  @override
  Future<void> performShow(InterstitialAd ad) => onShow();

  bool get showing => runtime.isShowingFullScreenAd;
}

void main() {
  late List<EasyAdEvent> events;

  Future<_ScriptedManager> loaded() async {
    events = [];
    final runtime = AdRuntime(
      config: EasyAdsConfig(
        adUnitIds: const EasyAdUnitIds.test(),
        maxLoadRetries: 0,
        showStartTimeout: const Duration(milliseconds: 100),
        onEvent: events.add,
      ),
    )..ensureInitialized = () async => true;
    final manager = _ScriptedManager(runtime);
    expect(await manager.load(), isTrue);
    return manager;
  }

  test('a show call that never answers gives up after showStartTimeout',
      () async {
    final manager = await loaded();
    manager.onShow = () => Completer<void>().future;
    final watch = Stopwatch()..start();

    expect(await manager.show(), isFalse);

    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    expect(manager.ad.disposed, isTrue);
    expect(manager.showing, isFalse);
    expect(
      events.where((e) => e.type == EasyAdEventType.showFailed),
      hasLength(1),
    );
  });

  test('an ad that never opens gives up after showStartTimeout', () async {
    final manager = await loaded();

    expect(await manager.show(), isFalse);
    expect(manager.ad.disposed, isTrue);
  });

  test('an ad that opened in time is waited for until it closes', () async {
    final manager = await loaded();
    manager.onShow =
        () async => manager.callback!.onAdShowedFullScreenContent!(manager.ad);

    final result = manager.show();
    // Well past showStartTimeout: the user is still looking at the ad.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    manager.callback!.onAdDismissedFullScreenContent!(manager.ad);

    expect(await result, isTrue);
    expect(
      events.where((e) => e.type == EasyAdEventType.showFailed),
      isEmpty,
    );
  });

  test('callbacks after the give-up change nothing', () async {
    final manager = await loaded();

    expect(await manager.show(), isFalse);
    manager.callback!.onAdShowedFullScreenContent!(manager.ad);
    manager.callback!.onAdDismissedFullScreenContent!(manager.ad);

    expect(manager.showing, isFalse);
    expect(
      events.where((e) =>
          e.type == EasyAdEventType.showStarted ||
          e.type == EasyAdEventType.dismissed),
      isEmpty,
    );
  });
}

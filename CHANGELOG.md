## 0.6.4

`show()` and `showOnColdStart()` stop waiting for a full screen ad that does not
open.

`show()` waited for the SDK's callbacks — opened, closed, failed to open — with
no limit. When none came (the show call never answered, or the ad never reached
the screen), the wait lasted for good, and an app holding its splash on
`showOnColdStart()` never got past it. New `EasyAdsConfig.showStartTimeout`
(default 5 seconds) caps the time from the show call to the ad opening: past it
the ad counts as failed to show (a `showFailed` event), is disposed so it cannot
open later over the app, and the call returns false. An ad that opened in time
is still waited for until the user closes it.

## 0.6.3

`initialize(gatherConsent: false)`: start the SDK for the cold start ad without
the consent form.

`initialize()` gathers UMP consent before the SDK starts, and on a launch with no
decision on file it waits for the form. Called on the splash for the cold start
ad, that put the form on the splash and kept the splash up until the user
answered. With `gatherConsent: false` the form is never shown: when consent was
never completed on the device, nothing starts and the call returns false at
once; otherwise the SDK starts on the stored decision and the UMP refresh runs on
the next `initialize()` without the flag — the one the app makes on its first
screen. Completed consent is remembered in the store under
`easy_ads.consent_gathered`.

## 0.6.2

`EasyBannerAd` inside a scrollable now requests its ad when the slot scrolls into
the viewport, not on mount.

A page with several in-content banners used to fill all of them the moment it
opened; the ones the user never scrolled to were matched requests without an
impression, and AdMob's show rate for such units sat near 50%. The banner now
watches the nearest `Scrollable`'s position until its slot is within the
viewport along the scroll axis, then loads once and stops watching. A banner
outside any scrollable loads after its first layout, as before.

## 0.6.1

`showOnColdStart(maxWait:)`: the cold start ad can load while the splash is up.

A fresh process rarely has an App Open ad cached, so `showOnColdStart()` mostly
returned without one. With `maxWait`, a missing ad is loaded for at most that
long and then shown; one that comes in later is not shown and stays cached for a
later return. The gates (caps, cooldown, the gap after another ad) are checked
before the load: a launch past its daily or hourly cap returns at once instead
of waiting on the splash for an ad `show()` would refuse.

Pass it only when the splash covers the app, so the late ad cannot land on a
tap meant for it — the reason waiting was taken out of `show()` in 0.3.0.
Without `maxWait` nothing changes.

## 0.6.0

**Breaking:** `EasyAdsConfig.tagForChildDirectedTreatment`,
`EasyAdsConfig.tagForUnderAgeOfConsent`, `EasyAdsConfig.requestKeywords` and the
`TagForChildDirectedTreatment` / `TagForUnderAgeOfConsent` exports are gone. The
package no longer sets these on ad requests. Remove the arguments from your
config.

## 0.5.0

**Breaking:** `EasyAdsConfig.maxAdContentRating` and the `MaxAdContentRating`
export are gone. The package no longer sets a content rating; the AdMob
console's blocking controls decide. Remove the argument from your config.

## 0.4.1

`EasyAdsConfig.maxAdContentRating` has no default again; the AdMob console's
blocking controls decide, as before 0.4.0. Pass a `MaxAdContentRating`
constant to set a limit in the app.

## 0.4.0

`EasyAdsConfig.maxAdContentRating` now defaults to `T` instead of no limit.

With no limit set in the app, the AdMob console's blocking controls decide, and
an account that never set one there serves ads up to `MA`, gambling-style ones
included. `T` keeps those out and leaves most of the demand. A family app
should pass `MaxAdContentRating.g` or `.pg`; pass `.ma` for the widest pool, or
an empty string to keep the old behaviour and leave the limit to the console.

## 0.3.3

`show()` and `appOpen.startWatchingAppState()` take `beforeShow` and `afterShow`.

`beforeShow` runs only when the ad will really be shown — every gate passed and
an ad is cached — and is awaited before it renders; `afterShow` runs once it has
closed or failed. Put a short "please wait" screen up in one and take it down in
the other, so a resume App Open ad does not drop on the user the instant the app
reappears. A gated or empty call runs neither, so the screen never flashes up for
an ad that does not come. Nothing else can show over that screen meanwhile.

## 0.3.2

An empty banner tries again when the app returns to the foreground.

Once its retries ran out, a banner stayed empty for the rest of the session;
only a width change started it again. Coming back to the foreground now does.
A banner already showing an ad, or still loading one, is left alone.

Requires Flutter 3.13 (`AppLifecycleListener`).

## 0.3.1

`EasyAdsConfig.loadTimeout` now defaults to 30 seconds instead of 15.

Since 0.3.0 nothing waits on a load: `show()` takes the cached ad or returns
false, and loads run in the background. A short timeout no longer saves the
user any waiting; it only abandons slow fills on weak networks that would
have arrived, and burns a retry on them.

## 0.3.0

`show()` no longer waits for a load — breaking.

An ad loaded while the user waits reaches the screen late, on top of a tap
meant for the app, and AdMob counts that as an accidental click. Every host
app had already passed `loadIfMissing: false` to its interstitial and resume
App Open calls; the waiting path only stayed alive for rewarded and the cold
start, which now behave the same way.

- `show()` shows the cached ad, or returns false at once and starts a
  background load for next time.
- Removed `loadIfMissing` and `maxLoadWait` from `show()` and
  `showForReward()`, and `FullScreenAdManager.defaultMaxLoadWait`.
- Removed `showOnColdStart(maxWait:)` and `EasyAdsConfig.appOpenColdStartMaxWait`.
  Preload early in startup; with nothing cached the launch continues without
  an ad.
- A "watch an ad" button should check `isReady` — with no ad cached,
  `showForReward()` returns null immediately.

## 0.2.4

A banner built before `initialize()` no longer stays empty for the session.

`EasyBannerAd` reaches the package through a static runtime that only exists
once something first touches `EasyAds.instance`. A host app that defers
`initialize()` — behind a premium check, a remote config fetch, or a delay so
the UMP form does not land on a cold screen — mounts its banners before that.
Those banners returned from `_load()` on the null runtime *before* subscribing
to `requestGateOpened`, so the gate built to give an early banner its second
chance never reached them; only a resize could revive them.

Assigning the runtime now bumps `EasyBannerAd.runtimeAttached`, and a banner
that finds no runtime subscribes to it before returning. The failure was
invisible on emulators, where a slow first screen let initialization win the
race, and showed up in production as a home screen with no banner.

## 0.2.3

Subscribers are no longer shown the UMP consent form.

`enabled: false` only ever gated ad *requests*: `initialize()` still gathered
consent and started the SDK, so a paying user in the EEA was asked to consent
to ads they will never see. Host apps worked around it by skipping
`initialize()` for subscribers, which then left the SDK dead when an
entitlement lapsed mid-session.

- Startup is now deferred while `enabled` is false — no consent form, no
  `MobileAds.initialize()`. Call `initialize()` unconditionally, subscribers
  included.
- `updateConfig()` (and `setAdsEnabled(true)`) starts the SDK when the flag
  flips back on, so a lapsed subscription serves ads without a cold start.

## 0.2.2

Two full screen ads no longer land back to back when the first one is the App
Open ad.

The adjacency gate only ran one way: an interstitial that just closed held the
App Open ad back, but nothing held an interstitial back after an App Open ad.
An app entered through a share intent showed the App Open ad at the door and
then, seconds later, the interstitial that ends its main flow — two full screen
ads in a row, which is the placement the rule exists to prevent.

- `minGapAfterAppOpenAd` (30s default) suppresses every other full screen
  format for a while after an App Open ad closes. It is a separate setting from
  `minGapAfterFullScreenAd` (120s) because the two guard different things: that
  one has to outlast a user's detour to the Play Store, this one only has to
  keep two ads from touching.
- Same-format adjacency is still that format's own cooldown's job, and rewarded
  ads remain exempt from the gate in both directions.
- `AdRuntime.lastOtherFullScreenAdClosedAt` is now
  `lastFullScreenAdClosedAt` + `lastClosedFullScreenFormat`, and App Open
  closes are recorded too. Internal state; no host app touches it.

## 0.2.1

A banner is now as tall as the ad inside it.

An adaptive request states a *ceiling*, not a size. An anchored slot asks for a
fraction of the screen height and is regularly filled with a 320x50 creative;
the widget drew the requested box anyway, so a dead strip sat under the ad —
visible under a bottom-anchored banner, where it pushes the navigation bar down
for nothing.

- `onAdLoaded` now reads `getPlatformAdSize()` for every banner type, not just
  `inlineAdaptive`, and lays out the size that actually filled.
- Anchored and fixed banners fall back to the requested size if the platform
  reports none; an inline banner still fails, since it is requested with
  height 0 and has no reservation to fall back to.
- No layout shift comes with this: the widget occupies nothing until the ad
  loads, so the first frame drawn is already the final height. `onLoaded`
  reports that same height.

## 0.2.0

Breaking. The rolling cap window was hardcoded to one hour, so a policy like
"at most 2 in any 4 hours" could not be written — it had to be reverse-
engineered into a cooldown, which is a different rule that happens to look the
same at the boundary. The window is now a field, and the names were
straightened out while the break was already happening.

**The window is configurable**

- `appOpenHourlyCap` → `appOpenWindowCap`, `interstitialHourlyCap` →
  `interstitialWindowCap`. Both still default to 2.
- New `appOpenWindow` and `interstitialWindow`, both defaulting to one hour —
  the old hardcoded value, so the defaults behave exactly as before.
- `EasyAdSkipReason.hourlyCapReached` → `windowCapReached`.
- `AdRuntime.hourlyCapFor` → `windowCapFor`, `hourlyWindowReopensAt` →
  `capWindowReopensAt`, new `windowFor`. The `hourlyWindow` constant is gone.
- The ring buffer is unchanged and still costs two reads per check, whatever
  the window length: only the last `cap` impressions are kept.

Three independent gates now compose cleanly — how many per window, how long the
window is, and the minimum gap between two ads:

```dart
appOpenWindowCap: 2,
appOpenWindow: Duration(hours: 4),
appOpenCooldown: Duration(seconds: 180),
```

**Names follow one rule**

Stray `Ad` infixes are gone, and a name says what it gates rather than where it
is called from:

- `appOpenAdTtl` → `appOpenTtl`
- `fullScreenAdTtl` → `fullScreenTtl`
- `appOpenSplashMaxWait` → `appOpenColdStartMaxWait`, which pairs with
  `appOpenColdStartEnabled` and names the method it bounds
  (`showOnColdStart`). "Splash" was the host app's concept, not the package's.
- `copyWith`: `clearAppOpenHourlyCap` → `clearAppOpenWindowCap`,
  `clearInterstitialHourlyCap` → `clearInterstitialWindowCap`.

**Migrating**

Renames only — no behaviour changes and no gate was added or removed. Rename the
fields you set; anything you left at its default keeps working untouched. If you
drive the config from Remote Config, the recommended key convention is the field
name plus a unit suffix for durations: `appOpenWindowMinutes`,
`appOpenCooldownSeconds`, `appOpenTtlMinutes`.

## 0.1.10

- **Frequency controls are now persisted by default.** `EasyAds.initialize`
  falls back to `PrefsEasyAdsStore` (backed by `shared_preferences`) instead of
  the in-memory store, so the session counter, daily caps, hourly windows and
  cooldowns survive a cold start with no wiring in the host app.
  This closes a silent failure: an app that never passed a `store` got no
  working caps at all — no error, no log — and App Open, the format with the
  strictest rules, was hit hardest, because it shows precisely at cold start,
  the moment an in-memory counter has just been wiped.
- Adds a dependency on `shared_preferences` (>=2.3.0 <3.0.0). It reads and
  writes through the same `SharedPreferences.getInstance()` API the README used
  to document as a hand-written adapter, so an app deleting its own adapter
  keeps the counters it had rather than handing every user a fresh allowance.
  Keys stay namespaced under `easy_ads.`.
- Passing your own `EasyAdsStore` still overrides it; pass `MemoryEasyAdsStore()`
  to deliberately opt out of persistence. If the platform channel is
  unavailable the store degrades to memory and reports through
  `EasyAdsConfig.onError` — the old behaviour — rather than failing startup.
- New `appOpenHourlyCap`, defaulting to 2 — the same rolling window 0.1.9 gave
  interstitials, now for App Open ads. `appOpenDailyCap` bounds the day but says
  nothing about how fast the allowance is spent, and this format's trigger is a
  burst by nature: a user alternating between your app and a messenger produces
  a foreground transition every time, so all three of the day's App Open ads can
  be gone before they have used the app once with intent.
- `appOpenCooldown` stays at zero. A fixed gap would space the burst out too,
  but it charges the user who returns twice all day as much as the one who
  returns twice a minute; the rolling hour only bites the second.
- The window is persisted through `EasyAdsStore` like the interstitial one, so
  a relaunch cannot clear it — which matters more here, because cold start is
  exactly when the format shows. Pass `clearAppOpenHourlyCap: true` through
  `copyWith` to opt back out.
- No new machinery: `AdRuntime.hourlyCapFor` was already format-agnostic, so the
  show gate, the ring buffer and the TTL-aware preload decision all applied to
  App Open the moment the config field existed. In practice preloading is
  unaffected — a spent hour reopens within 60 minutes and an App Open ad stays
  fresh for 3h30m, so the ad is in hand the moment the cap lifts.

## 0.1.9

- New `interstitialHourlyCap`, defaulting to 2. It is the middle term between
  `interstitialCooldown` and `interstitialDailyCap`, and none of the three can
  stand in for the others: a cooldown alone lets a heavy session run twenty ads
  an hour, and a daily cap alone lets the whole allowance burn in the first ten
  minutes. Raising the cooldown to imitate the cap would space ads far apart
  even for a user who has seen none today.
- The window slides — "in the last 60 minutes", not "since the top of the
  hour" — so the boundary cannot be used to double up. Only the last `cap`
  impressions are stored, in a ring buffer whose cursor points at the oldest, so
  the check costs two reads no matter how heavily the app is used. Persisted
  through `EasyAdsStore`, so a relaunch cannot clear a running window.
- `preload()` decides on TTL here rather than skipping outright: it loads when
  the ad would still be fresh at the moment the cap lifts, and skips when it
  would expire in the cache first.
- New `EasyAdSkipReason.hourlyCapReached`.

## 0.1.8

- `preload()` no longer sends a request once the format's daily cap is spent.
  The cap used to be a show-time gate only, so a capped format kept loading all
  day — every background transition fired a preload, and each no-fill dragged
  three retries behind it. Nothing loaded after the cap can be shown before the
  date rolls over, so the request was pure waste.
- A running **cooldown** still loads through, deliberately: the point of
  preloading is to have the ad in hand when the window reopens, and skipping
  the load would empty the cache at exactly the moment the next impression is
  due.
- New `AdRuntime.isDailyCapReached(format)` backs both the show gate and the
  preload gate, so the rule lives in one place.

## 0.1.7

- `appOpenDailyCap` now defaults to 3 and `interstitialDailyCap` to 6, instead
  of no cap at all. A cooldown bounds the interval between two ads but never the
  day: a user who switches back and forth all afternoon clears any gap you set
  and still meets an App Open ad on every return. Both caps need a persistent
  `EasyAdsStore` — with the in-memory default the App Open counter resets on
  every cold start, which is exactly when the format shows. Pass
  `clearAppOpenDailyCap: true` / `clearInterstitialDailyCap: true` through
  `copyWith` to opt back out.
- `appOpenMinSessions` now defaults to 1 instead of 3. Skipping the very first
  launch is what the guidance is about — the session that decides whether the
  app is kept — and three sessions withheld more inventory than that buys.

## 0.1.6

- `interstitialCooldown` now defaults to 180 seconds instead of zero. App flow
  is not a frequency policy: two screens that each open an interstitial put two
  full screen ads seconds apart as soon as a user taps through them quickly.
  Enforcing the gap here rather than through an AdMob dashboard frequency cap
  also keeps the capped request from being sent at all — a dashboard cap answers
  with a no-fill, and those wasted round trips drag the ad unit's match rate
  down. Pass `Duration.zero` to restore the old behaviour.
- `minGapAfterFullScreenAd` now defaults to 120 seconds instead of 30. The gap
  has to outlast the *detour*, not the ad: a user who taps an interstitial,
  lands in the Play Store and browses for a minute comes back to an expired
  30 second gap and gets an App Open ad on top of the ad they just left —
  precisely the adjacency AdMob's placement policy prohibits. Only users who
  just tapped an ad are affected, so the lost impressions are marginal. Pass an
  explicit `Duration` to restore the old value.

## 0.1.5

- `EasyBannerAd` no longer stays empty when the user takes their time with the
  UMP consent form. A banner mounted while the form is still on screen used to
  *decline* its load — no request was sent, so the retry ladder never started
  and the slot stayed blank until the widget happened to be rebuilt from
  scratch (a tab switch, a pushed route coming back). It now watches the
  request gate and loads the moment consent resolves. The same gate reopens if
  `MobileAds.initialize()` finishes after `sdkInitTimeout`, so a banner that
  failed against a half-started SDK reloads instead of burning its retries.
- `show()` and `showForReward()` now default `maxLoadWait` to 15 seconds
  instead of no budget at all. An unbounded wait was never what a call site
  wanted: it either had a spinner up (and 15s is plenty) or had none (and an
  open-ended freeze was a bug). Pass an explicit null to restore the old
  behaviour. The constant is `FullScreenAdManager.defaultMaxLoadWait`.
  `showOnColdStart()` is unaffected — it has always passed
  `appOpenSplashMaxWait`.

## 0.1.4

- `appOpenCooldown` and `interstitialCooldown` are now persisted through the
  `EasyAdsStore`. The last impression only lived in memory, so killing and
  relaunching the app handed the user a fresh cooldown — the gate held across a
  background/resume but not across a cold start, which is exactly the case an
  App Open cooldown is there for. A stored timestamp in the future (device
  clock moved backwards) is discarded rather than freezing the format.

## 0.1.3

- New `EasyAds.instance.appOpen.suppressResume()`: call it before sending the
  user to an activity outside your UI (image picker, camera, sign-in, Play
  Store, share sheet) so the return does not open an App Open ad in the middle
  of a flow the user is still in. The SDK reports those returns as ordinary
  foreground transitions, and `minGapAfterFullScreenAd` cannot see them — it
  only knows about full screen ads the package itself showed.

## 0.1.2

- Fix a run-time crash in 0.1.1's SDK init timeout: `Future.timeout` rejects a
  callback returning null when the underlying future is non-nullable whatever
  the static type says, so startup always threw and the package stayed
  uninitialized. Covered by a test that stalls the platform channel.
- `requestConsentInfoUpdate` failures no longer escape into the host app's zone
  as unhandled async errors.

## 0.1.1

Reviewed against Google's official Android examples
(googleads-mobile-android-examples).

- The "a full screen ad is on screen" flag is now set before `show()` rather
  than in the shown callback, closing the window in which another format could
  render over an ad that was already on its way up.
- SDK startup no longer waits for the consent round trip when UMP already has
  the user's decision on file; the refresh runs alongside initialization, as in
  Google's samples. Only the first launch waits.
- `MobileAds.initialize()` is capped by the new `sdkInitTimeout` (5s default),
  matching Google's "reduce first impression latency" guidance: a stalled
  mediation adapter can no longer hold the first impression hostage.

## 0.1.0

Initial release.

- App Open ads with AdMob-policy-safe placement: splash-only cold start with a capped wait,
  resume ads from cache only, and suppression around other full screen ads.
- Interstitial, rewarded and rewarded interstitial managers sharing one loader: TTL, load timeout,
  single-flight requests and capped exponential backoff.
- `EasyBannerAd` widget: anchored adaptive, inline adaptive, fixed and collapsible banners with
  width-change reloads and self-disposal.
- UMP consent gathered before SDK initialization, plus privacy options entry point and test reset.
- Hot-swappable `EasyAdsConfig` for Remote Config, a global kill switch for subscribers, per-format
  cooldowns and daily caps.
- Lifecycle events, skip reasons and impression-level revenue (`onPaidEvent`) forwarded to the host
  app.

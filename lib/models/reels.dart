/// Phase 5: how Mindly counts reels / short videos.
///
/// There is no Android API that reports how many reels you watched in
/// Instagram, TikTok or YouTube. Mindly therefore offers three honest methods:
///
/// - [ReelsMode.estimated]: time spent in short-video apps divided by an
///   average time per reel. Always labelled as an estimate.
/// - [ReelsMode.manual]: you count reels yourself with + buttons.
/// - [ReelsMode.scrolls]: Mindly's optional accessibility service counts
///   swipes in the chosen apps (one swipe = one scroll; feed scrolling counts
///   too) and shows the floating brain on top of them.
///
/// A more accurate source (e.g. an AccessibilityService, if it ever becomes
/// appropriate) can be added as another [ReelsSource] without changing the
/// screens.
enum ReelsMode { estimated, manual, scrolls }

extension ReelsModeInfo on ReelsMode {
  String get label => switch (this) {
        ReelsMode.estimated => 'Estimate from app time',
        ReelsMode.manual => 'Count them myself',
        ReelsMode.scrolls => 'Count my scrolls',
      };

  String get badge => switch (this) {
        ReelsMode.estimated => 'Estimated',
        ReelsMode.manual => 'Counted by you',
        ReelsMode.scrolls => 'Scrolls',
      };
}

/// Apps known for short-form video. Used as the default "reels apps".
class ShortVideoApps {
  const ShortVideoApps._();

  static const Set<String> known = <String>{
    'com.instagram.android',
    'com.instagram.lite',
    'com.zhiliaoapp.musically', // TikTok
    'com.ss.android.ugc.trill', // TikTok (some regions)
    'com.google.android.youtube',
    'com.snapchat.android',
    'com.facebook.katana',
    'com.facebook.lite',
    'in.mohalla.video', // Moj
    'com.likee.video',
  };
}

/// Where a day's reel count comes from.
abstract class ReelsSource {
  /// Reels for one day, given that day's usage per package, manual count and
  /// scrolls counted by the scroll counter.
  int countFor({
    required Map<String, int> usageMs,
    required int manualCount,
    int scrollCount = 0,
  });

  bool get isEstimate;
}

/// Estimate from time in short-video apps.
class EstimatedReelsSource implements ReelsSource {
  const EstimatedReelsSource({
    required this.packages,
    required this.secondsPerReel,
  });

  final Set<String> packages;
  final int secondsPerReel;

  @override
  bool get isEstimate => true;

  @override
  int countFor({
    required Map<String, int> usageMs,
    required int manualCount,
    int scrollCount = 0,
  }) {
    if (secondsPerReel <= 0) return 0;
    int ms = 0;
    for (final String p in packages) {
      ms += usageMs[p] ?? 0;
    }
    return ms ~/ (secondsPerReel * 1000);
  }
}

/// Reels counted by hand.
class ManualReelsSource implements ReelsSource {
  const ManualReelsSource();

  @override
  bool get isEstimate => false;

  @override
  int countFor({
    required Map<String, int> usageMs,
    required int manualCount,
    int scrollCount = 0,
  }) =>
      manualCount;
}

/// Swipes counted by the scroll counter in the chosen apps.
class ScrollReelsSource implements ReelsSource {
  const ScrollReelsSource();

  /// Not time-based, but a swipe is not always a reel (feeds count too).
  @override
  bool get isEstimate => false;

  @override
  int countFor({
    required Map<String, int> usageMs,
    required int manualCount,
    int scrollCount = 0,
  }) =>
      scrollCount;
}

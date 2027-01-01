/// Feature switches for a release.
class Features {
  const Features._();

  /// The optional scroll counter and floating brain. They use Android's
  /// Accessibility Service, which Google Play reviews separately.
  ///
  /// To ship a build without them: set this to `false` and remove the
  /// `ScrollCounterService` entry in android/app/src/main/AndroidManifest.xml.
  static bool scrollCounter = true;
}

/// Everything that names the product, in one place.
///
/// To rename the app, change the values here, then the few platform files
/// that cannot read Dart (see README → "Renaming the app").
class AppBrand {
  static const name = 'CINEQO AI';
  static const tagline = 'Ideas in. Videos out.';

  /// Website shown to users (plans, admin, legal pages).
  static const domain = 'cineqo.org';

  /// URL scheme wallets use to send the user back to the app,
  /// e.g. cineqo://wallet. Must match AndroidManifest.xml and Info.plist.
  static const urlScheme = 'cineqo';

  /// Prefix for keys the app saves on the device.
  static const storagePrefix = 'cineqo';

  /// File name used when a video has no title.
  static const videoFallbackName = 'cineqo-video';
}

import 'brand.dart';

/// App-wide settings. Override the API at build time with
/// `flutter run --dart-define=API_BASE_URL=https://example.com`.
class AppConfig {
  /// The backend. Users never see this host; point it at the new domain
  /// once the backend is served from there (or pass API_BASE_URL).
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://cineqo.org',
  );

  /// The website, where plans are bought and the full admin lives.
  static const websiteUrl = String.fromEnvironment(
    'WEBSITE_URL',
    defaultValue: 'https://${AppBrand.domain}',
  );

  /// Solana network the wallet pays on. Use `devnet` with a devnet RPC to
  /// test without real SOL.
  static const solanaCluster = String.fromEnvironment(
    'SOLANA_CLUSTER',
    defaultValue: 'mainnet-beta',
  );
  static const solanaRpcUrl = String.fromEnvironment(
    'SOLANA_RPC_URL',
    defaultValue: 'https://api.mainnet-beta.solana.com',
  );

  /// Paid plans, payments and the Solana wallet. Off while everyone is on
  /// the free plan; build with --dart-define=BILLING_ENABLED=true to restore.
  static const billingEnabled = bool.fromEnvironment('BILLING_ENABLED');

  static const apiPrefix = '/api/v1';
  static const requestTimeout = Duration(seconds: 60);
  static const videoPollInterval = Duration(seconds: 3);
  static const maxIdeaChars = 3000;

  /// Optional production hooks for Cloudflare Turnstile (Web) and Firebase App Check
  /// (Apple App Attest / Google Play Integrity) when enabled on the backend.
  static Future<String?> Function(String? siteKey)? turnstileTokenProvider;
  static Future<String?> Function()? appCheckTokenProvider;
}

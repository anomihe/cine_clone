/// App-wide settings. Override the API at build time with
/// `flutter run --dart-define=API_BASE_URL=https://example.com`.
class AppConfig {
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.televoris.com',
  );

  /// The website, where plans are bought and the full admin lives.
  static const websiteUrl = String.fromEnvironment(
    'WEBSITE_URL',
    defaultValue: 'https://televoris.com',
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

  static const apiPrefix = '/api/v1';
  static const requestTimeout = Duration(seconds: 60);
  static const videoPollInterval = Duration(seconds: 3);
  static const maxIdeaChars = 3000;
}

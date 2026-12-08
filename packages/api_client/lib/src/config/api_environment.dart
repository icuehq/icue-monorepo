/// API environments for icue apps.
enum ApiEnvironment {
  dev(
    baseUrl: 'https://itraxpro.com',
    locationBaseUrl: 'https://dev-livetrack-api.itraxpro.com',
    locationApiKey: 'cd39cd2f8dc54e59a62c897b2d60cace',
  ),
  prod(
    baseUrl: 'https://icuepro.com',
    locationBaseUrl: 'https://dev-livetrack-api.itraxpro.com',
    locationApiKey: 'cd39cd2f8dc54e59a62c897b2d60cace',
  );

  const ApiEnvironment({
    required this.baseUrl,
    required this.locationBaseUrl,
    required this.locationApiKey,
  });

  /// Resolves the environment using compile-time flags:
  /// e.g. `--dart-define=ENV=prod` or `--dart-define=FLAVOR=prod`.
  /// Defaults to [ApiEnvironment.dev].
  factory ApiEnvironment.fromEnvironment() {
    const env = String.fromEnvironment('ENV');
    const flavor = String.fromEnvironment('FLAVOR');

    final target = env.isNotEmpty ? env : flavor;

    return switch (target.toLowerCase()) {
      'prod' || 'production' => ApiEnvironment.prod,
      _ => ApiEnvironment.dev,
    };
  }

  final String baseUrl;
  final String locationBaseUrl;
  final String locationApiKey;

  bool get isDev => this == ApiEnvironment.dev;
  bool get isProd => this == ApiEnvironment.prod;
}

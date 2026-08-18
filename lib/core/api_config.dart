/// Backend API connection info, read at build/run time via
/// `--dart-define-from-file=api_env.json` (see api_env.example.json).
class ApiConfig {
  ApiConfig._();

  static const String baseUrl = String.fromEnvironment('API_BASE_URL');

  /// Matches the `slug` seeded by backend/prisma/seed.ts — used by the login
  /// screen's "School Name" field to resolve which school's accounts to search.
  static const String schoolSlug = String.fromEnvironment(
    'API_SCHOOL_SLUG',
    defaultValue: 'moonant',
  );

  static bool get isConfigured => baseUrl.isNotEmpty;
}

class SupabaseConfig {
  const SupabaseConfig._();

  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const String setupHint =
      'Run with --dart-define-from-file=supabase.local.json.';

  static const String appScheme = 'ksnpropertyfinder';
  static const String appCallbackHost = 'auth-callback';

  static String get trimmedUrl => url.trim();
  static String get trimmedAnonKey => anonKey.trim();

  static String get confirmRedirect => '$appScheme://$appCallbackHost/confirm';

  static String get recoveryRedirect =>
      '$appScheme://$appCallbackHost/recovery';

  static String get oauthRedirect => '$appScheme://$appCallbackHost/oauth';

  static String? validate({required String url, required String anonKey}) {
    final value = url.trim();
    if (value.isEmpty) return 'SUPABASE_URL is missing.';
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !(uri.scheme == 'https' || uri.scheme == 'http') ||
        uri.host.isEmpty) {
      return 'SUPABASE_URL must be a valid http(s) URL.';
    }
    if (anonKey.trim().isEmpty) return 'SUPABASE_ANON_KEY is missing.';
    return null;
  }

  static String? get configurationError =>
      validate(url: trimmedUrl, anonKey: trimmedAnonKey);

  static bool get isConfigured => configurationError == null;

  static String _base() => trimmedUrl.replaceAll(RegExp(r'/+$'), '');

  static String avatarPublicUrl(String? path) {
    if (path == null || path.isEmpty || trimmedUrl.isEmpty) return '';
    return '${_base()}/storage/v1/object/public/avatars/$path';
  }

  /// Resolves a listing image reference to a loadable URL.
  ///
  /// The catalog rows still store the web app's local paths
  /// (`/images/listings/<file>`); those files live in the public
  /// `listing-photos/catalog/` bucket. Absolute URLs pass through unchanged.
  static String listingPhotoUrl(String path) {
    final trimmed = path.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmedUrl.isEmpty) return trimmed;
    const prefix = '/images/listings/';
    final file = trimmed.startsWith(prefix)
        ? trimmed.substring(prefix.length)
        : trimmed.replaceFirst(RegExp(r'^/+'), '');
    return '${_base()}/storage/v1/object/public/listing-photos/catalog/$file';
  }
}

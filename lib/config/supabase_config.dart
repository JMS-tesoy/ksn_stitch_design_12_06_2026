class SupabaseConfig {
  const SupabaseConfig._();

  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static const String appScheme = 'ksnpropertyfinder';
  static const String appCallbackHost = 'auth-callback';

  static String get confirmRedirect => '$appScheme://$appCallbackHost/confirm';

  static String get recoveryRedirect =>
      '$appScheme://$appCallbackHost/recovery';

  static bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;

  static String _base() => url.replaceAll(RegExp(r'/+$'), '');

  static String avatarPublicUrl(String? path) {
    if (path == null || path.isEmpty || url.isEmpty) return '';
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
    if (url.isEmpty) return trimmed;
    const prefix = '/images/listings/';
    final file = trimmed.startsWith(prefix)
        ? trimmed.substring(prefix.length)
        : trimmed.replaceFirst(RegExp(r'^/+'), '');
    return '${_base()}/storage/v1/object/public/listing-photos/catalog/$file';
  }
}

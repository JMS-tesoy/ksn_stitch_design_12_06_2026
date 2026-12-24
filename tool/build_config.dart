import 'dart:convert';
import 'dart:io';

Directory projectRoot() {
  final cwd = Directory.current.absolute;
  if (File(joinPath(cwd.path, 'pubspec.yaml')).existsSync()) return cwd;
  final scriptDir = File.fromUri(Platform.script).absolute.parent;
  return scriptDir.parent;
}

String? validateSupabaseConfig(File file) {
  if (!file.existsSync()) {
    return 'supabase.local.json was not found at ${file.path}.';
  }
  Object? decoded;
  try {
    decoded = jsonDecode(file.readAsStringSync());
  } on FormatException catch (error) {
    return 'supabase.local.json is not valid JSON (${error.message}).';
  }
  if (decoded is! Map) {
    return 'supabase.local.json must contain a JSON object.';
  }
  final url = decoded['SUPABASE_URL'];
  final anonKey = decoded['SUPABASE_ANON_KEY'];
  if (url is! String || url.trim().isEmpty) {
    return 'SUPABASE_URL is missing in supabase.local.json.';
  }
  if (anonKey is! String || anonKey.trim().isEmpty) {
    return 'SUPABASE_ANON_KEY is missing in supabase.local.json.';
  }
  final uri = Uri.tryParse(url.trim());
  if (uri == null ||
      !(uri.scheme == 'https' || uri.scheme == 'http') ||
      uri.host.isEmpty) {
    return 'SUPABASE_URL in supabase.local.json must be a valid http(s) URL.';
  }
  return null;
}

String flutterExecutable() {
  final env = Platform.environment;
  final explicit = env['FLUTTER']?.trim();
  if (explicit != null && explicit.isNotEmpty) return explicit;
  final flutterRoot = env['FLUTTER_ROOT']?.trim();
  if (flutterRoot != null && flutterRoot.isNotEmpty) {
    final candidate = joinPath(
      flutterRoot,
      'bin',
      Platform.isWindows ? 'flutter.bat' : 'flutter',
    );
    if (File(candidate).existsSync()) return candidate;
  }
  if (Platform.isWindows) {
    for (final candidate in const [
      r'D:\Flutter\SDK\flutter\bin\flutter.bat',
      r'C:\src\flutter\bin\flutter.bat',
    ]) {
      if (File(candidate).existsSync()) return candidate;
    }
    return 'flutter.bat';
  }
  return 'flutter';
}

String joinPath(String first, String second, [String? third]) =>
    [first, second, ?third].join(Platform.pathSeparator);

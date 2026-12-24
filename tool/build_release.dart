import 'dart:io';

import 'build_config.dart';

Future<void> main(List<String> args) async {
  if (args.contains('--help') || args.contains('-h')) {
    stdout.writeln(
      'Usage: dart run tool/build_release.dart [flutter build args...]',
    );
    stdout.writeln(
      'Builds a release APK with supabase.local.json and fails if the config '
      'is missing or invalid.',
    );
    return;
  }

  final root = projectRoot();
  final configFile = File(joinPath(root.path, 'supabase.local.json'));
  final configError = validateSupabaseConfig(configFile);
  if (configError != null) {
    stderr.writeln('Cannot build release: $configError');
    stderr.writeln(
      'Create supabase.local.json in ${root.path} with SUPABASE_URL and '
      'SUPABASE_ANON_KEY (see README).',
    );
    exitCode = 1;
    return;
  }

  final flutter = flutterExecutable();
  final buildArgs = <String>[
    'build',
    'apk',
    '--release',
    '--dart-define-from-file=supabase.local.json',
    ...args,
  ];
  stdout.writeln('Running: $flutter ${buildArgs.join(' ')}');
  try {
    final process = await Process.start(
      flutter,
      buildArgs,
      workingDirectory: root.path,
      mode: ProcessStartMode.inheritStdio,
      runInShell: Platform.isWindows,
    );
    exitCode = await process.exitCode;
  } on ProcessException catch (error) {
    stderr.writeln('Unable to run Flutter: ${error.message}');
    exitCode = 1;
  }
}

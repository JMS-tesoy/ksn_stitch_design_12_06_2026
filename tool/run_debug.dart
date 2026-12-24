import 'dart:convert';
import 'dart:io';

import 'build_config.dart';

Future<void> main(List<String> args) async {
  if (args.contains('--help') || args.contains('-h')) {
    stdout.writeln(
      'Usage: dart run tool/run_debug.dart [-d <device-id>] [flutter run args...]',
    );
    stdout.writeln(
      'Runs the app in debug mode with supabase.local.json. When -d is omitted, '
      'the only connected Android device is selected automatically.',
    );
    return;
  }

  final root = projectRoot();
  final configFile = File(joinPath(root.path, 'supabase.local.json'));
  final configError = validateSupabaseConfig(configFile);
  if (configError != null) {
    stderr.writeln('Cannot start the app: $configError');
    stderr.writeln(
      'Create supabase.local.json in ${root.path} with SUPABASE_URL and '
      'SUPABASE_ANON_KEY (see README).',
    );
    exitCode = 1;
    return;
  }

  final flutter = flutterExecutable();
  final hasDeviceArg = args.any(
    (arg) =>
        arg == '-d' ||
        arg.startsWith('-d=') ||
        arg == '--device-id' ||
        arg.startsWith('--device-id='),
  );
  final runArgs = <String>[
    'run',
    '--dart-define-from-file=supabase.local.json',
  ];
  if (!hasDeviceArg) {
    final deviceId = await _singleAndroidDevice(flutter, root.path);
    if (deviceId == null) return;
    runArgs.addAll(['-d', deviceId]);
  }
  runArgs.addAll(args);

  stdout.writeln('Running: $flutter ${runArgs.join(' ')}');
  try {
    final process = await Process.start(
      flutter,
      runArgs,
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

Future<String?> _singleAndroidDevice(
  String flutter,
  String workingDirectory,
) async {
  ProcessResult result;
  try {
    result = await Process.run(
      flutter,
      ['devices', '--machine'],
      workingDirectory: workingDirectory,
      runInShell: Platform.isWindows,
    );
  } on ProcessException catch (error) {
    stderr.writeln('Unable to run Flutter: ${error.message}');
    exitCode = 1;
    return null;
  }
  if (result.exitCode != 0) {
    stderr.writeln('flutter devices failed: ${result.stderr}');
    exitCode = result.exitCode;
    return null;
  }
  List<dynamic> devices;
  try {
    devices = jsonDecode(result.stdout.toString()) as List<dynamic>;
  } on FormatException {
    stderr.writeln('Could not read the device list from Flutter.');
    exitCode = 1;
    return null;
  }
  final android = devices
      .whereType<Map>()
      .where(
        (device) =>
            device['isSupported'] == true &&
            '${device['targetPlatform'] ?? ''}'.contains('android'),
      )
      .toList();
  if (android.length == 1) return android.first['id'] as String?;
  if (android.isEmpty) {
    final connected = devices
        .whereType<Map>()
        .where((device) => device['isSupported'] == true)
        .map((device) => '${device['name']} (${device['id']})')
        .join(', ');
    stderr.writeln(
      'No USB Android device found. Connected: '
      '${connected.isEmpty ? 'none' : connected}.',
    );
    stderr.writeln(
      'Connect a phone with USB debugging enabled, or pass -d <device-id>.',
    );
    exitCode = 1;
    return null;
  }
  final choices = android
      .map((device) => '${device['name']} (${device['id']})')
      .join(', ');
  stderr.writeln('Multiple Android devices found: $choices.');
  stderr.writeln('Pass -d <device-id> to choose one.');
  exitCode = 1;
  return null;
}

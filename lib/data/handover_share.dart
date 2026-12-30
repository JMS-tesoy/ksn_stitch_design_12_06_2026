import 'package:share_plus/share_plus.dart';

import '../models/handover.dart';

typedef HandoverFileSharer =
    Future<void> Function(List<HandoverFile> files, {String? subject});

Future<void> shareHandoverFiles(
  List<HandoverFile> files, {
  String? subject,
}) async {
  if (files.isEmpty) return;
  await SharePlus.instance.share(
    ShareParams(
      files: [
        for (final file in files)
          XFile.fromData(file.bytes, mimeType: file.mime, name: file.name),
      ],
      fileNameOverrides: [for (final file in files) file.name],
      subject: subject ?? 'KSN handover documents',
    ),
  );
}

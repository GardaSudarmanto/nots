import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'account_repository.dart';

/// Menyimpan ekspor ke file sementara lalu membuka lembar bagikan sistem
/// (simpan ke Drive/Files, kirim ke email, dll.).
typedef ExportSharer = Future<void> Function(DataExport export);

Future<void> shareExportFile(DataExport export) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/${export.fileName}');
  await file.writeAsString(export.json, flush: true);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'application/json')],
      subject: 'Data NOTS saya',
    ),
  );
}

final exportSharerProvider = Provider<ExportSharer>((ref) => shareExportFile);

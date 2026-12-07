/// Media tangkapan (US-2.2/2.3): pilih & kompres foto, OCR pratinjau, unggah.
/// Semua lewat antarmuka agar alur bisa dites tanpa kamera/ML Kit/Storage.
library;

import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Sisi terpanjang maksimal sebelum diunggah (US-2.3).
const kMaxImageSide = 1600;

/// Batas unggah (sama dengan storage.rules & backend).
const kMaxUploadBytes = 3 * 1024 * 1024;

// ---------------------------------------------------------------------------
// Kompresi — Dart murni (package:image), dijalankan di isolate.
// ---------------------------------------------------------------------------

/// Hasil kompresi: JPEG, orientasi EXIF sudah diterapkan, sisi terpanjang
/// ≤ [kMaxImageSide]. Null bila bukan gambar yang bisa dibaca.
Uint8List? compressImageSync(Uint8List input, {int quality = 80}) {
  final decoded = img.decodeImage(input);
  if (decoded == null) return null;
  var image = img.bakeOrientation(decoded);
  final longest = image.width > image.height ? image.width : image.height;
  if (longest > kMaxImageSide) {
    image = image.width >= image.height
        ? img.copyResize(
            image,
            width: kMaxImageSide,
            interpolation: img.Interpolation.average,
          )
        : img.copyResize(
            image,
            height: kMaxImageSide,
            interpolation: img.Interpolation.average,
          );
  }
  var out = img.encodeJpg(image, quality: quality);
  // Jaga-jaga untuk foto yang sangat "ramai": turunkan kualitas.
  if (out.length > kMaxUploadBytes && quality > 50) {
    out = img.encodeJpg(image, quality: 55);
  }
  return out;
}

Future<Uint8List?> compressImage(Uint8List input) =>
    compute(compressImageSync, input);

// ---------------------------------------------------------------------------
// Pilih foto
// ---------------------------------------------------------------------------

enum PhotoSource { camera, gallery }

abstract interface class PhotoPicker {
  /// Bytes foto asli; null bila dibatalkan.
  Future<Uint8List?> pick(PhotoSource source);
}

class ImagePickerPhotoPicker implements PhotoPicker {
  ImagePickerPhotoPicker([ImagePicker? picker])
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<Uint8List?> pick(PhotoSource source) async {
    final file = await _picker.pickImage(
      source: source == PhotoSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      // Kurangi beban memori sejak awal; kompresi final tetap di compressImage.
      maxWidth: 2400,
      maxHeight: 2400,
      imageQuality: 90,
      requestFullMetadata: false,
    );
    return file?.readAsBytes();
  }
}

// ---------------------------------------------------------------------------
// OCR pratinjau di perangkat (ADR-05) — ekstraksi final tetap di server.
// ---------------------------------------------------------------------------

abstract interface class OcrService {
  /// Teks yang terbaca ('' bila tidak ada). Tidak pernah melempar.
  Future<String> recognize(Uint8List jpeg);
}

class MlKitOcrService implements OcrService {
  @override
  Future<String> recognize(Uint8List jpeg) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    File? tmp;
    try {
      // ML Kit Android paling andal dari file.
      final dir = await getTemporaryDirectory();
      tmp = File(
        '${dir.path}/ocr_${DateTime.now().microsecondsSinceEpoch}.jpg',
      );
      await tmp.writeAsBytes(jpeg, flush: true);
      final result = await recognizer.processImage(
        InputImage.fromFilePath(tmp.path),
      );
      return result.text.trim();
    } on Object catch (e) {
      debugPrint('OCR gagal: $e');
      return '';
    } finally {
      await recognizer.close();
      try {
        await tmp?.delete();
      } on Object {
        // abaikan
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Unggah ke Storage
// ---------------------------------------------------------------------------

abstract interface class MediaUploader {
  /// Mengunggah media capture ke `captures/{uid}/{captureId}.{extension}`;
  /// mengembalikan storagePath.
  Future<String> upload({
    required String uid,
    required String captureId,
    required Uint8List bytes,
    required String extension,
    required String contentType,
  });
}

class FirebaseMediaUploader implements MediaUploader {
  FirebaseMediaUploader(this._storage);

  final FirebaseStorage _storage;

  @override
  Future<String> upload({
    required String uid,
    required String captureId,
    required Uint8List bytes,
    required String extension,
    required String contentType,
  }) async {
    final path = 'captures/$uid/$captureId.$extension';
    await _storage
        .ref(path)
        .putData(bytes, SettableMetadata(contentType: contentType))
        .timeout(const Duration(seconds: 30));
    return path;
  }
}

final photoPickerProvider = Provider<PhotoPicker>(
  (ref) => throw UnimplementedError('photoPickerProvider belum di-override'),
);
final ocrServiceProvider = Provider<OcrService>(
  (ref) => throw UnimplementedError('ocrServiceProvider belum di-override'),
);
final mediaUploaderProvider = Provider<MediaUploader>(
  (ref) => throw UnimplementedError('mediaUploaderProvider belum di-override'),
);

/// Kompresi bisa diganti di test (isolate `compute` lambat di widget test).
final imageCompressorProvider =
    Provider<Future<Uint8List?> Function(Uint8List)>((ref) => compressImage);

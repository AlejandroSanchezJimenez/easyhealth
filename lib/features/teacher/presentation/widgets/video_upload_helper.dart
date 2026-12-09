import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/providers.dart';
import '../../../../shared/models/content_status.dart';
import '../../../videos/domain/video_meta.dart';
import '../../../videos/videos_providers.dart';

/// Vídeo seleccionado desde galería/archivos, compatible con móvil y Web.
class PickedVideo {
  const PickedVideo({
    required this.name,
    required this.size,
    this.file,
    this.bytes,
  });

  final String name;
  final int size;
  final File? file;
  final Uint8List? bytes;
}

/// Abre el selector de vídeo adaptándose a móvil (`File`) o Web (`Uint8List`).
Future<PickedVideo?> pickVideoFile() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.video,
    withData: kIsWeb,
  );
  if (result == null || result.files.isEmpty) return null;

  final picked = result.files.single;
  if (kIsWeb) {
    final bytes = picked.bytes;
    if (bytes == null) return null;
    return PickedVideo(
      name: picked.name,
      size: bytes.lengthInBytes,
      bytes: bytes,
    );
  }

  final path = picked.path;
  if (path == null) return null;
  final file = File(path);
  return PickedVideo(
    name: picked.name,
    size: await file.length(),
    file: file,
  );
}

String? _videoContentType(String fileName) {
  final ext = fileName.split('.').last.toLowerCase();
  return switch (ext) {
    'mp4' || 'm4v' => 'video/mp4',
    'mov' => 'video/quicktime',
    'webm' => 'video/webm',
    'avi' => 'video/x-msvideo',
    'mkv' => 'video/x-matroska',
    _ => null,
  };
}

/// Sube [video] a Firebase Storage bajo `videos/<folder>/<id>/<name>`,
/// guarda su documento en `videos/` y devuelve su `id`.
Future<String> uploadPickedVideo({
  required WidgetRef ref,
  required PickedVideo video,
  required String folder,
  required String uid,
  required int durationSeconds,
  required void Function(double progress) onProgress,
}) async {
  final id = const Uuid().v4();
  final safeName = video.name.isNotEmpty ? video.name : '$folder.mp4';
  final path = 'videos/$folder/$id/$safeName';
  final storageRef = ref.read(storageProvider).ref(path);
  final contentType = _videoContentType(safeName);
  final metadata =
      contentType != null ? SettableMetadata(contentType: contentType) : null;

  final UploadTask task;
  if (kIsWeb || video.bytes != null) {
    task = storageRef.putData(video.bytes!, metadata);
  } else {
    task = storageRef.putFile(video.file!, metadata);
  }

  task.snapshotEvents.listen((s) {
    if (s.totalBytes > 0) {
      onProgress(s.bytesTransferred / s.totalBytes);
    }
  });

  final snap = await task;
  final url = await snap.ref.getDownloadURL();

  await ref.read(videoRemoteProvider).save(
        VideoMeta(
          id: id,
          storagePath: path,
          downloadUrl: url,
          durationSeconds: durationSeconds,
          fileSize: video.size,
          status: ContentStatus.published,
        ),
        id: id,
        uid: uid,
      );
  return id;
}

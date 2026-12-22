/*
Copyright 2026 Ylian Saint-Hilaire
Licensed under the Apache License, Version 2.0
http://www.apache.org/licenses/LICENSE-2.0

Compatibility adapter for the file_picker 11 API used throughout HTCommander.
The upstream 12.x federated plugin fixes Android registration with AGP 9, but
changes result and save-path types. Keep that migration isolated here.
*/

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart' as upstream;
import 'package:flutter/foundation.dart' show visibleForTesting;

typedef FileType = upstream.FileType;

/// The subset of PlatformFile consumed by the existing application UI.
class PlatformFile {
  PlatformFile._(this._source, this.bytes, this.size);

  final upstream.PlatformFile _source;
  final Uint8List? bytes;
  final int size;

  String get name => _source.name;
  String? get path => _source.path;
  String? get extension => _source.extension;

  Future<Uint8List> readAsBytes() =>
      bytes == null ? _source.readAsBytes() : Future<Uint8List>.value(bytes!);

  Future<int> length() async => size;
}

/// Legacy-shaped result; an empty native selection is represented by null.
class FilePickerResult {
  const FilePickerResult(this.files);

  final List<PlatformFile> files;
}

/// Keeps existing call sites stable while using the maintained federated API.
class FilePicker {
  @visibleForTesting
  static Future<String?> Function(String fileName, Uint8List bytes)?
      saveFileOverride;
  static Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    bool allowMultiple = false,
    bool withData = false,
    int compressionQuality = 0,
  }) async {
    // Keep the platform-interface pickFiles path for compatibility with
    // existing test doubles and older platform implementations. The upstream
    // pickFile convenience method is not implemented by every legacy mock.
    // ignore: deprecated_member_use
    final selected = await upstream.FilePicker.pickFiles(
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
      type: type,
      allowedExtensions: allowedExtensions,
      allowMultiple: allowMultiple,
      compressionQuality: compressionQuality,
    );
    if (selected.isEmpty) return null;

    final files = await Future.wait(selected.map((file) async {
      final bytes = withData ? await file.readAsBytes() : null;
      final size = await file.length();
      return PlatformFile._(file, bytes, size);
    }));
    return FilePickerResult(files);
  }

  static Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    bool withData = false,
    int compressionQuality = 0,
  }) async {
    final result = await pickFiles(
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
      type: type,
      allowedExtensions: allowedExtensions,
      withData: withData,
      compressionQuality: compressionQuality,
    );
    return result?.files.single;
  }

  /// Legacy path return type. The 12.x API returns a Uri and requires bytes.
  /// An empty payload preserves desktop flows that write the selected path
  /// themselves after the dialog closes.
  static Future<String?> saveFile({
    required String fileName,
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Uint8List? bytes,
  }) async {
    final payload = bytes ?? Uint8List(0);
    final testOverride = saveFileOverride;
    if (testOverride != null) return testOverride(fileName, payload);

    final uri = await upstream.FilePicker.saveFile(
      dialogTitle: dialogTitle,
      fileName: fileName,
      initialDirectory: initialDirectory,
      type: type,
      allowedExtensions: allowedExtensions,
      bytes: payload,
    );
    if (uri == null) return null;
    return uri.scheme == 'file' ? uri.toFilePath() : uri.toString();
  }

  static Future<String?> getDirectoryPath({
    String? dialogTitle,
    String? initialDirectory,
  }) =>
      upstream.FilePicker.getDirectoryPath(
        dialogTitle: dialogTitle,
        initialDirectory: initialDirectory,
      );

  static Future<void> clearTemporaryFiles() =>
      upstream.FilePicker.clearTemporaryFiles();
}

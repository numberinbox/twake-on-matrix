import 'dart:async';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';

/// A picked file whose contents are read when asked, or never ([fails]).
final class ChosenFile extends PlatformFile {
  ChosenFile(
    this.name, {
    List<int> bytes = const [1, 2, 3],
    this.fails = false,
    this.gate,
    String? path,
  }) : bytes = Uint8List.fromList(bytes),
       path = path ?? 'picked/$name';

  @override
  final String name;
  final Uint8List bytes;
  final bool fails;
  final String path;

  /// Holds the read until it completes.
  final Completer<void>? gate;

  @override
  Uri get uri => Uri.file(path);
  @override
  XFile get xFile => gate == null
      ? XFile.fromData(bytes, path: path, name: name)
      : _GatedXFile(this);
  @override
  int? lengthSync() => bytes.length;
  @override
  Future<int?> length() async => bytes.length;
  @override
  Future<Uint8List> readAsBytes() async {
    await gate?.future;
    if (fails) throw StateError('unreadable');
    return bytes;
  }

  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(bytes);
}

/// The same file for code that reads it as an `XFile`.
class _GatedXFile extends XFile {
  _GatedXFile(this.file) : super(file.path);

  final ChosenFile file;

  @override
  String get name => file.name;

  @override
  Future<Uint8List> readAsBytes() => file.readAsBytes();
}

/// The system picker: the user chooses [files], or cancels when it is empty.
class FakeFilePicker extends FilePickerPlatform {
  FakeFilePicker([this.files = const []]);

  final List<PlatformFile> files;
  final asked = <(FileType, List<String>?)>[];

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    asked.add((type, allowedExtensions));
    return files.firstOrNull;
  }

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    asked.add((type, allowedExtensions));
    return files;
  }
}

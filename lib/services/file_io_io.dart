import 'dart:io';

Future<bool> get supportsLocalFileSystem async => true;

Future<String> defaultAppDataDirectory() async {
  final sep = Platform.pathSeparator;
  if (Platform.isWindows) {
    final appData = Platform.environment['APPDATA'] ?? Platform.environment['USERPROFILE'] ?? '.';
    return '$appData${sep}ThongAm';
  }
  final home = Platform.environment['HOME'] ?? Directory.systemTemp.path;
  return '$home$sep.thongam';
}

Future<String?> readTextFile(String path) async {
  final file = File(path);
  if (!await file.exists()) return null;
  return file.readAsString();
}

/// Ghi tệp nguyên tử (ghi ra tệp .tmp cùng thư mục rồi đổi tên) để an toàn cho Obsidian Vault.
Future<void> writeTextFileAtomic(String path, String content) async {
  final file = File(path);
  await file.parent.create(recursive: true);
  final tmp = File('$path.tmp');
  await tmp.writeAsString(content);
  if (await file.exists()) {
    await file.delete();
  }
  await tmp.rename(path);
}

Future<bool> fileExists(String path) => File(path).exists();

String joinPath(String folder, String filename) {
  final sep = Platform.pathSeparator;
  final trimmed = folder.endsWith(sep) || folder.endsWith('/') || folder.endsWith('\\')
      ? folder.substring(0, folder.length - 1)
      : folder;
  return '$trimmed$sep$filename';
}

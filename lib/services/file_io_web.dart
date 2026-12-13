final Map<String, String> _memoryFiles = {};

Future<bool> get supportsLocalFileSystem async => false;

Future<String> defaultAppDataDirectory() async => '/thongam-web-sandbox';

Future<String?> readTextFile(String path) async => _memoryFiles[path];

Future<void> writeTextFileAtomic(String path, String content) async {
  _memoryFiles[path] = content;
}

Future<bool> fileExists(String path) async => _memoryFiles.containsKey(path);

String joinPath(String folder, String filename) {
  final trimmed = folder.endsWith('/') ? folder.substring(0, folder.length - 1) : folder;
  return '$trimmed/$filename';
}

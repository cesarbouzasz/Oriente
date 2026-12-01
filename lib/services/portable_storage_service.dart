import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class PortableStorageService {
  Future<Directory> root() async {
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      final executable = File(Platform.resolvedExecutable);
      final directory = executable.parent;
      final portable = Directory(p.join(directory.path, 'CercanoOrienteData'));
      try {
        await portable.create(recursive: true);
        return portable;
      } on FileSystemException {
        // Si el ejecutable está en una ubicación sin permisos de escritura,
        // se utiliza el directorio privado de la aplicación.
      }
    }
    return getApplicationSupportDirectory();
  }

  Future<void> ensureFolders() async {
    final base = await root();
    for (final name in ['bases', 'fotos', 'documentos', 'plantillas', 'temporales', 'backups', 'exportaciones']) {
      await Directory(p.join(base.path, name)).create(recursive: true);
    }
  }

  Future<File> copyInto(String sourcePath, String folder, {String? fileName}) async {
    await ensureFolders();
    final base = await root();
    final source = File(sourcePath);
    final targetName = fileName ?? p.basename(sourcePath);
    return source.copy(p.join(base.path, folder, targetName));
  }

  Future<String> relativePath(String absolutePath) async {
    final base = await root();
    return p.relative(absolutePath, from: base.path);
  }

  Future<File> resolve(String storedPath) async {
    final base = await root();
    final path = p.isAbsolute(storedPath) ? storedPath : p.join(base.path, storedPath);
    return File(path);
  }
}

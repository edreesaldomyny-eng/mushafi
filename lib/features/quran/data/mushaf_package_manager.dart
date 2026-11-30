import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

/// مسؤول عن تنزيل حزمة مصحف المدينة وتثبيتها والتحقق منها.
class MushafPackageManager {
  static const String _baseUrl =
      'https://github.com/edreesaldomyny-eng/mushafi/releases/download/mushaf-assets-v1';

  static const String _zipName = 'mushaf-assets-v1.zip';
  static const String _checksumName = 'mushaf-assets-v1.sha256';

  static const String _version = 'mushaf-assets-v1';

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(minutes: 10),
      followRedirects: true,
      maxRedirects: 5,
    ),
  );

  Future<Directory> _rootDirectory() async {
    final appDir = await getApplicationSupportDirectory();
    final directory = Directory('${appDir.path}/mushaf');

    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }

    return directory;
  }

  Future<bool> isInstalled() async {
    try {
      final root = await _rootDirectory();

      final marker = File('${root.path}/.installed');
      final manifest = File('${root.path}/manifest.json');

      if (!await marker.exists() || !await manifest.exists()) {
        return false;
      }

      final content = await marker.readAsString();
      return content.trim() == _version;
    } catch (_) {
      return false;
    }
  }

  Future<void> downloadAndInstall({
    required void Function(double progress) onProgress,
    CancelToken? cancelToken,
  }) async {
    final root = await _rootDirectory();

    final zipFile = File('${root.path}/$_zipName');
    final checksumFile = File('${root.path}/$_checksumName');

    final temporaryDirectory =
        Directory('${root.path}/install_temp');

    if (await isInstalled()) {
      onProgress(1);
      return;
    }

    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }

    await temporaryDirectory.create(recursive: true);

    // تنزيل ملف التحقق.
    await _dio.download(
      '$_baseUrl/$_checksumName',
      checksumFile.path,
      deleteOnError: false,
      cancelToken: cancelToken,
    );

    // تنزيل الحزمة مع دعم استئناف التنزيل.
    await _downloadWithResume(
      '$_baseUrl/$_zipName',
      zipFile,
      onProgress,
      cancelToken,
    );

    // التحقق من بصمة ZIP.
    final checksumText = await checksumFile.readAsString();
    final expectedHash = checksumText.trim().split(RegExp(r'\s+')).first;

    final actualHash = await _calculateFileHash(zipFile);

    if (actualHash.toLowerCase() != expectedHash.toLowerCase()) {
      throw Exception('فشل التحقق من سلامة حزمة المصحف.');
    }

    // فك ضغط الحزمة.
    final bytes = await zipFile.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    final extractedFiles = <String>[];

    for (final file in archive.files) {
      if (!file.isFile) continue;

      final relativePath = file.name.replaceAll('\\', '/');

      if (relativePath.startsWith('/') ||
          relativePath.split('/').contains('..')) {
        throw Exception('مسار ملف غير آمن داخل الحزمة.');
      }

      final outputFile =
          File('${temporaryDirectory.path}/$relativePath');

      await outputFile.parent.create(recursive: true);

      final content = file.content as List<int>;
      await outputFile.writeAsBytes(content, flush: true);

      extractedFiles.add(relativePath);
    }

    // التحقق من وجود manifest.
    final manifestFile =
        File('${temporaryDirectory.path}/manifest.json');

    if (!await manifestFile.exists()) {
      throw Exception('ملف manifest.json غير موجود.');
    }

    final manifest = jsonDecode(
      await manifestFile.readAsString(),
    ) as Map<String, dynamic>;

    final files = manifest['files'];

    if (files is! List || files.isEmpty) {
      throw Exception('قائمة ملفات الحزمة غير صالحة.');
    }

    // التحقق من بصمة كل ملف.
    for (final item in files) {
      final entry = item as Map<String, dynamic>;

      final relativePath = entry['path'] as String;
      final expectedFileHash = entry['sha256'] as String;

      final file = File(
        '${temporaryDirectory.path}/$relativePath',
      );

      if (!await file.exists()) {
        throw Exception('ملف مفقود: $relativePath');
      }

      final actualFileHash = await _calculateFileHash(file);

      if (actualFileHash.toLowerCase() !=
          expectedFileHash.toLowerCase()) {
        throw Exception('ملف تالف: $relativePath');
      }
    }

    // التأكد من عدد الصفحات والخطوط.
    final pageCount = extractedFiles
        .where((f) => f.startsWith('pages/page-') && f.endsWith('.json'))
        .length;

    final fontCount = extractedFiles
        .where((f) => f.startsWith('fonts/QCF2') && f.endsWith('.ttf'))
        .length;

    if (pageCount != 604 || fontCount != 604) {
      throw Exception('عدد صفحات أو خطوط المصحف غير صحيح.');
    }

    // نقل الملفات إلى مجلد التثبيت النهائي.
    final pagesSource = Directory('${temporaryDirectory.path}/pages');
    final fontsSource = Directory('${temporaryDirectory.path}/fonts');

    final pagesTarget = Directory('${root.path}/pages');
    final fontsTarget = Directory('${root.path}/fonts');

    if (await pagesTarget.exists()) {
      await pagesTarget.delete(recursive: true);
    }

    if (await fontsTarget.exists()) {
      await fontsTarget.delete(recursive: true);
    }

    await pagesSource.rename(pagesTarget.path);
    await fontsSource.rename(fontsTarget.path);

    await File('${root.path}/manifest.json').writeAsString(
      await manifestFile.readAsString(),
    );

    await File('${root.path}/.installed').writeAsString(_version);

    await temporaryDirectory.delete(recursive: true);

    onProgress(1);
  }

  Future<void> _downloadWithResume(
    String url,
    File destination,
    void Function(double progress) onProgress,
    CancelToken? cancelToken,
  ) async {
    int downloaded = 0;

    if (await destination.exists()) {
      downloaded = await destination.length();
    }

    final response = await _dio.get<ResponseBody>(
      url,
      options: Options(
        responseType: ResponseType.stream,
        headers: downloaded > 0
            ? {'Range': 'bytes=$downloaded-'}
            : {},
        validateStatus: (status) =>
            status == 200 || status == 206,
      ),
      cancelToken: cancelToken,
    );

    final statusCode = response.statusCode ?? 0;

    if (downloaded > 0 && statusCode != 206) {
      downloaded = 0;
    }

    final total = response.headers
            .value('content-length')
            ?.let(int.tryParse) ??
        0;

    final sink = destination.openWrite(
      mode: downloaded > 0 ? FileMode.append : FileMode.write,
    );

    int received = downloaded;

    try {
      await for (final chunk in response.data!.stream) {
        sink.add(chunk);
        received += chunk.length;

        if (total > 0) {
          onProgress(received / (total + downloaded));
        }
      }

      await sink.flush();
    } finally {
      await sink.close();
    }
  }

  Future<String> _calculateFileHash(File file) async {
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString();
  }

  Future<void> cancel() async {
    _dio.close(force: true);
  }
}

extension _NullableInt on String {
  T? let<T>(T? Function(String) action) => action(this);
}

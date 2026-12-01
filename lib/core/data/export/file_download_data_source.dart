import 'package:fpdart/fpdart.dart';

import '../../errors/failure.dart';
import '../../resources/strings/app_strings.dart';
import 'export_document.dart';
import 'file_saver_stub.dart'
    if (dart.library.js_interop) 'file_saver_web.dart';

class FileDownloadDataSource {
  const FileDownloadDataSource();

  Either<Failure, Unit> save(ExportFile file) {
    try {
      saveFileBytes(file.bytes, file.name, file.format.mimeType);
      return right(unit);
    } catch (_) {
      return left(const DataFailure(AppStrings.fileSaveFailed));
    }
  }
}

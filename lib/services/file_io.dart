/// Platform file helpers, with a no-op implementation for the web.
///
/// Mobile/desktop use dart:io-backed implementations (`file_io_io.dart`);
/// the browser build uses the stub (`file_io_stub.dart`).
export 'file_io_stub.dart' if (dart.library.io) 'file_io_io.dart';

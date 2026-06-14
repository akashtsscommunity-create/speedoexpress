import 'dart:developer' as developer;

class AppLog {
  static void d(String tag, dynamic message) {
    developer.log(
      message.toString(),
      name: tag,
    );
  }

  static void e(
      String tag,
      dynamic error, [
        StackTrace? stackTrace,
      ]) {
    developer.log(
      error.toString(),
      name: tag,
      error: error,
      stackTrace: stackTrace,
    );
  }
}
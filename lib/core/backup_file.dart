/// Saving and opening a backup file. Web: browser download and file picker.
/// Android: the system save and open screens, through WidgetBridge. iOS: to do (v2).
library;

export 'backup_file_stub.dart' if (dart.library.js_interop) 'backup_file_web.dart';

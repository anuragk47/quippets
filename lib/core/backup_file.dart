/// Saving and opening a backup file. Web: browser download and file picker.
/// Android and iOS: the system save and open screens, through WidgetBridge.
library;

export 'backup_file_stub.dart' if (dart.library.js_interop) 'backup_file_web.dart';

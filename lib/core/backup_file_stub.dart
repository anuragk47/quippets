import 'widget_bridge.dart';

/// Android: the system save and open screens, through the app's channel.
bool get backupSupported => WidgetBridge.supported;

/// Returns false if the person cancelled.
Future<bool> saveTextFile(String name, String text) async {
  if (!WidgetBridge.supported) throw UnsupportedError('Backups are not available here yet.');
  return WidgetBridge.saveFile(name, text);
}

Future<String?> pickTextFile() async {
  if (!WidgetBridge.supported) throw UnsupportedError('Backups are not available here yet.');
  return WidgetBridge.openFile();
}

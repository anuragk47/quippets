/// Not wired up outside the web yet.
bool get backupSupported => false;

Future<void> saveTextFile(String name, String text) async => throw UnsupportedError('Backups need the web app for now.');

Future<String?> pickTextFile() async => throw UnsupportedError('Backups need the web app for now.');

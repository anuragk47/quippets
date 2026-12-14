/// Sharing a picture with a message. Web: the browser's share sheet when it
/// can share images (most phones), otherwise the picture is downloaded and
/// the link copied. Android and iOS: the system share sheet (share_plus).
library;

export 'share_image_io.dart' if (dart.library.js_interop) 'share_image_web.dart';

/// What happened when sharing.
///   needsTap: the browser wanted a fresh tap before opening its share sheet
///   (drawing the picture took too long after the first one; iPhones do this).
enum ShareOutcome { shared, cancelled, downloaded, needsTap }

/// Captures production Flutter failures with full context and ships them to
/// an ERON backend.
///
/// Call [EronSDK.init] before `runApp`. Collectors, an HTTP client swap
/// and screenshots are opt-in, since each needs wiring only the host app can
/// do. Wrap anything sensitive in [EronMask] — nothing here finds
/// sensitive UI on its own.
library;

export 'src/build_identity.dart';
export 'src/collectors/collector.dart';
export 'src/collectors/device_collector.dart';
export 'src/collectors/log_collector.dart';
export 'src/collectors/network_collector.dart';
export 'src/collectors/network_interceptor.dart';
export 'src/collectors/route_collector.dart';
export 'src/collectors/screenshot_collector.dart';
export 'src/crypto/eron_cipher.dart';
export 'src/eron_event.dart';
export 'src/eron_capture.dart';
export 'src/eron_queue.dart';
export 'src/eron_sdk_base.dart';
export 'src/upload/eron_uploader.dart';
export 'src/upload/transport.dart';
export 'src/watchdog/ui_watchdog.dart';
// `show`: that file also declares `eronMaskingActive`, which only
// ScreenshotCollector may write.
export 'src/widgets/eron_mask.dart' show EronMask;

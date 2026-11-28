// Picks the AreaStore for the current platform.
export 'area_store_platform_io.dart'
    if (dart.library.js_interop) 'area_store_platform_web.dart';

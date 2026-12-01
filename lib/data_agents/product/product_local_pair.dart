// Conditional export: io variant on desktop/mobile, web stub on web.
export 'product_local_pair_io.dart'
    if (dart.library.js_interop) 'product_local_pair_web.dart';

library;

import 'package:voosu_sdk/src/platform/runtime_platform_stub.dart'
    if (dart.library.io) 'package:voosu_sdk/src/platform/runtime_platform_io.dart'
    as impl;

String get runtimeOperatingSystem => impl.operatingSystem;

String get runtimePlatformName => impl.platformName;

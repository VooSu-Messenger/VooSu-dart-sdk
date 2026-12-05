import 'dart:io' show Platform;

String get operatingSystem => Platform.operatingSystem;

String get platformName {
  if (Platform.isAndroid) {
    return 'Android';
  }
  
  if (Platform.isFuchsia) {
    return 'Fuchsia';
  }

  if (Platform.isIOS) {
    return 'IOS';
  }

  if (Platform.isLinux) {
    return 'Linux';
  }

  if (Platform.isMacOS) {
    return 'MacOS';
  }

  if (Platform.isWindows) {
    return 'Windows';
  }

  return 'Unknown';
}

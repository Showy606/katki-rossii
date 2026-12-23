class ApiConfig {
 
  static const bool useAndroidEmulator = false;

  static const String emulatorUrl = 'http://10.0.2.2:8000';
  static const String localNetworkUrl = 'https://prudently-capable-moonfish.cloudpub.ru';

  static String get baseUrl =>
    useAndroidEmulator ? emulatorUrl : localNetworkUrl;

  static String resolveMediaUrl(String url) {
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return url;
    }
    final cleanBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final cleanPath = url.startsWith('/') ? url : '/$url';
    return '$cleanBase$cleanPath';
  }
}
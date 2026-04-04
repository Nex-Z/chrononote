import 'dart:convert';
import 'dart:io';

import 'package:package_info_plus/package_info_plus.dart';

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.releaseUrl,
    required this.downloadUrl,
    required this.hasUpdate,
  });

  final String currentVersion;
  final String latestVersion;
  final String releaseUrl;
  final String downloadUrl;
  final bool hasUpdate;
}

class AppUpdateService {
  static const String _owner = 'Nex-Z';
  static const String _repo = 'chrononote';

  Future<AppUpdateInfo> checkForUpdate() async {
    final packageInfo = await PackageInfo.fromPlatform();
    final currentVersion = packageInfo.version;
    final latestVersion = await _fetchLatestVersion();
    final releaseUrl = _fallbackReleaseUrl;
    final downloadUrl = _latestApkUrl;

    return AppUpdateInfo(
      currentVersion: currentVersion,
      latestVersion: latestVersion,
      releaseUrl: releaseUrl,
      downloadUrl: downloadUrl,
      hasUpdate: _compareVersions(latestVersion, currentVersion) > 0,
    );
  }

  Future<String> _fetchLatestVersion() async {
    try {
      final release = await _fetchLatestReleaseFromApi();
      return _normalizeVersion(release['tag_name'] as String? ?? '');
    } catch (_) {
      return _fetchLatestVersionFromRedirect();
    }
  }

  Future<Map<String, dynamic>> _fetchLatestReleaseFromApi() async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(
        Uri.parse('https://api.github.com/repos/$_owner/$_repo/releases/latest'),
      );
      request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      request.headers.set(HttpHeaders.userAgentHeader, 'ChronoNoteApp/1.0');
      final response = await request.close().timeout(const Duration(seconds: 6));
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('GitHub release request failed: ${response.statusCode}');
      }
      final content = await response.transform(utf8.decoder).join();
      final decoded = jsonDecode(content);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Unexpected release payload.');
      }
      return decoded;
    } finally {
      client.close(force: true);
    }
  }

  Future<String> _fetchLatestVersionFromRedirect() async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse(_fallbackReleaseUrl));
      request.followRedirects = false;
      request.headers.set(HttpHeaders.userAgentHeader, 'ChronoNoteApp/1.0');
      final response = await request.close().timeout(const Duration(seconds: 6));
      final location = response.headers.value(HttpHeaders.locationHeader);
      if (location == null || location.isEmpty) {
        throw const HttpException('Missing GitHub redirect location.');
      }
      final uri = Uri.parse(location);
      final lastSegment = uri.pathSegments.isEmpty ? '' : uri.pathSegments.last;
      final version = _normalizeVersion(lastSegment);
      if (version.isEmpty) {
        throw const FormatException('Unexpected release redirect.');
      }
      return version;
    } finally {
      client.close(force: true);
    }
  }

  String _normalizeVersion(String version) {
    final trimmed = version.trim();
    if (trimmed.startsWith('v') || trimmed.startsWith('V')) {
      return trimmed.substring(1);
    }
    return trimmed;
  }

  int _compareVersions(String left, String right) {
    final leftParts = left.split('.').map(int.tryParse).toList(growable: false);
    final rightParts = right.split('.').map(int.tryParse).toList(growable: false);
    final maxLength = leftParts.length > rightParts.length
        ? leftParts.length
        : rightParts.length;
    for (var index = 0; index < maxLength; index += 1) {
      final leftValue = index < leftParts.length ? (leftParts[index] ?? 0) : 0;
      final rightValue = index < rightParts.length ? (rightParts[index] ?? 0) : 0;
      if (leftValue != rightValue) {
        return leftValue.compareTo(rightValue);
      }
    }
    return 0;
  }

  String get _fallbackReleaseUrl =>
      'https://github.com/$_owner/$_repo/releases/latest';

  String get _latestApkUrl =>
      'https://github.com/$_owner/$_repo/releases/latest/download/chrononote-latest.apk';
}

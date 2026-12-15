import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../models/lock_model.dart';

const String kAppVersion = '1.1.0';
const int kAppBuildNumber = 2;

const String kUpdateManifestUrl = String.fromEnvironment(
  'UPDATE_MANIFEST_URL',
  defaultValue: 'https://smart-padlock-e4b34.web.app/app-version.json',
);

class AppUpdateManifest {
  const AppUpdateManifest({
    required this.latestVersion,
    required this.buildNumber,
    required this.minSupportedVersion,
    required this.forceUpdate,
    required this.releaseDate,
    required this.downloadUrl,
    required this.apkAssetName,
    required this.changelog,
  });

  final String latestVersion;
  final int buildNumber;
  final String minSupportedVersion;
  final bool forceUpdate;
  final String releaseDate;
  final String downloadUrl;
  final String apkAssetName;
  final List<String> changelog;

  factory AppUpdateManifest.fromJson(Map<String, dynamic> json) {
    final rawLog = json['changelog'];
    final notes = rawLog is List
        ? rawLog.map((e) => e.toString()).where((s) => s.isNotEmpty).toList()
        : const <String>[];

    return AppUpdateManifest(
      latestVersion: (json['latestVersion'] as String?)?.trim() ?? kAppVersion,
      buildNumber: (json['buildNumber'] as num?)?.round() ?? kAppBuildNumber,
      minSupportedVersion:
          (json['minSupportedVersion'] as String?)?.trim() ?? '1.0.0',
      forceUpdate: (json['forceUpdate'] as bool?) ?? false,
      releaseDate: (json['releaseDate'] as String?)?.trim() ?? '',
      downloadUrl: (json['downloadUrl'] as String?)?.trim() ??
          'https://github.com/jupitvq/Smart-Lock/releases/latest',
      apkAssetName:
          (json['apkAssetName'] as String?)?.trim() ?? 'smart-lock-manager.apk',
      changelog: notes,
    );
  }
}

enum AppUpdateStatus {
  idle,
  checking,
  upToDate,
  updateAvailable,
  error,
}

class AppUpdateCheckResult {
  const AppUpdateCheckResult({
    required this.status,
    this.currentVersion = kAppVersion,
    this.currentBuildNumber = kAppBuildNumber,
    this.manifest,
    this.errorMessage,
    this.checkedAt,
  });

  final AppUpdateStatus status;
  final String currentVersion;
  final int currentBuildNumber;
  final AppUpdateManifest? manifest;
  final String? errorMessage;
  final DateTime? checkedAt;

  bool get hasUpdate =>
      status == AppUpdateStatus.updateAvailable && manifest != null;
}

bool isAppUpdateAvailable({
  required String currentVersion,
  required int currentBuildNumber,
  required AppUpdateManifest manifest,
}) {
  if (isFirmwareUpdateAvailable(currentVersion, manifest.latestVersion)) {
    return true;
  }
  final cur = parseSemver(currentVersion);
  final lat = parseSemver(manifest.latestVersion);
  final sameSemver = cur[0] == lat[0] && cur[1] == lat[1] && cur[2] == lat[2];
  return sameSemver && manifest.buildNumber > currentBuildNumber;
}

class AppUpdateService {
  AppUpdateService({
    this.manifestUrl = kUpdateManifestUrl,
    this.currentVersion = kAppVersion,
    this.currentBuildNumber = kAppBuildNumber,
    this.client,
  });

  final String manifestUrl;
  final String currentVersion;
  final int currentBuildNumber;
  final http.Client? client;

  Future<AppUpdateCheckResult> checkForUpdate() async {
    final httpClient = client ?? http.Client();
    final ownsClient = client == null;
    try {
      final uri = Uri.parse(manifestUrl).replace(
        queryParameters: <String, String>{
          't': DateTime.now().millisecondsSinceEpoch.toString(),
        },
      );
      final response = await httpClient
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 8));

      if (response.statusCode != 200) {
        return AppUpdateCheckResult(
          status: AppUpdateStatus.error,
          currentVersion: currentVersion,
          currentBuildNumber: currentBuildNumber,
          errorMessage: 'Update server responded with HTTP ${response.statusCode}.',
          checkedAt: DateTime.now(),
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return AppUpdateCheckResult(
          status: AppUpdateStatus.error,
          currentVersion: currentVersion,
          currentBuildNumber: currentBuildNumber,
          errorMessage: 'Invalid update manifest format.',
          checkedAt: DateTime.now(),
        );
      }

      final manifest = AppUpdateManifest.fromJson(decoded);
      final available = isAppUpdateAvailable(
        currentVersion: currentVersion,
        currentBuildNumber: currentBuildNumber,
        manifest: manifest,
      );

      return AppUpdateCheckResult(
        status: available
            ? AppUpdateStatus.updateAvailable
            : AppUpdateStatus.upToDate,
        currentVersion: currentVersion,
        currentBuildNumber: currentBuildNumber,
        manifest: manifest,
        checkedAt: DateTime.now(),
      );
    } on TimeoutException {
      return AppUpdateCheckResult(
        status: AppUpdateStatus.error,
        currentVersion: currentVersion,
        currentBuildNumber: currentBuildNumber,
        errorMessage: 'Update check timed out. Check your internet connection.',
        checkedAt: DateTime.now(),
      );
    } catch (e) {
      return AppUpdateCheckResult(
        status: AppUpdateStatus.error,
        currentVersion: currentVersion,
        currentBuildNumber: currentBuildNumber,
        errorMessage: 'Could not check for updates ($e).',
        checkedAt: DateTime.now(),
      );
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  Future<bool> openDownloadUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static AppUpdateManifest samplePreviewManifest() {
    return const AppUpdateManifest(
      latestVersion: '1.2.0',
      buildNumber: 3,
      minSupportedVersion: '1.0.0',
      forceUpdate: false,
      releaseDate: '2026-12-20',
      downloadUrl: 'https://github.com/jupitvq/Smart-Lock/releases/latest',
      apkAssetName: 'smart-lock-manager.apk',
      changelog: [
        'Faster Firestore cold-start caching with shimmer skeletons',
        'In-app update checker via Firebase Hosting manifest',
        'Improved Material 3 Calendar & IF-WHEN-THEN automation triggers',
      ],
    );
  }
}

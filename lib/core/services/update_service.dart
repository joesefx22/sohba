import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:version/version.dart';

import 'package:sohba/core/config/app_config.dart';

class UpdateInfo {
  final String version;
  final int versionCode;
  final String downloadUrl;
  final String releaseNotes;
  final bool force;

  const UpdateInfo({
    required this.version,
    required this.versionCode,
    required this.downloadUrl,
    required this.releaseNotes,
    required this.force,
  });

  static UpdateInfo? fromRow(
    Map<String, dynamic> row, {
    bool? forceOverride,
  }) {
    final rawVersion = (row['version'] as String?)?.trim() ?? '';
    final rawUrl = (row['download_url'] as String?)?.trim() ?? '';
    if (rawVersion.isEmpty || !UpdateService.isValidDownloadUrl(rawUrl)) {
      return null;
    }

    final rawCode = row['version_code'];
    final versionCode = rawCode is int
        ? rawCode
        : int.tryParse(rawCode?.toString() ?? '') ?? 0;

    final rawNotes = (row['release_notes'] as String?)?.trim() ?? '';
    final rowForce =
        (row['force_update'] as bool?) ?? (row['force'] as bool?) ?? false;

    return UpdateInfo(
      version: rawVersion.replaceFirst(RegExp(r'^[vV]'), ''),
      versionCode: versionCode,
      downloadUrl: rawUrl,
      releaseNotes: rawNotes,
      force: forceOverride ?? rowForce,
    );
  }
}

class UpdateService {
  UpdateService._();

  static const String _columns =
      'version, version_code, download_url, release_notes, force_update, created_at';

  /// Parses a semantic version string (with optional leading `v`), or returns
  /// `null` if malformed.
  static Version? tryParseVersion(String raw) {
    final normalized = raw.trim().replaceFirst(RegExp(r'^[vV]'), '');
    if (normalized.isEmpty) return null;
    try {
      return Version.parse(normalized);
    } catch (_) {
      return null;
    }
  }

  /// Validates that [rawUrl] is a well-formed HTTP/HTTPS URL.
  static bool isValidDownloadUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return false;
    return uri.scheme == 'https' || uri.scheme == 'http';
  }

  /// Returns `true` if a candidate release is strictly newer than the installed
  /// version/build. Prefers semver comparison (`package:version`) and falls
  /// back to `versionCode` when versions are equal or unparseable.
  static bool isNewerVersion({
    required String currentVersion,
    required int currentCode,
    required String candidateVersion,
    required int candidateCode,
  }) {
    final currentSemver = tryParseVersion(currentVersion);
    final candidateSemver = tryParseVersion(candidateVersion);

    if (currentSemver != null && candidateSemver != null) {
      if (candidateSemver > currentSemver) return true;
      if (candidateSemver < currentSemver) return false;
      return candidateCode > currentCode;
    }

    return candidateCode > currentCode;
  }

  /// Compares two candidate [UpdateInfo] records (highest version first).
  static int compareUpdates(UpdateInfo a, UpdateInfo b) {
    final va = tryParseVersion(a.version);
    final vb = tryParseVersion(b.version);
    if (va != null && vb != null) {
      final cmp = va.compareTo(vb);
      if (cmp != 0) return cmp;
    }
    return a.versionCode.compareTo(b.versionCode);
  }

  /// Resolves the latest applicable update from raw `public.app_versions` rows.
  /// If any intermediate release newer than the installed build has
  /// `force_update = true`, the resolved update is also marked mandatory.
  static UpdateInfo? resolveUpdate({
    required List<Map<String, dynamic>> rows,
    required String currentVersion,
    required int currentCode,
  }) {
    final newer = <UpdateInfo>[];
    for (final row in rows) {
      final parsed = UpdateInfo.fromRow(row);
      if (parsed == null) continue;
      if (isNewerVersion(
        currentVersion: currentVersion,
        currentCode: currentCode,
        candidateVersion: parsed.version,
        candidateCode: parsed.versionCode,
      )) {
        newer.add(parsed);
      }
    }

    if (newer.isEmpty) return null;

    UpdateInfo latest = newer.first;
    var anyForced = latest.force;
    for (final item in newer.skip(1)) {
      if (item.force) anyForced = true;
      if (compareUpdates(item, latest) > 0) {
        latest = item;
      }
    }

    if (anyForced == latest.force) return latest;
    return UpdateInfo(
      version: latest.version,
      versionCode: latest.versionCode,
      downloadUrl: latest.downloadUrl,
      releaseNotes: latest.releaseNotes,
      force: anyForced,
    );
  }

  /// Checks `public.app_versions` for a newer build for the current platform.
  /// Returns `null` cleanly when up-to-date, offline, on web, or on any error.
  static Future<UpdateInfo?> check() async {
    if (kIsWeb) return null;

    final String platform;
    if (Platform.isAndroid) {
      platform = 'android';
    } else if (Platform.isIOS) {
      platform = 'ios';
    } else {
      return null;
    }

    try {
      final pkg = await PackageInfo.fromPlatform();
      final currentVersion =
          pkg.version.trim().isNotEmpty ? pkg.version.trim() : AppConfig.appVersion;
      final currentCode = int.tryParse(pkg.buildNumber.trim()) ?? 0;

      final dynamic res = await Supabase.instance.client
          .from(AppConfig.tableAppVersions)
          .select(_columns)
          .eq('platform', platform)
          .order('version_code', ascending: false)
          .order('created_at', ascending: false)
          .limit(20);

      if (res is! List || res.isEmpty) return null;

      final rows = res
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);

      return resolveUpdate(
        rows: rows,
        currentVersion: currentVersion,
        currentCode: currentCode,
      );
    } catch (e) {
      debugPrint('UpdateService.check error: $e');
      return null;
    }
  }
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_update/in_app_update.dart';
import 'package:mezgebe_sibhat/l10n/app_localizations.dart';
import 'package:package_info_plus/package_info_plus.dart';

class AppUpdateService {
  static const _configUrl =
      'https://m21power.github.io/mezgeb-config/update.json';

  /// Reads min_version_code from GitHub Pages.
  /// Any failure returns 0, so the update is treated as optional.
  static Future<int> _fetchMinVersionCode() async {
    try {
      // The timestamp avoids stale cached responses
      final uri = Uri.parse(
        '$_configUrl?t=${DateTime.now().millisecondsSinceEpoch}',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return 0;
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      return (json['min_version_code'] as num?)?.toInt() ?? 0;
    } catch (e) {
      debugPrint('Config fetch failed: $e');
      return 0;
    }
  }

  static Future<void> check(BuildContext context) async {
    if (!Platform.isAndroid) return;

    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability != UpdateAvailability.updateAvailable) {
        return;
      }

      final minRequired = await _fetchMinVersionCode();
      final current = int.parse((await PackageInfo.fromPlatform()).buildNumber);
      final mandatory = current < minRequired;

      if (mandatory) {
        if (!info.immediateUpdateAllowed) return;
        final result = await InAppUpdate.performImmediateUpdate();
        if (result == AppUpdateResult.userDeniedUpdate) {
          SystemNavigator.pop();
        }
      } else {
        if (!info.flexibleUpdateAllowed) return;
        final result = await InAppUpdate.startFlexibleUpdate();
        if (result == AppUpdateResult.success) {
          if (!context.mounted) return;
          final l10n = AppLocalizations.of(context)!;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              duration: const Duration(days: 1),
              content: Text(l10n.updateDownloaded),
              action: SnackBarAction(
                label: l10n.restart,
                onPressed: () => InAppUpdate.completeFlexibleUpdate(),
              ),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Update check failed: $e');
    }
  }
}

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_update_service.dart';
import '../theme/app_theme.dart';

Future<void> showAppUpdateDialog({
  required BuildContext context,
  required AppUpdateManifest manifest,
  required AppUpdateService updateService,
  bool isPreview = false,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final accent = isDark ? SmartHomeColors.seedDark : SmartHomeColors.seedLight;

  await showDialog<void>(
    context: context,
    barrierDismissible: !manifest.forceUpdate || isPreview,
    builder: (ctx) {
      final textTheme = Theme.of(ctx).textTheme;
      final colorScheme = Theme.of(ctx).colorScheme;
      return AlertDialog(
        icon: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: isDark
                ? SmartHomeColors.lockedTileDarkBg
                : SmartHomeColors.lockedTileLightBg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(
            Symbols.system_update_rounded,
            size: 26,
            color: accent,
          ),
        ),
        title: Text(
          isPreview
              ? 'Update Available (Preview)'
              : 'Update v${manifest.latestVersion} Available',
          textAlign: TextAlign.center,
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'v${updateService.currentVersion} → v${manifest.latestVersion}'
                    '${manifest.releaseDate.isNotEmpty ? ' · ${manifest.releaseDate}' : ''}',
                    style: textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                "What's new",
                style: textTheme.titleSmall?.copyWith(fontSize: 13),
              ),
              const SizedBox(height: 6),
              if (manifest.changelog.isEmpty)
                Text(
                  'Performance improvements and bug fixes.',
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                )
              else
                ...manifest.changelog.map(
                  (note) => Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Icon(
                            Symbols.check_circle_rounded,
                            size: 14,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            note,
                            style: textTheme.bodySmall?.copyWith(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                'Downloads ${manifest.apkAssetName} from GitHub Releases.',
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (!manifest.forceUpdate || isPreview)
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Later'),
            ),
          FilledButton.icon(
            onPressed: () async {
              Navigator.of(ctx).pop();
              final opened = await updateService.openDownloadUrl(
                manifest.downloadUrl,
              );
              if (context.mounted && !opened) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Open ${manifest.downloadUrl} to download.'),
                  ),
                );
              }
            },
            icon: const Icon(Symbols.download_rounded, size: 18),
            label: const Text('Download APK'),
          ),
        ],
      );
    },
  );
}

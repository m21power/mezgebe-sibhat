import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:mezgebe_sibhat/features/Service/adService.dart';
import 'package:mezgebe_sibhat/l10n/app_localizations.dart';

class AdFreeCard extends StatelessWidget {
  const AdFreeCard({super.key});

  String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
  }

  Future<void> _watch(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final started = await AdService().showRewardedForAdFree();
    if (!started && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.adFreeNotReady),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.primaryColor;
    final ads = AdService();
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
      child: ValueListenableBuilder<Duration>(
        valueListenable: ads.adFreeRemaining,
        builder: (context, left, _) {
          final active = left > Duration.zero;
          final atMax =
              left >= AdService.adFreeMax - const Duration(minutes: 1);

          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: primary.withOpacity(0.10),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: primary.withOpacity(0.30)),
            ),
            child: Row(
              children: [
                Icon(
                  active ? Icons.verified_rounded : Icons.block_rounded,
                  color: primary,
                  size: 30,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        active ? l10n.adFreeActiveTitle : l10n.adFreeTitle,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        active ? _fmt(left) : l10n.adFreeSubtitle,
                        style: active
                            ? theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: primary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              )
                            : theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ValueListenableBuilder<bool>(
                  valueListenable: ads.rewardedReady,
                  builder: (context, ready, _) => FilledButton(
                    onPressed: (ready && !atMax) ? () => _watch(context) : null,
                    child: Text(
                      atMax
                          ? l10n.adFreeMax
                          : !ready
                          ? l10n.adFreeLoading
                          : (active ? l10n.adFreeMore : l10n.adFreeWatch),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

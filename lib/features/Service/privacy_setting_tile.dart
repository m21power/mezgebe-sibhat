import 'package:flutter/material.dart';
import 'package:mezgebe_sibhat/features/Service/adService.dart';

class PrivacySettingsTile extends StatefulWidget {
  const PrivacySettingsTile({super.key});

  @override
  State<PrivacySettingsTile> createState() => _PrivacySettingsTileState();
}

class _PrivacySettingsTileState extends State<PrivacySettingsTile> {
  bool _visible = false;
  bool? _consent;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ads = AdService();
    final visible = await ads.isPrivacyOptionsRequired();
    final saved = await ads.getSavedConsent();
    if (!mounted) return;
    setState(() {
      _visible = visible;
      _consent = saved;
    });
  }

  Future<void> _openDialog() async {
    await AdService().showPrivacyOptionsForm();
    await _load(); // refresh the status text after the dialog closes
    if (!mounted) return;
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final status = switch (_consent) {
      true => 'You consented to personalized ads.',
      false => 'Ads are shown, but not personalized.',
      null => 'Tap to review your choice.',
    };

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.03) : Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        leading: Icon(Icons.privacy_tip_rounded, color: theme.primaryColor),
        title: Text('Privacy settings', style: theme.textTheme.bodyLarge),
        subtitle: Text(status, style: theme.textTheme.titleMedium),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: _openDialog,
      ),
    );
  }
}

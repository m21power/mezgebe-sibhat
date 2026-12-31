import 'package:flutter/material.dart';

class ConsentDialog extends StatefulWidget {
  const ConsentDialog({super.key});

  @override
  State<ConsentDialog> createState() => _ConsentDialogState();
}

class _ConsentDialogState extends State<ConsentDialog> {
  static const String appName = 'Mezgebe Sibhat';
  static const Color _blue = Color(0xFF1A68D8);
  static const Color _iconBg = Color(0xFFC9DDF7);

  bool _learnMore = true;
  bool _manage = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? const Color(0xFF1F1F1F) : Colors.white;
    final strong = isDark ? Colors.white : Colors.black;
    final medium = isDark ? Colors.white70 : const Color(0xFF3C4043);
    final soft = isDark ? Colors.white60 : const Color(0xFF5F6368);

    return Dialog(
      backgroundColor: surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 8),
                child: _manage
                    ? _buildManage(strong, medium, soft)
                    : _buildMain(strong, medium, soft),
              ),
            ),
            const Divider(height: 1, indent: 28, endIndent: 28),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
              child: Column(
                children: [
                  _filledButton(
                    'Consent',
                    () => Navigator.of(context).pop(true),
                  ),
                  const SizedBox(height: 14),
                  _filledButton(
                    'Do not consent',
                    () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => setState(() => _manage = !_manage),
                    child: Text(
                      _manage ? 'Back' : 'Manage options',
                      style: const TextStyle(
                        color: _blue,
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filledButton(String label, VoidCallback onPressed) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: _blue,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: const StadiumBorder(),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _circleIcon(IconData icon) {
    return Container(
      width: 40,
      height: 40,
      decoration: const BoxDecoration(shape: BoxShape.circle, color: _iconBg),
      child: Icon(icon, color: _blue, size: 22),
    );
  }

  Widget _row(IconData icon, String text, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          _circleIcon(icon),
          const SizedBox(width: 20),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMain(Color strong, Color medium, Color soft) {
    final bodyStyle = TextStyle(color: soft, fontSize: 16, height: 1.45);
    return Column(
      children: [
        Text(
          'Welcome to $appName',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: soft,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 22),
        Text(
          '$appName asks for your consent to use your personal data to:',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: strong,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 18),
        _row(
          Icons.person_outline_rounded,
          'Personalised advertising and content, advertising and content '
          'measurement, audience research and services development',
          medium,
        ),
        _row(
          Icons.devices_rounded,
          'Store and/or access information on a device',
          medium,
        ),
        InkWell(
          onTap: () => setState(() => _learnMore = !_learnMore),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.grey.shade400),
                  ),
                  child: AnimatedRotation(
                    turns: _learnMore ? 0.5 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: Icon(Icons.keyboard_arrow_down_rounded, color: soft),
                  ),
                ),
                const SizedBox(width: 20),
                Text(
                  'Learn more',
                  style: TextStyle(
                    color: medium,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_learnMore) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                style: bodyStyle,
                children: const [
                  TextSpan(
                    text:
                        'Your personal data will be processed and '
                        'information from your device (cookies, unique '
                        'identifiers, and other device data) may be stored '
                        'by, accessed by and shared with ',
                  ),
                  TextSpan(
                    text: 'our ad partners',
                    style: TextStyle(color: _blue),
                  ),
                  TextSpan(text: ', or used specifically by this app.'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'You can change or withdraw your consent at any time in '
              'About > Privacy settings.',
              style: bodyStyle,
            ),
          ),
        ],
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildManage(Color strong, Color medium, Color soft) {
    final bodyStyle = TextStyle(color: soft, fontSize: 15, height: 1.45);
    Widget heading(String t) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 6),
      child: Text(
        t,
        style: TextStyle(
          color: strong,
          fontSize: 17,
          fontWeight: FontWeight.w800,
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Text(
            'Manage options',
            style: TextStyle(
              color: strong,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        heading('Purposes'),
        Text(
          '• Personalised advertising and content, advertising and content '
          'measurement, audience research and services development.\n'
          '• Store and/or access information on a device, such as unique '
          'identifiers.',
          style: bodyStyle,
        ),

        heading('If you do not consent'),
        Text(
          'You will still see ads, but they will not be personalised using '
          'your data.',
          style: bodyStyle,
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

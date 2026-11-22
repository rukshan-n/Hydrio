import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../widgets/hydrio_ui.dart';

class PrivacyAboutScreen extends StatelessWidget {
  const PrivacyAboutScreen({super.key});

  static const _points = [
    (Icons.lock, 'No sign up or account', 'Use the app without creating an account.'),
    (Icons.share, 'No data is shared', "We don't collect or share your data."),
    (Icons.badge_outlined, 'No personal data tracking', 'Everything stays on your device.'),
    (Icons.verified_user, 'Data is safe on this device', "We don't store or sync your data online."),
    (Icons.logout, 'Leave anytime, take your data', 'Clear local data anytime you choose.'),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: HydrioBackground(
        child: SafeArea(
          child: Column(
            children: [
              const HydrioHeader(title: 'Privacy & About'),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  child: Column(
                    children: [
                      SizedBox(
                        height: 170,
                        child: Center(
                          child: Container(
                            width: 150,
                            height: 150,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  Colors.white.withValues(alpha: dark ? 0.1 : 0.9),
                                  Colors.white.withValues(alpha: 0.0),
                                ],
                              ),
                            ),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Icon(Icons.shield, size: 120, color: palette.primary.withValues(alpha: 0.45)),
                                Icon(Icons.shield_outlined, size: 120, color: Colors.white.withValues(alpha: 0.8)),
                                const Icon(Icons.lock, size: 52, color: Color(0xFFD9A93A)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text.rich(
                        TextSpan(
                          children: [
                            const TextSpan(text: 'Your Privacy Comes '),
                            TextSpan(
                              text: 'First',
                              style: TextStyle(color: palette.primary),
                            ),
                          ],
                        ),
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: palette.ink,
                        ),
                      ),
                      const SizedBox(height: 18),
                      for (var i = 0; i < _points.length; i++) ...[
                        Row(
                          children: [
                            IconBadge(icon: _points[i].$1, size: 52),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                decoration: BoxDecoration(
                                  border: i == _points.length - 1
                                      ? null
                                      : Border(bottom: BorderSide(color: palette.divider)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _points[i].$2,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: palette.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _points[i].$3,
                                      style: TextStyle(fontSize: 13, color: palette.muted),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 18),
                      SoftCard(
                        radius: 20,
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.info, size: 18, color: palette.primary),
                                const SizedBox(width: 8),
                                Text(
                                  'ABOUT HYDRIO',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: palette.primary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Hydrio is a hydration tracking companion designed to help you build '
                              'healthy drinking habits. Your data is private, secure, and never leaves '
                              'your device. We believe in simplicity, transparency, and your control.',
                              style: TextStyle(fontSize: 13, height: 1.5, color: palette.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

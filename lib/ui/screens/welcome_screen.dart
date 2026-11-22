import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../widgets/hydrio_ui.dart';
import 'setup_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: HydrioBackground(
        child: Stack(
          children: [
            // Wave footer with bubbles
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 260,
              child: Stack(
                children: [
                  const Positioned.fill(
                    child: WaveStrip(color: Color(0xFF7FB2F5), height: 260),
                  ),
                  Positioned.fill(
                    child: CustomPaint(
                      painter: BubblesPainter(const [
                        (0.82, 0.12, 14),
                        (0.3, 0.2, 9),
                        (0.12, 0.45, 13),
                        (0.86, 0.5, 13),
                        (0.04, 0.6, 6),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: IntrinsicHeight(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                        child: Column(
                          children: [
                            const Spacer(flex: 2),
                            SizedBox(
                              width: 270,
                              height: 270,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Container(
                                    width: 266,
                                    height: 266,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: palette.primary.withValues(alpha: 0.12),
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 204,
                                    height: 204,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: dark ? palette.panel : Colors.white.withValues(alpha: 0.95),
                                      boxShadow: [
                                        BoxShadow(
                                          color: palette.primary.withValues(alpha: 0.18),
                                          blurRadius: 30,
                                          offset: const Offset(0, 14),
                                        ),
                                      ],
                                    ),
                                    child: const Icon(
                                      Icons.water_drop,
                                      size: 104,
                                      color: Color(0xFF7DB8F5),
                                    ),
                                  ),
                                  const Positioned(
                                    left: 16,
                                    top: 40,
                                    child: _OrbitDot(size: 15),
                                  ),
                                  const Positioned(
                                    right: 20,
                                    top: 52,
                                    child: _OrbitDot(size: 15),
                                  ),
                                  const Positioned(
                                    right: 42,
                                    bottom: 96,
                                    child: _OrbitDot(size: 6),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 56),
                            Text(
                              'Hydrio',
                              style: TextStyle(
                                fontSize: 44,
                                fontWeight: FontWeight.w800,
                                color: palette.ink.withValues(alpha: 0.78),
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Stay hydrated, everyday.',
                              style: TextStyle(
                                fontSize: 16,
                                color: palette.primary.withValues(alpha: 0.85),
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const Spacer(flex: 3),
                            GradientButton(
                              label: 'GET STARTED',
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) => const SetupScreen(step: 1),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.verified_user_outlined,
                                    size: 18, color: palette.primary),
                                const SizedBox(width: 6),
                                Text(
                                  'Private. Offline. No account needed.',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: palette.primary.withValues(alpha: 0.9),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrbitDot extends StatelessWidget {
  final double size;
  const _OrbitDot({required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF6DB3EC).withValues(alpha: 0.35),
        border: Border.all(color: const Color(0xFF3F93F7).withValues(alpha: 0.6)),
      ),
    );
  }
}

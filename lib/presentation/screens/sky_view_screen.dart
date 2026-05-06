import 'package:flutter/material.dart';

import '../../data/demo_celestial_objects.dart';
import '../../domain/entities/celestial_object.dart';
import '../models/celestial_object_ui.dart';
import 'celestial_object_detail_screen.dart';

class SkyViewScreen extends StatelessWidget {
  const SkyViewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final featured = demoCelestialObjects.first;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0A1020), Color(0xFF111827), Color(0xFF050814)],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              const Positioned.fill(child: _StarField()),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text(
                              'CELESTIAL MAP',
                              style: TextStyle(
                                letterSpacing: 2,
                                color: Color(0xFF8AA4C7),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Zenith',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.w600,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                        _CompassBadge(),
                      ],
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Point your device to the sky and explore visible objects.',
                      style: TextStyle(color: Color(0xFF8B96AA), fontSize: 15),
                    ),
                    const Spacer(),
                    Center(
                      child: GestureDetector(
                        onTap: () => _openDetail(context, featured),
                        child: Hero(
                          tag: 'featured-card',
                          child: Container(
                            width: 220,
                            height: 220,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(28),
                              border: Border.all(color: Colors.white.withOpacity(0.08)),
                              color: Colors.white.withOpacity(0.03),
                              boxShadow: [
                                BoxShadow(
                                  color: featured.accentColor.withOpacity(0.15),
                                  blurRadius: 30,
                                  spreadRadius: 4,
                                ),
                              ],
                            ),
                            child: Stack(
                              children: [
                                Positioned.fill(child: CustomPaint(painter: _ConstellationPainter(featured.accentColor))),
                                Positioned(
                                  top: 16,
                                  right: 16,
                                  child: _InfoChip(label: 'TARGET ALT', value: '42° 18\'', accent: featured.accentColor),
                                ),
                                Positioned(
                                  left: 16,
                                  bottom: 16,
                                  child: _InfoChip(label: 'MAGNITUDE', value: featured.magnitude.toStringAsFixed(2), accent: featured.accentColor),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    Center(
                      child: Column(
                        children: [
                          Text(
                            'THE GREAT BEAR',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.8),
                              fontSize: 12,
                              letterSpacing: 3,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Ursa Major',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 40,
                              fontFamily: 'serif',
                              height: 1.0,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Currently visible in the northern hemisphere at 345° NW.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white.withOpacity(0.38), fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Center(
                      child: Text(
                        'Tap the highlighted constellation to inspect it',
                        style: TextStyle(color: Colors.white.withOpacity(0.42), fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openDetail(BuildContext context, CelestialObject object) {
    Navigator.of(context).push(_route(CelestialObjectDetailScreen(object: object)));
  }
}

PageRouteBuilder<void> _route(Widget child) {
  return PageRouteBuilder(
    transitionDuration: const Duration(milliseconds: 300),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (context, animation, secondaryAnimation) => child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final tween = Tween(begin: const Offset(0, 0.08), end: Offset.zero).chain(CurveTween(curve: Curves.easeOutCubic));
      return FadeTransition(
        opacity: animation,
        child: SlideTransition(position: animation.drive(tween), child: child),
      );
    },
  );
}

class _CompassBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Colors.white.withOpacity(0.03),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: const Center(
        child: Text(
          'N',
          style: TextStyle(color: Color(0xFF90D6FF), fontWeight: FontWeight.w700, letterSpacing: 2),
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label, required this.value, required this.accent});

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF141A2C).withOpacity(0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withOpacity(0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 10, letterSpacing: 1.5, color: Color(0xFF6FA1C3))),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _StarField extends StatelessWidget {
  const _StarField();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _StarFieldPainter(),
    );
  }
}

class _StarFieldPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withOpacity(0.7);
    final glow = Paint()..color = const Color(0xFF7BD7FF).withOpacity(0.45);
    final stars = <Offset>[
      Offset(size.width * 0.1, size.height * 0.2),
      Offset(size.width * 0.26, size.height * 0.42),
      Offset(size.width * 0.5, size.height * 0.3),
      Offset(size.width * 0.72, size.height * 0.16),
      Offset(size.width * 0.83, size.height * 0.52),
      Offset(size.width * 0.62, size.height * 0.76),
      Offset(size.width * 0.2, size.height * 0.82),
    ];

    for (final star in stars) {
      canvas.drawCircle(star, 1.4, glow);
      canvas.drawCircle(star, 0.8, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ConstellationPainter extends CustomPainter {
  _ConstellationPainter(this.accent);

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final starPaint = Paint()..color = Colors.white;
    final accentPaint = Paint()..color = accent;
    final linePaint = Paint()
      ..color = accent.withOpacity(0.25)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    final points = <Offset>[
      Offset(size.width * 0.32, size.height * 0.34),
      Offset(size.width * 0.44, size.height * 0.56),
      Offset(size.width * 0.6, size.height * 0.5),
      Offset(size.width * 0.24, size.height * 0.64),
      Offset(size.width * 0.5, size.height * 0.76),
    ];

    canvas.drawPath(
      Path()
        ..moveTo(points[0].dx, points[0].dy)
        ..lineTo(points[1].dx, points[1].dy)
        ..lineTo(points[2].dx, points[2].dy)
        ..lineTo(points[4].dx, points[4].dy)
        ..moveTo(points[0].dx, points[0].dy)
        ..lineTo(points[3].dx, points[3].dy)
        ..lineTo(points[4].dx, points[4].dy),
      linePaint,
    );

    for (var index = 0; index < points.length; index++) {
      final star = points[index];
      final radius = index == 2 ? 2.8 : 2.0;
      canvas.drawCircle(star, radius + 2.5, accentPaint..color = accent.withOpacity(0.16));
      canvas.drawCircle(star, radius, starPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}


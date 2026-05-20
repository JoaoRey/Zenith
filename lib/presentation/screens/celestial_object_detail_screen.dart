import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/celestial_object.dart';
import '../models/celestial_object_ui.dart';
import '../providers/favorites_provider.dart';

class CelestialObjectDetailScreen extends ConsumerWidget {
  const CelestialObjectDetailScreen({super.key, required this.object});

  final CelestialObject object;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoritesState = ref.watch(favoritesControllerProvider);
    final isFavorite = favoritesState.value?.any((item) => item.id == object.id) ?? false;
    final isBusy = favoritesState.isLoading;

    return Scaffold(
      backgroundColor: const Color(0xFF090D18),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Expanded(
                flex: 4,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Hero(
                        tag: 'featured-card',
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF111521),
                            borderRadius: BorderRadius.circular(28),
                          ),
                          child: Stack(
                            children: [
                              Positioned.fill(child: CustomPaint(painter: _DetailSkyPainter(object.accentColor))),
                              Padding(
                                padding: const EdgeInsets.all(18),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Zenith',
                                      style: TextStyle(color: Colors.white, fontStyle: FontStyle.italic, fontSize: 26),
                                    ),
                                    InkWell(
                                      onTap: () => Navigator.of(context).pop(),
                                      borderRadius: BorderRadius.circular(20),
                                      child: Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.08),
                                          borderRadius: BorderRadius.circular(14),
                                        ),
                                        child: const Icon(Icons.close, color: Colors.white),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 70),
                        child: _ConstellationSketch(accentColor: object.accentColor),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 0),
              Expanded(
                flex: 6,
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFF202433),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withOpacity(0.35), blurRadius: 28, offset: const Offset(0, -8)),
                    ],
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 46,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          'WINTER CONSTELLATION',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.55),
                            letterSpacing: 2.5,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          object.name,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 42,
                            fontFamily: 'serif',
                            height: 1.0,
                          ),
                        ),
                        const SizedBox(height: 22),
                        const Text(
                          'THE STELLAR CORE',
                          style: TextStyle(
                            color: Color(0xFF7FA7C9),
                            letterSpacing: 2,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _StarRow(
                          name: object.name == 'Orion' ? 'Betelgeuse' : 'Alpha Core',
                          designation: object.name == 'Orion' ? 'Alpha Orionis' : object.categoryLabel,
                          value: object.magnitude.toStringAsFixed(2),
                          accentColor: object.accentColor,
                        ),
                        const SizedBox(height: 10),
                        _StarRow(
                          name: object.name == 'Orion' ? 'Rigel' : 'Primary Node',
                          designation: object.name == 'Orion' ? 'Beta Orionis' : object.categoryLabel,
                          value: '0.18',
                          accentColor: object.accentColor,
                        ),
                        const SizedBox(height: 10),
                        _StarRow(
                          name: object.name == 'Orion' ? 'Bellatrix' : 'Secondary Node',
                          designation: object.name == 'Orion' ? 'Gamma Orionis' : object.categoryLabel,
                          value: '1.64',
                          accentColor: object.accentColor,
                        ),
                        const SizedBox(height: 18),
                        Text(
                          object.shortDescription,
                          style: TextStyle(color: Colors.white.withOpacity(0.62), height: 1.5, fontSize: 15),
                        ),
                        const SizedBox(height: 18),
                        ElevatedButton.icon(
                          onPressed: isBusy
                              ? null
                              : () async {
                                  try {
                                    await ref
                                        .read(favoritesControllerProvider.notifier)
                                        .toggleFavorite(object);
                                  } catch (_) {
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Unable to update favorites right now.')),
                                    );
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: object.accentColor,
                            foregroundColor: const Color(0xFF071018),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                          icon: Icon(isFavorite ? Icons.favorite : Icons.favorite_border),
                          label: Text(isFavorite ? 'Remove from favorites' : 'Add to favorites'),
                        ),
                      ],
                    ),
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

class _DetailSkyPainter extends CustomPainter {
  _DetailSkyPainter(this.accentColor);

  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final dimPaint = Paint()
      ..color = Colors.white.withOpacity(0.16)
      ..strokeWidth = 1;
    final starPaint = Paint()..color = Colors.white;
    final accentPaint = Paint()..color = accentColor;

    final points = <Offset>[
      Offset(size.width * 0.46, size.height * 0.22),
      Offset(size.width * 0.54, size.height * 0.32),
      Offset(size.width * 0.41, size.height * 0.36),
      Offset(size.width * 0.49, size.height * 0.40),
      Offset(size.width * 0.56, size.height * 0.47),
    ];

    canvas.drawLine(points[0], points[1], dimPaint);
    canvas.drawLine(points[0], points[2], dimPaint);
    canvas.drawLine(points[2], points[3], dimPaint);
    canvas.drawLine(points[1], points[4], dimPaint);

    for (var index = 0; index < points.length; index++) {
      final point = points[index];
      canvas.drawCircle(point, index == 4 ? 2.2 : 1.5, index == 4 ? accentPaint : starPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ConstellationSketch extends StatelessWidget {
  const _ConstellationSketch({required this.accentColor});

  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 140,
      height: 140,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.transparent,
        boxShadow: [BoxShadow(color: accentColor.withOpacity(0.08), blurRadius: 28)],
      ),
      child: CustomPaint(painter: _ConstellationMarkerPainter(accentColor)),
    );
  }
}

class _ConstellationMarkerPainter extends CustomPainter {
  _ConstellationMarkerPainter(this.accentColor);

  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final lines = Paint()
      ..color = accentColor.withOpacity(0.28)
      ..strokeWidth = 1.2;
    final stars = Paint()..color = Colors.white;
    final accent = Paint()..color = accentColor;

    final points = <Offset>[
      Offset(size.width * 0.38, size.height * 0.28),
      Offset(size.width * 0.55, size.height * 0.40),
      Offset(size.width * 0.47, size.height * 0.53),
      Offset(size.width * 0.66, size.height * 0.58),
      Offset(size.width * 0.58, size.height * 0.72),
    ];

    canvas.drawLine(points[0], points[1], lines);
    canvas.drawLine(points[1], points[2], lines);
    canvas.drawLine(points[2], points[3], lines);
    canvas.drawLine(points[3], points[4], lines);

    for (var index = 0; index < points.length; index++) {
      final point = points[index];
      canvas.drawCircle(point, index == 4 ? 2.6 : 1.7, index == 4 ? accent : stars);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _StarRow extends StatelessWidget {
  const _StarRow({required this.name, required this.designation, required this.value, required this.accentColor});

  final String name;
  final String designation;
  final String value;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.12),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.star, color: accentColor, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(designation, style: TextStyle(color: Colors.white.withOpacity(0.46), fontSize: 12, letterSpacing: 1.0)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('$value mag', style: TextStyle(color: accentColor, fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('LUMINOSITY', style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 11, letterSpacing: 1.2)),
            ],
          ),
        ],
      ),
    );
  }
}

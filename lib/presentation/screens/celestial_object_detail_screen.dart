import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../widgets/zenith_snackbar.dart';
import '../../domain/entities/celestial_object.dart';
import '../../domain/entities/enums.dart';
import '../models/celestial_object_ui.dart';
import '../providers/favorites_provider.dart';
import '../providers/wikipedia_provider.dart';

class CelestialObjectDetailScreen extends ConsumerWidget {
  const CelestialObjectDetailScreen({super.key, required this.object, this.onSelectObject});

  final CelestialObject object;
  final ValueChanged<CelestialObject>? onSelectObject;

  ({String primary, String? fallback}) _buildWikiQuery(CelestialObject object) {
    if (object.type == ObjectType.constellation) {
      return (primary: '${object.name} (constellation)', fallback: object.name);
    }
    if (object.type == ObjectType.planet && object.name.toLowerCase() != 'earth') {
      return (primary: '${object.name} (planet)', fallback: object.name);
    }
    final designation = object.designation?.trim();
    if (designation != null && designation.isNotEmpty) {
      return (primary: designation, fallback: object.name);
    }
    return (primary: object.name, fallback: null);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoritesState = ref.watch(favoritesControllerProvider);
    final isFavorite = favoritesState.value?.any((item) => item.id == object.id) ?? false;
    final isBusy = favoritesState.isLoading;
    final wikiQuery = _buildWikiQuery(object);

    return Scaffold(
      backgroundColor: const Color(0xFF090D18),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Expanded(
                flex: 3,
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

                              Padding(
                                padding: const EdgeInsets.all(18),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Zenith',
                                      style: TextStyle(color: Colors.white, fontStyle: FontStyle.italic, fontSize: 26),
                                    ),
                                    Row(
                                      children: [
                                          InkWell(
                                            onTap: isBusy
                                                ? null
                                                : () async {
                                                    try {
                                                      await ref
                                                          .read(favoritesControllerProvider.notifier)
                                                          .toggleFavorite(object);
                                                    } catch (_) {
                                                      if (!context.mounted) return;
                                                      showZenithSnackBar(context, 'Unable to update favorites right now.', type: SnackBarType.error);
                                                    }
                                                  },
                                            borderRadius: BorderRadius.circular(20),
                                            child: Container(
                                              width: 40,
                                              height: 40,
                                              decoration: BoxDecoration(
                                                color: Colors.white.withValues(alpha: 0.08),
                                                borderRadius: BorderRadius.circular(14),
                                              ),
                                              child: Icon(
                                                isFavorite ? Icons.favorite : Icons.favorite_border,
                                                color: isFavorite ? Colors.red : Colors.white,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                        InkWell(
                                          onTap: () => Navigator.of(context).pop(),
                                          borderRadius: BorderRadius.circular(20),
                                          child: Container(
                                            width: 40,
                                            height: 40,
                                            decoration: BoxDecoration(
                                              color: Colors.white.withValues(alpha: 0.08),
                                              borderRadius: BorderRadius.circular(14),
                                            ),
                                            child: const Icon(Icons.close, color: Colors.white),
                                          ),
                                        ),
                                      ],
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
                          child: Consumer(
                            builder: (context, ref, child) {
                              final wikiAsync = ref.watch(wikipediaSummaryProvider(wikiQuery));
                              
                              final fallback = _AstrophysicalVisualizer(object: object);
                              
                              return AnimatedSwitcher(
                                duration: const Duration(milliseconds: 500),
                                child: wikiAsync.maybeWhen(
                                  data: (wikiData) {
                                    final imagePath = wikiData?.imagePath;
                                    final imageUrl = wikiData?.imageUrl;
                                    ImageProvider? imageProvider;
                                    if (imagePath != null) {
                                      imageProvider = FileImage(File(imagePath));
                                    } else if (imageUrl != null) {
                                      imageProvider = NetworkImage(imageUrl);
                                    }

                                    if (imageProvider != null) {
                                      return Container(
                                        key: const ValueKey('wiki_image'),
                                        width: 140,
                                        height: 140,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withValues(alpha: 0.5),
                                              blurRadius: 20,
                                              spreadRadius: 2,
                                            ),
                                          ],
                                        ),
                                        child: ClipOval(
                                          child: Image(
                                            image: imageProvider,
                                            fit: BoxFit.cover,
                                            errorBuilder: (context, error, stackTrace) => fallback,
                                          ),
                                        ),
                                      );
                                    }
                                    return SizedBox(key: const ValueKey('fallback'), child: fallback);
                                  },
                                  orElse: () => SizedBox(key: const ValueKey('fallback'), child: fallback),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 0),
              Expanded(
                flex: 7,
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFF202433),
                    borderRadius: BorderRadius.circular(34),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 28, offset: const Offset(0, -8)),
                    ],
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: constraints.maxHeight - 42), // 18 top padding + 24 bottom padding
                          child: IntrinsicHeight(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [

                        Text(
                          object.headline,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.55),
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
                            height: 1.0,
                          ),
                        ),
                        if (object.designation != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            object.designation!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.5),
                              fontSize: 14,
                              letterSpacing: 2.0,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 22),
                        Text(
                          '${object.categoryLabel.toUpperCase()} DATA',
                          style: TextStyle(
                            color: object.accentColor,
                            letterSpacing: 2,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (object.type != ObjectType.constellation) ...[
                          _InfoRow(
                            title: 'APPARENT MAGNITUDE',
                            value: object.magnitude.toStringAsFixed(2),
                            subtitle: 'MAGNITUDE',
                            accentColor: object.accentColor,
                            icon: Icons.brightness_high,
                          ),
                          const SizedBox(height: 10),
                          _InfoRow(
                            title: 'DISTANCE',
                            value: object.formattedDistance,
                            subtitle: object.distanceUnitLabel,
                            accentColor: object.accentColor,
                            icon: Icons.straighten,
                          ),
                          const SizedBox(height: 10),
                          _InfoRow(
                            title: 'SPECTRAL TYPE',
                            value: object.spectralType ?? 'N/A',
                            subtitle: 'CLASSIFICATION',
                            accentColor: object.accentColor,
                            icon: Icons.waves,
                          ),
                        ],
                        const SizedBox(height: 18),
                        Consumer(
                          builder: (context, ref, child) {
                            final wikiAsync = ref.watch(wikipediaSummaryProvider(wikiQuery));
                            
                            return AnimatedSwitcher(
                              duration: const Duration(milliseconds: 300),
                              child: wikiAsync.maybeWhen(
                                data: (wikiData) {
                                  final summary = wikiData?.summary ?? object.shortDescription;
                                  return Text(
                                    summary,
                                    key: ValueKey(summary),
                                    style: TextStyle(color: Colors.white.withValues(alpha: 0.62), height: 1.5, fontSize: 15),
                                  );
                                },
                                orElse: () => Text(
                                  object.shortDescription,
                                  key: ValueKey(object.shortDescription),
                                  style: TextStyle(color: Colors.white.withValues(alpha: 0.62), height: 1.5, fontSize: 15),
                                ),
                              ),
                            );
                          },
                        ),
                        const Expanded(child: SizedBox(height: 18)),
                        ElevatedButton.icon(
                          onPressed: () {
                            if (onSelectObject != null) {
                              onSelectObject!(object);
                            }
                            Navigator.of(context).pop();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: object.accentColor,
                            foregroundColor: const Color(0xFF071018),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            elevation: onSelectObject != null ? 2 : 0,
                          ),
                          icon: Icon(onSelectObject != null ? Icons.my_location : Icons.expand_more),
                          label: Text(onSelectObject != null ? 'Locate in Sky' : 'Return to Sky'),
                        ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }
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



class _AstrophysicalVisualizer extends StatelessWidget {
  const _AstrophysicalVisualizer({required this.object});

  final CelestialObject object;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 140,
      height: 140,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.transparent,
      ),
      child: CustomPaint(painter: _AstrophysicalOrbPainter(object)),
    );
  }
}

class _AstrophysicalOrbPainter extends CustomPainter {
  _AstrophysicalOrbPainter(this.object);

  final CelestialObject object;

  Color _getAstrophysicalColor() {
    if (object.categoryLabel != 'Star') {
      return object.accentColor;
    }
    
    final ci = object.colorIndex ?? 0.0;
    if (ci < 0.0) {
      return const Color(0xFF80C0FF); // Stronger Light Blue
    } else if (ci < 0.3) {
      return Colors.white; // Pure White
    } else if (ci < 0.9) {
      return const Color(0xFFFFD54F); // Warm Golden Yellow
    } else if (ci < 1.4) {
      return const Color(0xFFFF8A65); // Deep Orange
    } else {
      return const Color(0xFFE57373); // Red
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseColor = _getAstrophysicalColor();
    final isStar = object.categoryLabel == 'Star';
    
    final mag = object.magnitude;
    double brightnessScale = (8.0 - mag).clamp(1.0, 10.0) / 4.0;
    
    final baseRadius = isStar ? 8.0 * brightnessScale : 18.0;

    if (isStar) {
      // Layer 1: Outer faint glow
      final glow1 = Paint()
        ..color = baseColor.withValues(alpha: 0.1)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24.0);
      canvas.drawCircle(center, baseRadius * 4.0, glow1);

      // Layer 2: Inner corona
      final glow2 = Paint()
        ..color = baseColor.withValues(alpha: 0.3)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12.0);
      canvas.drawCircle(center, baseRadius * 2.5, glow2);

      // Layer 3: Main body
      final body = Paint()
        ..color = baseColor.withValues(alpha: 0.8)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0);
      canvas.drawCircle(center, baseRadius, body);

      // Layer 4: Core (hotter center)
      final coreColor = Color.lerp(Colors.white, baseColor, 0.4)!;
      final core = Paint()..color = coreColor;
      canvas.drawCircle(center, baseRadius * 0.4, core);
    } else {
      // Draw solid planetary body
      final planetBody = Paint()..color = baseColor;
      canvas.drawCircle(center, baseRadius, planetBody);

      // Draw a subtle 3D shadow over the planet
      final rect = Rect.fromCircle(center: center, radius: baseRadius);
      final shadowPaint = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.transparent, Colors.black87],
          stops: [0.4, 1.0],
        ).createShader(rect);
      canvas.drawCircle(center, baseRadius, shadowPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _AstrophysicalOrbPainter oldDelegate) {
    return oldDelegate.object != object;
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.accentColor,
    required this.icon,
  });

  final String title;
  final String value;
  final String subtitle;
  final Color accentColor;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: accentColor, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(title, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(value, style: TextStyle(color: accentColor, fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 11, letterSpacing: 1.2)),
            ],
          ),
        ],
      ),
    );
  }
}

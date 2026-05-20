import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/celestial_object.dart';
import '../../domain/entities/device_orientation.dart';
import '../../domain/entities/enums.dart';
import '../models/celestial_object_ui.dart';
import '../providers/sky_view_controller.dart';
import 'celestial_object_detail_screen.dart';

class SkyViewScreen extends ConsumerStatefulWidget {
  const SkyViewScreen({super.key, this.initialSelection});

  final CelestialObject? initialSelection;

  @override
  ConsumerState<SkyViewScreen> createState() => _SkyViewScreenState();
}

class _SkyViewScreenState extends ConsumerState<SkyViewScreen> {
  CelestialObject? _selectedObject;
  Offset _cameraOffset = Offset.zero;
  final double _zoomLevel = 1.0;
  DeviceOrientation? _referenceOrientation;
  bool _hasScheduledInitialReference = false;

  @override
  void initState() {
    super.initState();
    _selectedObject = widget.initialSelection;
  }

  @override
  Widget build(BuildContext context) {
    final skyState = ref.watch(skyViewControllerProvider);
    final deviceOrientation = skyState.deviceOrientation;

    if (!_hasScheduledInitialReference && _referenceOrientation == null && deviceOrientation != null) {
      _hasScheduledInitialReference = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _referenceOrientation != null || skyState.deviceOrientation == null) {
          return;
        }
        setState(() {
          _referenceOrientation = skyState.deviceOrientation;
        });
      });
    }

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
          child: skyState.isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                )
              : Stack(
                  children: [
                    Positioned.fill(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final paintSize = Size(constraints.maxWidth, constraints.maxHeight);
                          return GestureDetector(
                            onPanUpdate: (details) {
                              setState(() {
                                _cameraOffset += details.delta;
                                // Deselect object when panning
                                if (_selectedObject != null) {
                                  _selectedObject = null;
                                }
                              });
                            },
                            onTapUp: (details) {
                              _handleSkyTap(
                                context,
                                skyState.skyObjects,
                                details.localPosition,
                                paintSize,
                                deviceOrientation,
                              );
                            },
                            child: CustomPaint(
                              painter: _InteractiveSkyPainter(
                                objects: skyState.skyObjects,
                                cameraOffset: _cameraOffset,
                                zoomLevel: _zoomLevel,
                                selectedObject: _selectedObject,
                                deviceOrientation: deviceOrientation,
                                referenceOrientation: _referenceOrientation,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    Positioned(
                      top: 16,
                      right: 20,
                      child: _CompassBadge(),
                    ),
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
                                children: [
                                  const Text(
                                    'CELESTIAL MAP',
                                    style: TextStyle(
                                      letterSpacing: 2,
                                      color: Color(0xFF8AA4C7),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      const Text(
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
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          const Text(
                            'Point your device to the sky and explore visible objects.',
                            style: TextStyle(color: Color(0xFF8B96AA), fontSize: 15),
                          ),
                          const Spacer(),
                          if (_selectedObject != null)
                            Center(
                              child: GestureDetector(
                                onTap: () => _openDetail(context, _selectedObject!),
                                child: Hero(
                                  tag: 'featured-object-${_selectedObject!.id}',
                                  child: Container(
                                    width: 220,
                                    height: 220,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(28),
                                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                                      color: Colors.white.withOpacity(0.03),
                                      boxShadow: [
                                        BoxShadow(
                                          color: _selectedObject!.accentColor.withOpacity(0.15),
                                          blurRadius: 30,
                                          spreadRadius: 4,
                                        ),
                                      ],
                                    ),
                                    child: Stack(
                                      children: [
                                        Positioned.fill(
                                          child: CustomPaint(
                                            painter: _ObjectOrbPainter(
                                              _selectedObject!.accentColor,
                                              _selectedObject!,
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          top: 16,
                                          left: 16,
                                          child: _InfoChip(
                                            label: 'RIGHT ASC.',
                                            value: '${_selectedObject!.rightAscension.toStringAsFixed(1)}°',
                                            accent: _selectedObject!.accentColor,
                                          ),
                                        ),
                                        Positioned(
                                          right: 16,
                                          bottom: 16,
                                          child: _InfoChip(
                                            label: 'MAGNITUDE',
                                            value: _selectedObject!.magnitude.toStringAsFixed(2),
                                            accent: _selectedObject!.accentColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          const SizedBox(height: 20),
                          if (_selectedObject != null)
                            Center(
                              child: Column(
                                children: [
                                  Text(
                                    _selectedObject!.headline,
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.6),
                                      fontSize: 13,
                                      letterSpacing: 2.5,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _selectedObject!.name,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 34,
                                      fontFamily: 'serif',
                                      height: 1.1,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 16),
                                    child: Text(
                                      _selectedObject!.shortDescription,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 13, height: 1.4),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 20),
                          if (skyState.isUsingFallbackLocation && _selectedObject == null)
                            Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0F172A).withOpacity(0.92),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: const Color(0xFF7BD7FF).withOpacity(0.28)),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF7BD7FF).withOpacity(0.12),
                                      blurRadius: 20,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: const [
                                        Icon(Icons.location_off, color: Color(0xFF7BD7FF), size: 18),
                                        SizedBox(width: 8),
                                        Text(
                                          'GPS inactive',
                                          style: TextStyle(
                                            color: Color(0xFFE6F1FF),
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: 0.2,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    const Text(
                                      'Viewing sky from FEUP default location.\nEnable GPS for accuracy.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Color(0xFFBFD3EE),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    if (skyState.locationStatusMessage != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          skyState.locationStatusMessage!,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: Color(0xFF8AA4C7),
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    const SizedBox(height: 6),
                                    if (skyState.canOpenLocationSettings)
                                      TextButton.icon(
                                        onPressed: () => ref
                                            .read(skyViewControllerProvider.notifier)
                                            .openLocationSettings(),
                                        icon: const Icon(Icons.settings, size: 16),
                                        label: const Text('Open Settings'),
                                        style: TextButton.styleFrom(
                                          foregroundColor: const Color(0xFF7BD7FF),
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          visualDensity: VisualDensity.compact,
                                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        ),
                                      ),
                                  ],
                                ),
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

  void _handleSkyTap(
    BuildContext context,
    List<CelestialObject> objects,
    Offset tapPosition,
    Size paintSize,
    DeviceOrientation? deviceOrientation,
  ) {
    final screenSize = paintSize;
    CelestialObject? tappedObject;
    double closestDistance = double.infinity;

    for (final obj in objects) {
      final screenPos = _raDecToScreen(
        obj.rightAscension,
        obj.declination,
        screenSize,
        deviceOrientation: deviceOrientation,
      );
      final distance = (screenPos - tapPosition).distance;
      
      // Calculate visual radius based on magnitude
      final brightness = 5.0 - (obj.magnitude * 0.8).clamp(0, 4.5);
      final visualRadius = brightness.clamp(2.0, 8.0);
      
      // Tap must be within the visual circle with small 1.2x buffer for precision
      final tapThreshold = visualRadius * 1.2;

      if (distance <= tapThreshold && distance < closestDistance) {
        closestDistance = distance;
        tappedObject = obj;
      }
    }

    if (tappedObject != null) {
      setState(() {
        _selectedObject = tappedObject;
      });
    } else {
      // Deselect object if tapping on empty space
      if (_selectedObject != null) {
        setState(() {
          _selectedObject = null;
        });
      }
    }
  }

  Offset _raDecToScreen(
    double ra,
    double dec,
    Size screenSize, {
    DeviceOrientation? deviceOrientation,
  }) {
    // Simple equirectangular projection.
    // RA: 0-360 degrees → horizontal (0 to width)
    // Dec: -90 to 90 degrees → vertical (0 to height)
    final base = Offset(
      (ra / 360.0) * screenSize.width + _cameraOffset.dx,
      ((90.0 - dec) / 180.0) * screenSize.height + _cameraOffset.dy,
    );

    return _applyMotionTransform(
      base,
      screenSize,
      deviceOrientation,
      _referenceOrientation,
    );
  }

  Offset _applyMotionTransform(
    Offset point,
    Size screenSize,
    DeviceOrientation? current,
    DeviceOrientation? reference,
  ) {
    if (current == null || reference == null) {
      return point;
    }

    final yawDelta = _normalizeAngleDelta(current.yaw - reference.yaw);
    final pitchDelta = current.pitch - reference.pitch;
    final rollDelta = _normalizeAngleDelta(current.roll - reference.roll);

    final translated = point + Offset(
      -(yawDelta / 180.0) * screenSize.width * 0.35,
      -(pitchDelta / 90.0) * screenSize.height * 0.25,
    );

    return _rotateAroundCenter(
      translated,
      screenSize,
      rollDelta * math.pi / 180.0 * 0.18,
    );
  }

  Offset _rotateAroundCenter(Offset point, Size screenSize, double angleRadians) {
    if (angleRadians == 0.0) {
      return point;
    }

    final center = Offset(screenSize.width / 2, screenSize.height / 2);
    final vector = point - center;
    final cosAngle = math.cos(angleRadians);
    final sinAngle = math.sin(angleRadians);

    final rotated = Offset(
      (vector.dx * cosAngle) - (vector.dy * sinAngle),
      (vector.dx * sinAngle) + (vector.dy * cosAngle),
    );

    return center + rotated;
  }

  double _normalizeAngleDelta(double value) {
    var normalized = value % 360.0;
    if (normalized > 180.0) {
      normalized -= 360.0;
    } else if (normalized < -180.0) {
      normalized += 360.0;
    }
    return normalized;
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
        color: Colors.white.withOpacity(0.05),
        border: Border.all(color: Colors.white.withOpacity(0.12)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF90D6FF).withOpacity(0.15),
            blurRadius: 12,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Text(
              'N',
              style: TextStyle(
                color: Color(0xFF90D6FF),
                fontWeight: FontWeight.w700,
                letterSpacing: 2,
                fontSize: 18,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'TAP',
              style: TextStyle(
                color: Color(0xFF90D6FF),
                fontSize: 8,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.5,
              ),
            ),
          ],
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

class _ObjectOrbPainter extends CustomPainter {
  _ObjectOrbPainter(this.accent, this.object);

  final Color accent;
  final CelestialObject object;

  @override
  void paint(Canvas canvas, Size size) {
    final starPaint = Paint()..color = Colors.white;
    final accentPaint = Paint()..color = accent;
    final linePaint = Paint()
      ..color = accent.withOpacity(0.25)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    final seed = object.rightAscension + object.declination;
    final points = <Offset>[
      Offset(size.width * (0.22 + ((seed % 13) * 0.01)), size.height * 0.28),
      Offset(size.width * 0.42, size.height * (0.35 + ((seed % 7) * 0.01))),
      Offset(size.width * 0.62, size.height * 0.5),
      Offset(size.width * 0.3, size.height * 0.66),
      Offset(size.width * 0.56, size.height * 0.76),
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
      final point = points[index];
      final radius = index == 2 ? 3.0 : 2.0;
      canvas.drawCircle(point, radius + 2.5, accentPaint..color = accent.withOpacity(0.16));
      canvas.drawCircle(point, radius, starPaint);
    }

    final center = Offset(size.width * 0.5, size.height * 0.5);
    canvas.drawCircle(center, 24, Paint()..color = accent.withOpacity(0.08));
    canvas.drawCircle(center, 11, Paint()..color = accent.withOpacity(0.85));
    canvas.drawCircle(center, 4, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _ObjectOrbPainter oldDelegate) => oldDelegate.object != object || oldDelegate.accent != accent;
}

class _InteractiveSkyPainter extends CustomPainter {
  _InteractiveSkyPainter({
    required this.objects,
    required this.cameraOffset,
    required this.zoomLevel,
    required this.selectedObject,
    required this.deviceOrientation,
    required this.referenceOrientation,
  });

  final List<CelestialObject> objects;
  final Offset cameraOffset;
  final double zoomLevel;
  final CelestialObject? selectedObject;
  final DeviceOrientation? deviceOrientation;
  final DeviceOrientation? referenceOrientation;

  @override
  void paint(Canvas canvas, Size size) {
    // Draw each celestial object as an interactive marker
    for (final obj in objects) {
      final screenPos = _raDecToScreen(obj.rightAscension, obj.declination, size);
      
      // Don't render if off-screen (with some margin)
      if (screenPos.dx < -100 || screenPos.dx > size.width + 100 ||
          screenPos.dy < -100 || screenPos.dy > size.height + 100) {
        continue;
      }

      final isSelected = selectedObject?.id == obj.id;
      final brightness = 5.0 - (obj.magnitude * 0.8).clamp(0, 4.5);
      final radius = isSelected ? 12.0 : brightness.clamp(2.0, 8.0);
      
      // Determine color by object type
      final objectColor = _getColorForType(obj.type);
      
      // Glow effect
      final glowPaint = Paint()
        ..color = objectColor.withOpacity(isSelected ? 0.6 : 0.2)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
      canvas.drawCircle(screenPos, radius * 1.8, glowPaint);

      // Main point
      final mainPaint = Paint()
        ..color = objectColor
        ..isAntiAlias = true;
      canvas.drawCircle(screenPos, radius, mainPaint);

      // Selection ring
      if (isSelected) {
        final selectionPaint = Paint()
          ..color = objectColor.withOpacity(0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
        canvas.drawCircle(screenPos, radius + 8, selectionPaint);
      }
    }
  }

  Color _getColorForType(ObjectType type) {
    return switch (type) {
      ObjectType.star => const Color(0xFFFFD700), // Yellow
      ObjectType.planet => const Color(0xFFFF4444), // Red
      ObjectType.satellite => Colors.white,
      ObjectType.constellation => const Color(0xFF8AA4C7), // Cyan-blue
    };
  }

  Offset _raDecToScreen(double ra, double dec, Size screenSize) {
    // Simple equirectangular projection
    final base = Offset(
      (ra / 360.0) * screenSize.width + cameraOffset.dx,
      ((90.0 - dec) / 180.0) * screenSize.height + cameraOffset.dy,
    );

    return _applyMotionTransform(base, screenSize);
  }

  Offset _applyMotionTransform(Offset point, Size screenSize) {
    if (deviceOrientation == null || referenceOrientation == null) {
      return point;
    }

    final yawDelta = _normalizeAngleDelta(deviceOrientation!.yaw - referenceOrientation!.yaw);
    final pitchDelta = deviceOrientation!.pitch - referenceOrientation!.pitch;
    final rollDelta = _normalizeAngleDelta(deviceOrientation!.roll - referenceOrientation!.roll);

    final translated = point + Offset(
      -(yawDelta / 180.0) * screenSize.width * 0.35,
      -(pitchDelta / 90.0) * screenSize.height * 0.25,
    );

    return _rotateAroundCenter(translated, screenSize, rollDelta * math.pi / 180.0 * 0.18);
  }

  Offset _rotateAroundCenter(Offset point, Size screenSize, double angleRadians) {
    if (angleRadians == 0.0) {
      return point;
    }

    final center = Offset(screenSize.width / 2, screenSize.height / 2);
    final vector = point - center;
    final cosAngle = math.cos(angleRadians);
    final sinAngle = math.sin(angleRadians);

    return center + Offset(
      (vector.dx * cosAngle) - (vector.dy * sinAngle),
      (vector.dx * sinAngle) + (vector.dy * cosAngle),
    );
  }

  double _normalizeAngleDelta(double value) {
    var normalized = value % 360.0;
    if (normalized > 180.0) {
      normalized -= 360.0;
    } else if (normalized < -180.0) {
      normalized += 360.0;
    }
    return normalized;
  }

  @override
  bool shouldRepaint(covariant _InteractiveSkyPainter oldDelegate) =>
      oldDelegate.cameraOffset != cameraOffset ||
      oldDelegate.selectedObject != selectedObject ||
      oldDelegate.objects.length != objects.length ||
      oldDelegate.deviceOrientation != deviceOrientation ||
      oldDelegate.referenceOrientation != referenceOrientation;
}

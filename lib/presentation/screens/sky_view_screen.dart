import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../../data/repositories/astronomy_repository_impl.dart';
import '../../data/services/location_service_impl.dart';
import '../../domain/entities/celestial_object.dart';
import '../../domain/entities/device_location.dart';
import '../../domain/entities/enums.dart';
import '../../domain/repositories/i_astronomy_repository.dart';
import '../../domain/services/i_location_service.dart';
import '../models/celestial_object_ui.dart';
import 'celestial_object_detail_screen.dart';

class SkyViewScreen extends StatefulWidget {
  const SkyViewScreen({super.key});

  @override
  State<SkyViewScreen> createState() => _SkyViewScreenState();
}

class _SkyViewScreenState extends State<SkyViewScreen> {
  late final http.Client _httpClient;
  late final ILocationService _locationService;
  late final IAstronomyRepository _astronomyRepository;

  static const DeviceLocation _fallbackLocation = DeviceLocation(
    latitude: 41.1784,
    longitude: -8.5980,
  );

  List<CelestialObject> _skyObjects = const <CelestialObject>[];
  bool _isLoading = true;
  bool _isUsingFallbackLocation = false;
  String? _locationStatusMessage;
  bool _canOpenLocationSettings = false;

  CelestialObject? _selectedObject;
  Offset _cameraOffset = Offset.zero;
  final double _zoomLevel = 1.0;

  @override
  void initState() {
    super.initState();
    _httpClient = http.Client();
    _locationService = LocationServiceImpl();
    _astronomyRepository = AstronomyRepositoryImpl(httpClient: _httpClient);
    _initializeSkyData();
  }

  @override
  void dispose() {
    _httpClient.close();
    super.dispose();
  }

  Future<void> _initializeSkyData() async {
    if (!mounted) {
      return;
    }

    setState(() {
      _isLoading = true;
      _isUsingFallbackLocation = false;
      _locationStatusMessage = null;
      _canOpenLocationSettings = false;
    });

    DeviceLocation location;

    try {
      location = await _locationService.getCurrentLocation();
    } catch (error) {
      final message = error.toString();
      debugPrint('Sky View location lookup failed: $message');
      location = _fallbackLocation;
      _isUsingFallbackLocation = true;
      final normalized = message.toLowerCase();
      _canOpenLocationSettings = normalized.contains('permanently denied') ||
          normalized.contains('denied forever') ||
          normalized.contains('disabled');
      if (normalized.contains('permanently denied') || normalized.contains('denied forever')) {
        _locationStatusMessage = 'Permission permanently denied.';
      } else if (normalized.contains('denied')) {
        _locationStatusMessage = 'Location permission denied.';
      } else if (normalized.contains('disabled')) {
        _locationStatusMessage = 'GPS is turned off.';
      } else if (normalized.contains('timed out')) {
        _locationStatusMessage = 'GPS timed out.';
      } else {
        _locationStatusMessage = 'Unable to access GPS.';
      }
    }

    List<CelestialObject> objects;
    try {
      objects = await _astronomyRepository.getSkyObjects(
        latitude: location.latitude,
        longitude: location.longitude,
      );
      objects.sort((left, right) => left.magnitude.compareTo(right.magnitude));
    } catch (error) {
      debugPrint('Sky View astronomy lookup failed: $error');
      objects = const <CelestialObject>[];
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _skyObjects = objects;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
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
          child: _isLoading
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
                              });
                            },
                            onTapUp: (details) {
                              _handleSkyTap(context, _skyObjects, details.localPosition, paintSize);
                            },
                            child: CustomPaint(
                              painter: _InteractiveSkyPainter(
                                objects: _skyObjects,
                                cameraOffset: _cameraOffset,
                                zoomLevel: _zoomLevel,
                                selectedObject: _selectedObject,
                              ),
                            ),
                          );
                        },
                      ),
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
                                      const SizedBox(width: 12),
                                      if (_isLoading)
                                        const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        ),
                                    ],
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
                                          right: 16,
                                          child: _InfoChip(
                                            label: 'RIGHT ASC.',
                                            value: '${_selectedObject!.rightAscension.toStringAsFixed(1)}°',
                                            accent: _selectedObject!.accentColor,
                                          ),
                                        ),
                                        Positioned(
                                          left: 16,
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
                          const SizedBox(height: 28),
                          if (_selectedObject != null)
                            Center(
                              child: Column(
                                children: [
                                  Text(
                                    _selectedObject!.headline,
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.8),
                                      fontSize: 12,
                                      letterSpacing: 3,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _selectedObject!.name,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 40,
                                      fontFamily: 'serif',
                                      height: 1.0,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _selectedObject!.shortDescription,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: Colors.white.withOpacity(0.38), fontSize: 14),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 20),
                          if (_isUsingFallbackLocation)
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
                                    if (_locationStatusMessage != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          _locationStatusMessage!,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: Color(0xFF8AA4C7),
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      alignment: WrapAlignment.center,
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        if (_canOpenLocationSettings)
                                          TextButton.icon(
                                            onPressed: _openLocationSettings,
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
  ) {
    final screenSize = paintSize;
    CelestialObject? tappedObject;
    double closestDistance = double.infinity;

    for (final obj in objects) {
      final screenPos = _raDecToScreen(obj.rightAscension, obj.declination, screenSize);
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
    }
  }

  Offset _raDecToScreen(double ra, double dec, Size screenSize) {
    // Simple equirectangular projection
    // RA: 0-360 degrees → horizontal (0 to width)
    // Dec: -90 to 90 degrees → vertical (0 to height)
    
    final x = (ra / 360.0) * screenSize.width + _cameraOffset.dx;
    final y = ((90.0 - dec) / 180.0) * screenSize.height + _cameraOffset.dy;
    
    return Offset(x, y);
  }

  void _openDetail(BuildContext context, CelestialObject object) {
    Navigator.of(context).push(_route(CelestialObjectDetailScreen(object: object)));
  }

  Future<void> _openLocationSettings() async {
    final opened = await Geolocator.openAppSettings();
    if (!opened) {
      await Geolocator.openLocationSettings();
    }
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
  });

  final List<CelestialObject> objects;
  final Offset cameraOffset;
  final double zoomLevel;
  final CelestialObject? selectedObject;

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
    final x = (ra / 360.0) * screenSize.width + cameraOffset.dx;
    final y = ((90.0 - dec) / 180.0) * screenSize.height + cameraOffset.dy;
    return Offset(x, y);
  }

  @override
  bool shouldRepaint(covariant _InteractiveSkyPainter oldDelegate) =>
      oldDelegate.cameraOffset != cameraOffset ||
      oldDelegate.selectedObject != selectedObject ||
      oldDelegate.objects.length != objects.length;
}

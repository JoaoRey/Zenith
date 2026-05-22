import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' hide DeviceOrientation;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/celestial_object.dart';
import '../../domain/entities/device_orientation.dart';
import '../../domain/entities/enums.dart';
import '../../domain/usecases/calculate_sky_position.dart';
import '../models/celestial_object_ui.dart';
import '../providers/settings_provider.dart';
import '../providers/sky_view_controller.dart';
import 'celestial_object_detail_screen.dart';

class SkyViewScreen extends ConsumerStatefulWidget {
  const SkyViewScreen({super.key, this.initialSelection});

  final CelestialObject? initialSelection;

  @override
  ConsumerState<SkyViewScreen> createState() => _SkyViewScreenState();
}

class _SkyViewScreenState extends ConsumerState<SkyViewScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  CelestialObject? _selectedObject;
  
  CelestialObject? _lastHapticObject;
  DateTime _lastHapticTime = DateTime.now();
  
  bool _isArMode = true;
  double _manualYaw = 0.0;
  double _manualPitch = 0.0;
  double _baseZoom = 1.0;
  double _zoomScale = 1.0;

  // Persistent fade state for constellation images (survives across frames)
  final Map<String, double> _constellationFadeState = {};

  late AnimationController _inertiaController;
  Animation<Offset>? _inertiaAnimation;
  Offset _lastInertiaOffset = Offset.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selectedObject = widget.initialSelection;
    
    _inertiaController = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));
    _inertiaController.addListener(() {
      if (_inertiaAnimation == null) return;
      final currentOffset = _inertiaAnimation!.value;
      final delta = currentOffset - _lastInertiaOffset;
      _lastInertiaOffset = currentOffset;

      setState(() {
        final cosPitch = math.max(0.4, math.cos(_manualPitch * math.pi / 180.0));
        _manualYaw -= (delta.dx * 0.2 / _zoomScale) / cosPitch;
        _manualYaw %= 360.0;
        
        _manualPitch += delta.dy * 0.2 / _zoomScale;
        _manualPitch = _manualPitch.clamp(-89.9, 89.9);
      });
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _inertiaController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final skyState = ref.read(skyViewControllerProvider);
      if (skyState.isUsingFallbackLocation && (skyState.canOpenLocationSettings || skyState.locationStatusMessage?.toLowerCase().contains('denied') == true)) {
        ref.read(skyViewControllerProvider.notifier).retryLocationLookup();
      }
    }
  }

  @override
  void didUpdateWidget(covariant SkyViewScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSelection?.id != oldWidget.initialSelection?.id) {
      setState(() {
        _selectedObject = widget.initialSelection;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final skyState = ref.watch(skyViewControllerProvider);
    final frameRate = ref.watch(frameRateProvider);
    final deviceOrientation = skyState.deviceOrientation;
    
    final effectiveOrientation = _isArMode 
      ? (deviceOrientation ?? DeviceOrientation(yaw: 0, pitch: 0, roll: 0, accuracy: SensorAccuracy.high))
      : DeviceOrientation(yaw: _manualYaw, pitch: _manualPitch, roll: 0.0, accuracy: SensorAccuracy.high);
      
    final dynamicFov = 60.0 / _zoomScale;
    
    // Dynamically reveal fainter stars as the user zooms in.
    // At 1x zoom: mag 6.0 (naked eye). At 20x zoom: ~21 (full catalog).
    // 30fps mode: mag 3.0 base, scales up to 6.0 max with zoom.
    final dynamicMagnitudeLimit = frameRate <= 30 
        ? (3.0 + 3.5 * (math.log(_zoomScale) / math.ln2)).clamp(1.0, 6.0)
        : (6.0 + 3.5 * (math.log(_zoomScale) / math.ln2)).clamp(1.0, 21.0);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.3, -0.6),
            radius: 1.5,
            colors: [
              Color(0xFF161933), // Deep galactic indigo
              Color(0xFF0C0F1A), // Mid void blue
              Color(0xFF040508), // Pure space black
            ],
            stops: [0.1, 0.6, 1.0],
          ),
        ),
        child: SafeArea(
          child: skyState.isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final paintSize = Size(constraints.maxWidth, constraints.maxHeight);
                    return GestureDetector(
                      onScaleStart: (details) {
                        _inertiaController.stop();
                        if (_isArMode) {
                          if (ref.read(hapticFeedbackProvider)) {
                            HapticFeedback.mediumImpact();
                          }
                          setState(() {
                            _isArMode = false;
                            _manualYaw = deviceOrientation?.yaw ?? 0.0;
                            _manualPitch = deviceOrientation?.pitch ?? 0.0;
                          });
                        }
                        _baseZoom = _zoomScale;
                      },
                      onScaleUpdate: (details) {
                        setState(() {
                          // Soften the spherical distortion correction. 
                          // Cap the speed multiplier at 2.5x (1 / 0.4) to prevent wild spinning
                          final cosPitch = math.max(0.4, math.cos(_manualPitch * math.pi / 180.0));
                          _manualYaw -= (details.focalPointDelta.dx * 0.2 / _zoomScale) / cosPitch;
                          _manualYaw %= 360.0;
                          
                          _manualPitch += details.focalPointDelta.dy * 0.2 / _zoomScale;
                          _manualPitch = _manualPitch.clamp(-89.9, 89.9);
                          
                          final maxZoom = frameRate <= 30 ? 5.0 : 20.0;
                          _zoomScale = (_baseZoom * details.scale).clamp(0.5, maxZoom);
                        });
                        
                        _checkCenterHaptic(paintSize, effectiveOrientation, dynamicFov);
                      },
                      onScaleEnd: (details) {
                        final velocity = details.velocity.pixelsPerSecond;
                        if (velocity.distance > 200) {
                          final drift = velocity * 0.3;
                          _lastInertiaOffset = Offset.zero;
                          _inertiaAnimation = Tween<Offset>(begin: Offset.zero, end: drift).animate(
                            CurvedAnimation(parent: _inertiaController, curve: Curves.easeOutCubic)
                          );
                          _inertiaController.forward(from: 0.0);
                        }
                      },
                      onTapUp: (details) => _handleSkyTap(
                        context,
                        skyState.skyObjects,
                        details.localPosition,
                        paintSize,
                        effectiveOrientation,
                        dynamicFov,
                        dynamicMagnitudeLimit,
                      ),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                                size: paintSize,
                                painter: _InteractiveSkyPainter(
                                    objects: skyState.skyObjects,
                                    selectedObject: _selectedObject,
                                    deviceOrientation: effectiveOrientation,
                                    userLat: skyState.userLat,
                                    userLon: skyState.userLon,
                                    ntpTimeOffset: skyState.ntpTimeOffset,
                                    magnitudeLimit: dynamicMagnitudeLimit,
                                    dynamicFov: dynamicFov,
                                    zoomScale: _zoomScale,
                                    constellationData: skyState.constellationData,
                                    constellationImages: skyState.constellationImages,
                                    starLookup: skyState.starLookup,
                                    showConstellations: ref.watch(constellationLabelsProvider),
                                    constellationFadeState: _constellationFadeState,
                                ),
                            ),
                          ),
                        // --- AR DEBUG HUD ---
                        // Positioned(
                        //   top: 100,
                        //   left: 16,
                        //   child: Container(
                        //     padding: const EdgeInsets.all(12),
                        //     decoration: BoxDecoration(
                        //       color: Colors.black.withValues(alpha: 0.8),
                        //       borderRadius: BorderRadius.circular(8),
                        //       border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
                        //     ),
                        //     child: Column(
                        //       crossAxisAlignment: CrossAxisAlignment.start,
                        //       children: [
                        //         const Text('HARDWARE SENSORS:', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 12)),
                        //         Text('Yaw (Compass): ${deviceOrientation?.yaw.toStringAsFixed(1)}°', style: const TextStyle(color: Colors.white, fontSize: 12, fontFamily: 'monospace')),
                        //         Text('Pitch (Up/Down): ${deviceOrientation?.pitch.toStringAsFixed(1)}°', style: const TextStyle(color: Colors.white, fontSize: 12, fontFamily: 'monospace')),
                        //         Text('Roll (Twist): ${deviceOrientation?.roll.toStringAsFixed(1)}°', style: const TextStyle(color: Colors.white, fontSize: 12, fontFamily: 'monospace')),
                        //         const SizedBox(height: 8),
                        //         if (_selectedObject != null) ...[
                        //           const Text('MATH ENGINE (Selected Object):', style: TextStyle(color: Colors.cyan, fontWeight: FontWeight.bold, fontSize: 12)),
                        //           Text('Target Altitude: ${CalculateSkyPositionUseCase().execute(
                        //             rightAscension: _selectedObject!.rightAscension, declination: _selectedObject!.declination, latitude: skyState.userLat, longitude: skyState.userLon, utcTime: DateTime.now().toUtc().add(skyState.ntpTimeOffset)).altitude.toStringAsFixed(1)}°', style: const TextStyle(color: Colors.white, fontSize: 12, fontFamily: 'monospace')),
                        //           Text('Target Azimuth: ${CalculateSkyPositionUseCase().execute(
                        //             rightAscension: _selectedObject!.rightAscension, declination: _selectedObject!.declination, latitude: skyState.userLat, longitude: skyState.userLon, utcTime: DateTime.now().toUtc().add(skyState.ntpTimeOffset)).azimuth.toStringAsFixed(1)}°', style: const TextStyle(color: Colors.white, fontSize: 12, fontFamily: 'monospace')),
                        //         ]
                        //       ],
                        //     ),
                        //   ),
                        // ),
                        // --- END DEBUG HUD ---
                        Positioned(
                        top: 16,
                        right: 16,
                        child: GestureDetector(
                            onTap: () {
                            if (!_isArMode && ref.read(hapticFeedbackProvider)) {
                                HapticFeedback.lightImpact();
                            }
                            setState(() {
                                _isArMode = true;
                                _zoomScale = 1.0;
                            });
                            },
                            child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                                if (!_isArMode)
                                Container(
                                    margin: const EdgeInsets.only(right: 12),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                    color: Colors.redAccent.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
                                    boxShadow: [
                                        BoxShadow(color: Colors.redAccent.withValues(alpha: 0.1), blurRadius: 8),
                                    ],
                                    ),
                                    child: Row(
                                    children: [
                                        const Icon(Icons.my_location, color: Colors.redAccent, size: 14),
                                        const SizedBox(width: 6),
                                        const Text(
                                        'RE-CENTER',
                                        style: TextStyle(
                                            color: Colors.redAccent,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 1.2,
                                        ),
                                        ),
                                    ],
                                    ),
                                ),
                                _CompassBadge(
                                yaw: effectiveOrientation.yaw,
                                isArMode: _isArMode,
                                ),
                            ],
                            ),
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
                                        ],
                                    ),
                                    ],
                                ),
                                ],
                            ),
                            const SizedBox(height: 24),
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
                                        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                                        color: Colors.white.withValues(alpha: 0.03),
                                        boxShadow: [
                                            BoxShadow(
                                            color: _selectedObject!.accentColor.withValues(alpha: 0.15),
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
                                            bottom: 16,
                                            right: 16,
                                            child: _InfoChip(
                                                label: _selectedObject!.type == ObjectType.constellation ? 'DECLINATION' : 'MAGNITUDE',
                                                value: _selectedObject!.type == ObjectType.constellation 
                                                    ? '${_selectedObject!.declination.toStringAsFixed(1)}°'
                                                    : _selectedObject!.magnitude.toStringAsFixed(2),
                                                accent: _selectedObject!.accentColor,
                                            ),
                                            ),
                                            Positioned(
                                            top: 16,
                                            right: 16,
                                            child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                                decoration: BoxDecoration(
                                                color: _selectedObject!.accentColor.withValues(alpha: 0.15),
                                                borderRadius: BorderRadius.circular(16),
                                                border: Border.all(color: _selectedObject!.accentColor.withValues(alpha: 0.3)),
                                                ),
                                                child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                    Icon(Icons.touch_app, color: _selectedObject!.accentColor, size: 14),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                    'TAP',
                                                    style: TextStyle(
                                                        color: _selectedObject!.accentColor,
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.bold,
                                                        letterSpacing: 1.2,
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
                                        color: Colors.white.withValues(alpha: 0.6),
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
                                        style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13, height: 1.4),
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
                                    color: const Color(0xFF0F172A).withValues(alpha: 0.92),
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: const Color(0xFF7BD7FF).withValues(alpha: 0.28)),
                                    boxShadow: [
                                        BoxShadow(
                                        color: const Color(0xFF7BD7FF).withValues(alpha: 0.12),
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
                                        if (skyState.isLocationTimedOut || (!skyState.canOpenLocationSettings && skyState.locationStatusMessage?.toLowerCase().contains('denied') == true))
                                        TextButton.icon(
                                            onPressed: () => ref
                                                .read(skyViewControllerProvider.notifier)
                                                .retryLocationLookup(),
                                            icon: const Icon(Icons.refresh, size: 16),
                                            label: const Text('Retry'),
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
                  );
                },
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
        DeviceOrientation deviceOrientation,
        double fov,
        double magnitudeLimit,
    ) {
        final skyState = ref.read(skyViewControllerProvider);
        final trueNtpTime = DateTime.now().toUtc().add(skyState.ntpTimeOffset);
        final useCase = CalculateSkyPositionUseCase();

        CelestialObject? tappedObject;
        double closestDistance = double.infinity;
        bool pastStarLimit = false;

        // ============================================================
        // FAST FRUSTUM CULLING SETUP
        // Calculate the camera's Declination to quickly reject off-screen stars
        // ============================================================
        const double deg2rad = math.pi / 180.0;
        final double latRad = skyState.userLat * deg2rad;
        final double sinLat = math.sin(latRad);
        final double cosLat = math.cos(latRad);
        
        final double camAltRad = deviceOrientation.pitch * deg2rad;
        final double camAzRad = deviceOrientation.yaw * deg2rad;
        final double sinCamAlt = math.sin(camAltRad);
        final double cosCamAlt = math.cos(camAltRad);
        final double cosCamAz = math.cos(camAzRad);

        final double sinCamDec = sinCamAlt * sinLat + cosCamAlt * cosLat * cosCamAz;
        final double camDecRad = math.asin(sinCamDec.clamp(-1.0, 1.0));
        // Generous margin for the screen diagonal
        final double fovDecMargin = fov * math.max(1.0, paintSize.height / paintSize.width) * deg2rad;

        for (final obj in objects) {
            // Constellations are hit-tested via their lines below, not their centroid
            if (obj.type == ObjectType.constellation) continue;
            
            if (obj.type == ObjectType.star) {
                if (obj.magnitude > magnitudeLimit) {
                    pastStarLimit = true;
                    continue;
                }
            } else if (pastStarLimit) {
                // Planets/satellites are still processed
            }

            // Fast Rejection (Declination check) - skip if outside the camera's declination band
            if ((obj.declination * deg2rad - camDecRad).abs() > fovDecMargin) {
                continue;
            }

            final localPos = useCase.execute(
                rightAscension: obj.rightAscension,
                declination: obj.declination,
                latitude: skyState.userLat,
                longitude: skyState.userLon,
                utcTime: trueNtpTime,
            );

            final screenPos = SkyProjection.project(
                localPos.azimuth,
                localPos.altitude,
                deviceOrientation,
                paintSize,
                fov,
            );

            if (screenPos == null) continue;

            final distance = (screenPos - tapPosition).distance;
            
            // Calculate visual radius based on magnitude
            final isSun = obj.name.toLowerCase() == 'sun';
            final brightness = 5.0 - (obj.magnitude * 0.8).clamp(0, 4.5);
            final visualRadius = isSun ? 24.0 : brightness.clamp(2.0, 8.0);
            
            final tapThreshold = math.max(visualRadius * 2.0, 16.0);

            if (distance <= tapThreshold && distance < closestDistance) {
                closestDistance = distance;
                tappedObject = obj;
            }
        }
        
        // Priority 2: Check for constellation line taps if no star/planet was tapped
        if (tappedObject == null && ref.read(constellationLabelsProvider)) {
            double closestLineDistance = 30.0; // Tap radius for lines
            String? tappedConstellationId;

            double pointLineDist(Offset p, Offset a, Offset b) {
                final double l2 = (a - b).distanceSquared;
                if (l2 == 0) return (p - a).distance;
                double t = ((p.dx - a.dx) * (b.dx - a.dx) + (p.dy - a.dy) * (b.dy - a.dy)) / l2;
                t = t.clamp(0.0, 1.0);
                final Offset projection = Offset(a.dx + t * (b.dx - a.dx), a.dy + t * (b.dy - a.dy));
                return (p - projection).distance;
            }

            final Map<String, Offset?> projectedCache = {};
            Offset? getProjectedPos(CelestialObject star) {
                if (projectedCache.containsKey(star.id)) return projectedCache[star.id];
                
                if ((star.declination * deg2rad - camDecRad).abs() > fovDecMargin) {
                    projectedCache[star.id] = null;
                    return null;
                }

                final localPos = useCase.execute(
                    rightAscension: star.rightAscension,
                    declination: star.declination,
                    latitude: skyState.userLat,
                    longitude: skyState.userLon,
                    utcTime: trueNtpTime,
                );
                final screenPos = SkyProjection.project(localPos.azimuth, localPos.altitude, deviceOrientation, paintSize, fov);
                projectedCache[star.id] = screenPos;
                return screenPos;
            }

            final starLookup = { for (var obj in objects) obj.id: obj };

            for (final con in skyState.constellationData.entries) {
                final conId = con.key;
                final lines = con.value['lines'] as List?;
                if (lines != null) {
                    for (final line in lines) {
                        final star1 = starLookup[line[0]];
                        final star2 = starLookup[line[1]];
                        if (star1 != null && star2 != null) {
                            final pos1 = getProjectedPos(star1);
                            final pos2 = getProjectedPos(star2);
                            if (pos1 != null && pos2 != null) {
                                final d = pointLineDist(tapPosition, pos1, pos2);
                                if (d < closestLineDistance) {
                                    closestLineDistance = d;
                                    tappedConstellationId = conId;
                                }
                            }
                        }
                    }
                }
            }
            
            if (tappedConstellationId != null) {
                for (final obj in objects) {
                    if (obj.id == tappedConstellationId && obj.type == ObjectType.constellation) {
                        tappedObject = obj;
                        break;
                    }
                }
            }
        }

        if (tappedObject != null) {
            if (_selectedObject?.id == tappedObject.id) {
                // Toggle off if tapping the already selected object
                setState(() => _selectedObject = null);
            } else {
                if (ref.read(hapticFeedbackProvider)) {
                    HapticFeedback.selectionClick();
                }
                setState(() => _selectedObject = tappedObject);
            }
        } else {
            if (_selectedObject != null) setState(() => _selectedObject = null);
        }
    }

    void _checkCenterHaptic(Size paintSize, DeviceOrientation effectiveOrientation, double fov) {
        if (!ref.read(hapticFeedbackProvider)) return;

        final now = DateTime.now();
        if (now.difference(_lastHapticTime).inMilliseconds < 100) return;

        final skyState = ref.read(skyViewControllerProvider);
        if (skyState.skyObjects.isEmpty) return;

        final trueNtpTime = now.toUtc().add(skyState.ntpTimeOffset);
        final useCase = CalculateSkyPositionUseCase();
        final center = Offset(paintSize.width / 2, paintSize.height / 2);

        // Only check major objects to avoid lagging during pan
        for (final obj in skyState.skyObjects) {
            if (obj.type == ObjectType.star && obj.magnitude > 2.0) continue;

            final localPos = useCase.execute(
                rightAscension: obj.rightAscension,
                declination: obj.declination,
                latitude: skyState.userLat,
                longitude: skyState.userLon,
                utcTime: trueNtpTime,
            );

            final screenPos = SkyProjection.project(
                localPos.azimuth,
                localPos.altitude,
                effectiveOrientation,
                paintSize,
                fov,
            );

            if (screenPos == null) continue;

            final distance = (screenPos - center).distance;
            // 20 pixels threshold for snapping
            if (distance < 20.0) {
                if (_lastHapticObject?.id != obj.id) {
                    HapticFeedback.selectionClick();
                    _lastHapticObject = obj;
                    _lastHapticTime = now;
                }
                return;
            }
        }
        
        // If we made it here, no major object is in the center
        _lastHapticObject = null;
    }

    void _openDetail(BuildContext context, CelestialObject object) {
        Navigator.of(context).push(
            _route(CelestialObjectDetailScreen(object: object)),
        );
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
  const _CompassBadge({required this.yaw, required this.isArMode});
  final double yaw;
  final bool isArMode;

  String _getDirection() {
    double normalizedYaw = yaw % 360;
    if (normalizedYaw < 0) normalizedYaw += 360;
    
    if (normalizedYaw >= 337.5 || normalizedYaw < 22.5) return 'N';
    if (normalizedYaw >= 22.5 && normalizedYaw < 67.5) return 'NE';
    if (normalizedYaw >= 67.5 && normalizedYaw < 112.5) return 'E';
    if (normalizedYaw >= 112.5 && normalizedYaw < 157.5) return 'SE';
    if (normalizedYaw >= 157.5 && normalizedYaw < 202.5) return 'S';
    if (normalizedYaw >= 202.5 && normalizedYaw < 247.5) return 'SW';
    if (normalizedYaw >= 247.5 && normalizedYaw < 292.5) return 'W';
    if (normalizedYaw >= 292.5 && normalizedYaw < 337.5) return 'NW';
    return 'N';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Colors.white.withValues(alpha: 0.05),
        border: Border.all(color: isArMode ? Colors.white.withValues(alpha: 0.12) : Colors.redAccent.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: isArMode ? const Color(0xFF90D6FF).withValues(alpha: 0.15) : Colors.redAccent.withValues(alpha: 0.15),
            blurRadius: 12,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Center(
        child: Text(
          _getDirection(),
          style: TextStyle(
            color: isArMode ? const Color(0xFF7BD7FF) : Colors.redAccent,
            fontWeight: FontWeight.w800,
            fontSize: 18,
            letterSpacing: 2.0,
          ),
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
            color: const Color(0xFF141A2C).withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accent.withValues(alpha: 0.18)),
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
            ..color = accent.withValues(alpha: 0.25)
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
            canvas.drawCircle(point, radius + 2.5, accentPaint..color = accent.withValues(alpha: 0.16));
            canvas.drawCircle(point, radius, starPaint);
        }

        final center = Offset(size.width * 0.5, size.height * 0.5);
        canvas.drawCircle(center, 24, Paint()..color = accent.withValues(alpha: 0.08));
        canvas.drawCircle(center, 11, Paint()..color = accent.withValues(alpha: 0.85));
        canvas.drawCircle(center, 4, Paint()..color = Colors.white);
    }

    @override
    bool shouldRepaint(covariant _ObjectOrbPainter oldDelegate) => oldDelegate.object != object || oldDelegate.accent != accent;
}

class _InteractiveSkyPainter extends CustomPainter {
    _InteractiveSkyPainter({
        required this.objects,
        required this.selectedObject,
        required this.deviceOrientation,
        required this.userLat,
        required this.userLon,
        required this.ntpTimeOffset,
        required this.magnitudeLimit,
        required this.dynamicFov,
        required this.zoomScale,
        required this.constellationData,
        required this.constellationImages,
        required this.starLookup,
        required this.showConstellations,
        required this.constellationFadeState,
    });

    final List<CelestialObject> objects;
    final CelestialObject? selectedObject;
    final DeviceOrientation? deviceOrientation;
    final double userLat;
    final double userLon;
    final Duration ntpTimeOffset;
    final double magnitudeLimit;
    final double dynamicFov;
    final double zoomScale;
    final Map<String, dynamic> constellationData;
    final Map<String, ui.Image> constellationImages;
    final Map<String, CelestialObject> starLookup;
    final bool showConstellations;
    final Map<String, double> constellationFadeState;

    @override
    void paint(Canvas canvas, Size size) {
        final trueNtpTime = DateTime.now().toUtc().add(ntpTimeOffset);

        final mainPaint = Paint()..isAntiAlias = true;
        final glowPaint = Paint()..isAntiAlias = true;
        final selectionPaint = Paint()
          ..color = const Color(0xFF7BD7FF).withValues(alpha: 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;

        // ============================================================
        // PRECOMPUTE ALL FRAME-CONSTANT VALUES (once per paint call)
        // ============================================================
        const double deg2rad = math.pi / 180.0;

        // Observer latitude trig (constant for entire frame)
        final double latRad = userLat * deg2rad;
        final double sinLat = math.sin(latRad);
        final double cosLat = math.cos(latRad);

        // Local Sidereal Time (constant for entire frame)
        // Same as in CalculateSkyPositionUseCase
        final double d = trueNtpTime.difference(DateTime.utc(2000, 1, 1, 12)).inSeconds / 86400.0;
        double lstDeg = (280.46061837 + 360.98564736629 * d + userLon) % 360.0;
        if (lstDeg < 0) lstDeg += 360.0;
        final double lstRad = lstDeg * deg2rad;

        // Camera orientation trig (constant for entire frame)
        final double camAltRad = (deviceOrientation?.pitch ?? 0.0) * deg2rad;
        final double camAzRad = (deviceOrientation?.yaw ?? 0.0) * deg2rad;
        final double sinCamAlt = math.sin(camAltRad);
        final double cosCamAlt = math.cos(camAltRad);
        final double cosCamAz = math.cos(camAzRad);

        // Projection constants (constant for entire frame)
        // Focal length for Stereographic projection
        final double focalLength = (size.width / 2) / (2.0 * math.tan((dynamicFov / 4) * deg2rad));
        final double halfW = size.width / 2;
        final double halfH = size.height / 2;

        // Roll rotation (constant for entire frame)
        final double rollRad = -(deviceOrientation?.roll ?? 0.0) * deg2rad;
        final double cosRoll = math.cos(rollRad);
        final double sinRoll = math.sin(rollRad);

        // Fast frustum culling setup (calculate camera Declination)
        final double sinCamDec = sinCamAlt * sinLat + cosCamAlt * cosLat * cosCamAz;
        final double camDecRad = math.asin(sinCamDec.clamp(-1.0, 1.0));
        // Generous margin based on screen aspect ratio
        final double fovDecMargin = dynamicFov * math.max(1.0, size.height / size.width) * deg2rad;

        // Draw Constellations (Lines and Images)
        final Set<String> forcedVisibleStarIds = {};
        
        if (showConstellations && deviceOrientation != null) {
            final Map<String, Offset?> projectedCache = {};
            // Reuse a single instance instead of allocating per call
            final _skyPosCalc = CalculateSkyPositionUseCase();
            
            // Wider frustum margin for constellations (3x FOV)
            final double constellationDecMargin = dynamicFov * 3.0 * deg2rad;

            Offset? getProjectedPos(CelestialObject star) {
                if (projectedCache.containsKey(star.id)) {
                    return projectedCache[star.id];
                }
                
                // Wide frustum culling — still reject stars on the opposite
                // side of the sky but keep anything within 3x FOV.
                if ((star.declination * deg2rad - camDecRad).abs() > constellationDecMargin) {
                    projectedCache[star.id] = null;
                    return null;
                }

                final localPos = _skyPosCalc.execute(
                    rightAscension: star.rightAscension,
                    declination: star.declination,
                    latitude: userLat,
                    longitude: userLon,
                    utcTime: trueNtpTime,
                );

                final screenPos = SkyProjection.project(
                    localPos.azimuth, localPos.altitude,
                    deviceOrientation!, size, dynamicFov,
                );
                
                projectedCache[star.id] = screenPos;
                return screenPos;
            }

            // ============================================================
            // Use angular distance on the celestial sphere to skip
            // constellations far from the camera BEFORE projecting
            // any of their stars
            // ============================================================
            
            // Camera direction in RA/Dec (approximate, for pre-filtering only)
            final double camAzForRA = (deviceOrientation?.yaw ?? 0.0) * deg2rad;
            final double camAltForDec = (deviceOrientation?.pitch ?? 0.0) * deg2rad;
            // Reverse the Az/Alt → Dec transform to get approximate camera Dec
            final double camDecApprox = math.asin(
                (math.sin(camAltForDec) * sinLat + math.cos(camAltForDec) * cosLat * math.cos(camAzForRA)).clamp(-1.0, 1.0)
            );
            // Approximate camera RA from LST and hour angle
            final double camHAapprox = math.atan2(
                -math.cos(camAltForDec) * math.sin(camAzForRA),
                math.sin(camAltForDec) * cosLat - math.cos(camAltForDec) * sinLat * math.cos(camAzForRA),
            );
            final double camRAapprox = lstRad - camHAapprox;
            
            // Angular radius to consider (generous: FOV diagonal * 2)
            final double preFilterRadius = dynamicFov * 2.5 * deg2rad;
            
            final List<MapEntry<String, double>> constellationDistances = [];
            final screenCenter = Offset(size.width / 2, size.height / 2);

            for (final con in constellationData.entries) {
                final conId = con.key;
                final conDataMap = con.value;
                
                final lines = conDataMap['lines'] as List?;
                if (lines == null || lines.isEmpty) continue;
                
                // Compute a cheap centroid from the first few stars' RA/Dec
                double sumRA = 0, sumDec = 0;
                int count = 0;
                // Only sample up to 4 stars for the centroid (enough for rough position)
                final sampleLimit = math.min(lines.length, 4);
                for (int li = 0; li < sampleLimit; li++) {
                    final star = starLookup[lines[li][0]];
                    if (star != null) {
                        sumRA += star.rightAscension * deg2rad;
                        sumDec += star.declination * deg2rad;
                        count++;
                    }
                }
                if (count == 0) continue;
                
                final centroidRA = sumRA / count;
                final centroidDec = sumDec / count;
                
                // Great-circle angular distance (Vincenty-like, cheap)
                final dRA = centroidRA - camRAapprox;
                final sinDec1 = math.sin(camDecApprox);
                final cosDec1 = math.cos(camDecApprox);
                final sinDec2 = math.sin(centroidDec);
                final cosDec2 = math.cos(centroidDec);
                final angDist = math.acos(
                    (sinDec1 * sinDec2 + cosDec1 * cosDec2 * math.cos(dRA)).clamp(-1.0, 1.0)
                );
                
                // Skip constellations that are definitely not visible
                if (angDist > preFilterRadius) continue;
                
                // This constellation is a candidate — now project ONE star to get a screen distance
                double minStarDist = double.infinity;
                // Only check the first star of the first few lines for distance sorting
                final distSampleLimit = math.min(lines.length, 3);
                for (int li = 0; li < distSampleLimit; li++) {
                    final star = starLookup[lines[li][0]];
                    if (star != null) {
                        final pos = getProjectedPos(star);
                        if (pos != null) {
                            final dist = (pos - screenCenter).distance;
                            if (dist < minStarDist) {
                                minStarDist = dist;
                            }
                            break; // one good sample is enough for sorting
                        }
                    }
                }
                
                if (minStarDist != double.infinity) {
                    constellationDistances.add(MapEntry(conId, minStarDist));
                }
            }

            constellationDistances.sort((a, b) => a.value.compareTo(b.value));
            
            final maxDist = math.max(size.width, size.height) * 1.2;
            final fadeStartDist = math.max(size.width, size.height) * 0.05;
            
            // Cap to 5 nearest constellations to prevent GPU overdraw
            final visibleConstellations = constellationDistances
                .where((e) => e.value <= maxDist)
                .take(5)
                .toList();
            
            // Collect visible IDs and their distances for target alpha calculation
            final Map<String, double> visibleDistMap = { for (final e in visibleConstellations) e.key: e.value };
            
            const double lerpSpeed = 0.08; // ~0.5s fade at 60fps
            
            // Build the combined draw list: visible constellations + still-fading-out ones
            final Map<String, double> drawTargets = {}; // constellationId → targetAlpha
            
            // Visible constellations get their distance-based target
            for (final entry in visibleConstellations) {
                final dist = entry.value;
                double targetAlpha = 1.0;
                if (dist > fadeStartDist) {
                    double t = (dist - fadeStartDist) / (maxDist - fadeStartDist);
                    t = t.clamp(0.0, 1.0);
                    double smoothT = t * t * (3.0 - 2.0 * t);
                    targetAlpha = 1.0 - smoothT;
                }
                drawTargets[entry.key] = targetAlpha;
            }
            
            // Constellations that were visible last frame but aren't anymore → fade to 0
            for (final key in constellationFadeState.keys.toList()) {
                if (!drawTargets.containsKey(key)) {
                    drawTargets[key] = 0.0; // target is zero (fade out)
                }
            }
            
            // Selected constellation should ALWAYS stay visible at full brightness
            if (selectedObject != null && selectedObject!.type == ObjectType.constellation) {
                drawTargets[selectedObject!.id] = 1.0;
            }

            for (final entry in drawTargets.entries) {
                final constellationId = entry.key;
                final targetAlpha = entry.value;
                
                // Temporal lerp: smoothly approach the target over multiple frames
                final double currentFade = constellationFadeState[constellationId] ?? 0.0;
                final double newFade = currentFade + (targetAlpha - currentFade) * lerpSpeed;
                
                // Clean up fully faded constellations
                if (newFade < 0.003) {
                    constellationFadeState.remove(constellationId);
                    continue;
                }
                constellationFadeState[constellationId] = newFade;
                
                final conDataMap = constellationData[constellationId];
                if (conDataMap == null) continue;
                
                // Check if the constellation itself is selected
                bool isSelectedConstellation = selectedObject?.id == constellationId;
                
                // Increased base brightness; selected is proportionally brighter
                final double baseImgAlpha = isSelectedConstellation ? 0.40 : 0.25;
                final double baseLineAlpha = isSelectedConstellation ? 0.50 : 0.30;
                
                final currentImgAlpha = baseImgAlpha * newFade;
                final currentLineAlpha = baseLineAlpha * newFade;
                
                // If opacity is practically zero, skip drawing entirely to save performance
                if (currentImgAlpha < 0.005) continue;
                
                final imgPaint = Paint()
                    ..color = const Color(0xFFFFFFFF).withValues(alpha: currentImgAlpha)
                    ..blendMode = BlendMode.screen;
                    
                final linePaint = Paint()
                    ..color = Colors.white.withValues(alpha: currentLineAlpha)
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = isSelectedConstellation ? 1.5 : 1.0;

                final imageNode = conDataMap['image'];
                if (imageNode != null) {
                    final imgFilePath = imageNode['file'] as String;
                    final img = constellationImages[imgFilePath];
                    
                    if (img != null) {
                        final anchors = imageNode['anchors'] as List;
                        if (anchors.length >= 2) {
                            final anchor1 = anchors[0];
                            final anchor2 = anchors[1];
                            
                            final star1 = starLookup[anchor1['slug']];
                            final star2 = starLookup[anchor2['slug']];
                            
                            if (star1 != null && star2 != null) {
                                final screenPos1 = getProjectedPos(star1);
                                final screenPos2 = getProjectedPos(star2);

                                if (screenPos1 != null && screenPos2 != null) {
                                    final anchor1Pos = Offset((anchor1['pos'][0] as num).toDouble(), (anchor1['pos'][1] as num).toDouble());
                                    final anchor2Pos = Offset((anchor2['pos'][0] as num).toDouble(), (anchor2['pos'][1] as num).toDouble());

                                    final imgDist = (anchor2Pos - anchor1Pos).distance;
                                    final screenDist = (screenPos2 - screenPos1).distance;

                                    if (imgDist > 0) {
                                        final scale = screenDist / imgDist;
                                        
                                        // Safety cap on scale to prevent massive offscreen rendering
                                        if (scale > 0.0 && scale < 15.0) {
                                            final imgAngle = math.atan2(anchor2Pos.dy - anchor1Pos.dy, anchor2Pos.dx - anchor1Pos.dx);
                                            final screenAngle = math.atan2(screenPos2.dy - screenPos1.dy, screenPos2.dx - screenPos1.dx);
                                            final rotation = screenAngle - imgAngle;

                                            canvas.save();
                                            canvas.translate(screenPos1.dx, screenPos1.dy);
                                            canvas.rotate(rotation);
                                            canvas.scale(scale);
                                            canvas.translate(-anchor1Pos.dx, -anchor1Pos.dy);
                                            
                                            canvas.drawImage(img, Offset.zero, imgPaint);
                                            canvas.restore();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                final lines = conDataMap['lines'] as List?;
                if (lines != null) {
                    for (final line in lines) {
                        final star1 = starLookup[line[0]];
                        final star2 = starLookup[line[1]];

                        if (star1 != null && star2 != null) {
                            forcedVisibleStarIds.add(star1.id);
                            forcedVisibleStarIds.add(star2.id);

                            final screenPos1 = getProjectedPos(star1);
                            final screenPos2 = getProjectedPos(star2);

                            if (screenPos1 != null && screenPos2 != null) {
                                canvas.drawLine(screenPos1, screenPos2, linePaint);
                            }
                        }
                    }
                }
            }
        }

        // Draw each celestial object as an interactive marker
        // Objects are sorted by magnitude (brightest first). Stars beyond the
        // magnitude limit are skipped, but we must continue iterating to render
        // planets (which may have higher magnitudes, e.g. Neptune at ~8).
        bool pastStarLimit = false;
        for (final obj in objects) {
            // Prevent drawing a glowing dot for constellations themselves
            if (obj.type == ObjectType.constellation) continue;
            
            if (obj.type == ObjectType.star) {
                if (obj.magnitude > magnitudeLimit) {
                    pastStarLimit = true;
                    // ALWAYS render if it's the selected object or part of a visible constellation
                    final isForced = forcedVisibleStarIds.contains(obj.id);
                    if ((selectedObject == null || obj.id != selectedObject!.id) && !isForced) {
                        continue;
                    }
                }
            } else if (pastStarLimit) {
                // We've passed all visible stars. Only non-star objects remain
                // worth checking. (planets/satellites never get filtered out)
            }

            // ---- FAST FRUSTUM CULLING (Declination check) ----
            final double decRad = obj.declination * deg2rad;
            if ((decRad - camDecRad).abs() > fovDecMargin) {
                continue; // Star is physically too far north or south to be on screen
            }
    
            final double sinDec = math.sin(decRad);
            final double cosDec = math.cos(decRad);

            // Hour angle
            final double haRad = lstRad - (obj.rightAscension * deg2rad);

            // RA/Dec → Alt/Az (inlined spherical trig)
            final double sinAlt = sinDec * sinLat + cosDec * cosLat * math.cos(haRad);
            final double altRad = math.asin(sinAlt);
            final double cosAlt = math.cos(altRad);

            final double cosAzNum = sinDec - sinLat * sinAlt;
            final double cosAzDen = cosLat * cosAlt;
            double azRad = math.acos((cosAzNum / cosAzDen).clamp(-1.0, 1.0));
            if (math.sin(haRad) > 0) azRad = (2 * math.pi) - azRad;

            // Stereographic projection (Az/Alt → screen)
            final double deltaAz = azRad - camAzRad;
            final double cosC = sinCamAlt * sinAlt + cosCamAlt * cosAlt * math.cos(deltaAz);
            
            // Prevent division by zero at the exact anti-zenith
            if (cosC <= -0.99) continue; 

            final double k = 2.0 / (1.0 + cosC);
            final double projX = k * (cosAlt * math.sin(deltaAz));
            final double projY = k * (cosCamAlt * sinAlt - sinCamAlt * cosAlt * math.cos(deltaAz));

            final double rawX = halfW + projX * focalLength;
            final double rawY = halfH - projY * focalLength;

            // Apply roll
            final double vx = rawX - halfW;
            final double vy = rawY - halfH;
            final double screenX = halfW + vx * cosRoll - vy * sinRoll;
            final double screenY = halfH + vx * sinRoll + vy * cosRoll;
            final Offset screenPos = Offset(screenX, screenY);

            // Don't render if off-screen (with some margin)
            if (screenPos.dx < -100 || screenPos.dx > size.width + 100 ||
                screenPos.dy < -100 || screenPos.dy > size.height + 100) {
                continue;
            }

            final isSelected = selectedObject?.id == obj.id;
            final isSun = obj.name.toLowerCase() == 'sun';

            // Compute effective magnitude: zooming in makes stars appear brighter,
            // simulating how a telescope gathers more light.
            // effectiveMag = actualMag - 5 * log10(zoom)
            final double effectiveMag = isSun ? obj.magnitude 
                : obj.magnitude - 5.0 * (math.log(zoomScale) / math.ln10);

            double baseRadius;
            if (isSun) {
                baseRadius = 24.0;
            } else if (obj.type == ObjectType.star) {
                baseRadius = math.max(0.5, 3.5 - (effectiveMag * 0.4));
            } else {
                final brightness = 5.0 - (effectiveMag * 0.8).clamp(0, 4.5);
                baseRadius = brightness.clamp(2.0, 8.0);
            }

            double radius = isSelected 
                ? (isSun ? 30.0 : math.max(baseRadius * 1.5, 4.0)) 
                : baseRadius;
            
            Color objectColor = _getColorForObject(obj);
            double glowOpacity = 0.15;
            final double glowRadiusMultiplier = 2.0;
            
            if (obj.type == ObjectType.star && !isSun) {
                final mag = effectiveMag;
                double opacity = 1.0;
                if (mag > 2.0) {
                    opacity = (1.0 - ((mag - 2.0) / 4.5)).clamp(0.15, 0.9);
                }
                
                if (mag < 0.0) {
                    objectColor = const Color(0xFFAACCFF).withValues(alpha: opacity); // Bright blue-white
                    glowOpacity = 0.25;
                } else if (mag < 1.5) {
                    objectColor = const Color(0xFFF0F5FF).withValues(alpha: opacity); // Pure white
                    glowOpacity = 0.15;
                } else if (mag < 3.0) {
                    objectColor = const Color(0xFFFFF4E6).withValues(alpha: opacity); // Yellow-white
                    glowOpacity = 0.08;
                } else {
                    objectColor = const Color(0xFFFFD494).withValues(alpha: opacity); // Faint warm yellow
                    glowOpacity = 0.0;
                }
            }

            if (isSelected) {
                glowOpacity = math.max(glowOpacity, 0.3);
            }

            // Glow effect
            if (glowOpacity > 0.0) {
                glowPaint.color = objectColor.withValues(alpha: glowOpacity);
                canvas.drawCircle(screenPos, radius * glowRadiusMultiplier, glowPaint);
            }

            // Main point
            mainPaint.color = objectColor;
            canvas.drawCircle(screenPos, radius, mainPaint);

            // Selection ring
            if (isSelected) {
                // Ensure the selection ring perfectly bounds the glow radius
                final double r = math.max(radius + 14.0, radius * glowRadiusMultiplier + 4.0);
                for (int i = 0; i < 4; i++) {
                    final startAngle = (i * math.pi / 2) + (math.pi / 8); // 22.5 degree offset
                    final sweepAngle = math.pi / 4; // 45 degree arc
                    canvas.drawArc(
                        Rect.fromCircle(center: screenPos, radius: r),
                        startAngle,
                        sweepAngle,
                        false,
                        selectionPaint,
                    );
                }
            }

            // Object Name — show for bright stars (using effective magnitude), planets, or selected
            if (isSelected || effectiveMag < 2.0 || obj.type == ObjectType.planet) {
              final textPainter = TextPainter(
                text: TextSpan(
                  text: obj.name,
                  style: TextStyle(
                    color: objectColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.5,
                    shadows: [
                      Shadow(
                        color: Colors.black.withValues(alpha: 0.8),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                ),
                textDirection: TextDirection.ltr,
              );
              textPainter.layout();
              textPainter.paint(
                  canvas,
                  screenPos - Offset(textPainter.width / 2, radius + textPainter.height + 4)
              );
            }
        }

        // Draw the ground to obscure objects below the horizon
        if (deviceOrientation != null) {
            double camAlt = deviceOrientation!.pitch * math.pi / 180.0;
            // Prevent exact zero to avoid division by zero in tan/sin
            if (camAlt == 0.0) camAlt = 0.0001; 
            
            canvas.save();
            canvas.translate(size.width / 2, size.height / 2);
            canvas.rotate(-deviceOrientation!.roll * math.pi / 180.0);
            
            double groundOpacity = 0.95;
            double horizonOpacity = 0.5;
            
            if (deviceOrientation!.pitch < 0) {
                // Fade out when looking downwards
                final factor = (1.0 - (deviceOrientation!.pitch.abs() / 45.0)).clamp(0.0, 1.0);
                groundOpacity = 0.3 + (0.95 - 0.3) * factor;
                horizonOpacity = 0.15 + (0.5 - 0.15) * factor;
            }

            final Paint groundPaint = Paint()
                ..color = const Color(0xFF091A0E).withValues(alpha: groundOpacity)
                ..style = PaintingStyle.fill;
            
            final Paint horizonLinePaint = Paint()
                ..color = Colors.green.withValues(alpha: horizonOpacity)
                ..strokeWidth = 2.0
                ..style = PaintingStyle.stroke;

            // When pitch is very close to 0, the stereographic circle becomes enormous.
            // Calculate the radius of the stereographic horizon circle
            final double radius = (2.0 / math.sin(camAlt.abs())) * focalLength;
            final double w = size.width * 2;
            
            // If the radius is extremely large, calculating (-centerY + radius) causes catastrophic 
            // floating point cancellation, resulting in rapid jittering ("flashing broken lines").
            // We solve this by using a numerically stable Taylor expansion (Parabola) for large radii.
            if (radius > w * 3.0) {
                final double sign = camAlt > 0 ? 1.0 : -1.0;
                
                // Stable calculation of y at screen center (avoids huge - huge = jitter)
                final double y0 = 2.0 * math.tan(camAlt / 2.0) * focalLength;
                
                // Parabolic depth approximation: x^2 / 2r
                final double depth = (w * w) / (2.0 * radius);
                
                final double yW = y0 - sign * depth;
                final double controlY = y0 + sign * depth;
                
                final Path groundPath = Path()
                    ..moveTo(-w, yW)
                    ..quadraticBezierTo(0, controlY, w, yW)
                    ..lineTo(w, size.height * 3)
                    ..lineTo(-w, size.height * 3)
                    ..close();
                
                canvas.drawPath(groundPath, groundPaint);
                
                final Path linePath = Path()
                    ..moveTo(-w, yW)
                    ..quadraticBezierTo(0, controlY, w, yW);
                canvas.drawPath(linePath, horizonLinePaint);
            } else {
                final double centerY = (2.0 / math.tan(camAlt)) * focalLength;
                
                if (camAlt > 0) {
                    // Looking up: Ground is outside the horizon circle
                    final Path groundPath = Path()
                        ..fillType = PathFillType.evenOdd
                        ..addRect(Rect.fromLTRB(-size.width * 3, -size.height * 3, size.width * 3, size.height * 3))
                        ..addOval(Rect.fromCircle(center: Offset(0, -centerY), radius: radius));
                    
                    canvas.drawPath(groundPath, groundPaint);
                    canvas.drawOval(Rect.fromCircle(center: Offset(0, -centerY), radius: radius), horizonLinePaint);
                } else {
                    // Looking down: Ground is inside the horizon circle
                    canvas.drawOval(Rect.fromCircle(center: Offset(0, -centerY), radius: radius), groundPaint);
                    canvas.drawOval(Rect.fromCircle(center: Offset(0, -centerY), radius: radius), horizonLinePaint);
                }
            }

            canvas.restore();
        }

        // Render Edge Pointer for Selected Object (Tracking)
        if (selectedObject != null && deviceOrientation != null) {
            final obj = selectedObject!;
            final localPos = CalculateSkyPositionUseCase().execute(
                rightAscension: obj.rightAscension,
                declination: obj.declination,
                latitude: userLat,
                longitude: userLon,
                utcTime: trueNtpTime,
            );

            final double camAlt = deviceOrientation!.pitch * math.pi / 180.0;
            final double camAz = deviceOrientation!.yaw * math.pi / 180.0;
            final double starAlt = localPos.altitude * math.pi / 180.0;
            final double starAz = localPos.azimuth * math.pi / 180.0;

            final double deltaAz = starAz - camAz;
            final double sinCamAlt = math.sin(camAlt);
            final double cosCamAlt = math.cos(camAlt);
            final double sinStarAlt = math.sin(starAlt);
            final double cosStarAlt = math.cos(starAlt);

            final double cosC = sinCamAlt * sinStarAlt +
                                cosCamAlt * cosStarAlt * math.cos(deltaAz);

            final double x = cosStarAlt * math.sin(deltaAz);
            final double y = (cosCamAlt * sinStarAlt - 
                              sinCamAlt * cosStarAlt * math.cos(deltaAz));

            // Unrolled direction
            final double dx = x;
            final double dy = -y; // Screen Y goes down

            // Apply roll
            final angleRadians = -deviceOrientation!.roll * math.pi / 180.0;
            final cosAngle = math.cos(angleRadians);
            final sinAngle = math.sin(angleRadians);

            final dirX = (dx * cosAngle) - (dy * sinAngle);
            final dirY = (dx * sinAngle) + (dy * cosAngle);

            final length = math.sqrt(dirX * dirX + dirY * dirY);
            
            // If the object is exactly at the camera center, length is 0, no pointer needed
            if (length > 0.001) {
                final nDirX = dirX / length;
                final nDirY = dirY / length;

                final projected = SkyProjection.project(
                    localPos.azimuth,
                    localPos.altitude,
                    deviceOrientation!,
                    size,
                    dynamicFov,
                );

                const edgePadding = 32.0;
                final safeRect = Rect.fromLTWH(
                    edgePadding,
                    edgePadding,
                    size.width - edgePadding * 2,
                    size.height - edgePadding * 2,
                );

                // Check if the object is actually off-screen (or behind camera)
                final bool isOffScreen = cosC <= 0.0 || projected == null || !safeRect.contains(projected);

                if (isOffScreen) {
                    // Draw edge pointer
                    final w2 = safeRect.width / 2;
                    final h2 = safeRect.height / 2;

                    // Intersection with the safe area box
                    double t = double.infinity;
                    if (nDirX.abs() > 0.0001) {
                        t = math.min(t, w2 / nDirX.abs());
                    }
                    if (nDirY.abs() > 0.0001) {
                        t = math.min(t, h2 / nDirY.abs());
                    }

                    final edgeX = safeRect.center.dx + nDirX * t;
                    final edgeY = safeRect.center.dy + nDirY * t;
                    final center = Offset(edgeX, edgeY);

                    // Layout the text first
                    final textPainter = TextPainter(
                        text: TextSpan(
                            text: obj.name,
                            style: const TextStyle(
                                color: Color(0xFF7BD7FF),
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                            ),
                        ),
                        textDirection: TextDirection.ltr,
                    );
                    textPainter.layout();

                    // Calculate dynamic ring radius
                    final double textRadius = math.sqrt(
                        (textPainter.width / 2) * (textPainter.width / 2) + 
                        (textPainter.height / 2) * (textPainter.height / 2)
                    );
                    final double ringRadius = textRadius + 8.0;

                    // Draw ring
                    final ringPaint = Paint()
                        ..color = const Color(0xFF7BD7FF).withValues(alpha: 0.8)
                        ..style = PaintingStyle.stroke
                        ..strokeWidth = 2.5;
                    canvas.drawCircle(center, ringRadius, ringPaint);

                    // Draw text inside the ring
                    textPainter.paint(
                        canvas, 
                        center - Offset(textPainter.width / 2, textPainter.height / 2)
                    );

                    // Draw an arrow pointing outward from the ring
                    final arrowPaint = Paint()
                        ..color = const Color(0xFF7BD7FF)
                        ..style = PaintingStyle.fill;
                    
                    final tip = center + Offset(nDirX * (ringRadius + 16), nDirY * (ringRadius + 16));
                    final baseCenter = center + Offset(nDirX * ringRadius, nDirY * ringRadius);
                    
                    final perpX = -nDirY * 8;
                    final perpY = nDirX * 8;

                    final p1 = baseCenter + Offset(perpX, perpY);
                    final p2 = baseCenter - Offset(perpX, perpY);

                    final path = Path()
                        ..moveTo(tip.dx, tip.dy)
                        ..lineTo(p1.dx, p1.dy)
                        ..lineTo(p2.dx, p2.dy)
                        ..close();
                    
                    canvas.drawPath(path, arrowPaint);
                }
            }
        }

        // Draw cardinal directions
        if (deviceOrientation != null) {
            final textPainter = TextPainter(textDirection: TextDirection.ltr);
            final directions = {
                'N': 0.0,
                'NE': 45.0,
                'E': 90.0,
                'SE': 135.0,
                'S': 180.0,
                'SW': 225.0,
                'W': 270.0,
                'NW': 315.0,
            };

            for (final entry in directions.entries) {
                final screenPos = _calculateScreenPositionFromAzAlt(entry.value, 0.0, size);
                if (screenPos == null) continue;

                if (screenPos.dx < -50 || screenPos.dx > size.width + 50 ||
                    screenPos.dy < -50 || screenPos.dy > size.height + 50) {
                    continue;
                }

                textPainter.text = TextSpan(
                    text: entry.key,
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.4),
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                    ),
                );
                textPainter.layout();
                textPainter.paint(
                    canvas, 
                    screenPos - Offset(textPainter.width / 2, textPainter.height / 2)
                );
            }
        }
    }

    Offset? _calculateScreenPositionFromAzAlt(
        double azimuth,
        double altitude,
        Size screenSize,
    ) {
        if (deviceOrientation == null) return null;
        return SkyProjection.project(azimuth, altitude, deviceOrientation!, screenSize, dynamicFov);
    }

    Color _getColorForObject(CelestialObject obj) {
        if (obj.name.toLowerCase() == 'moon') {
            return const Color(0xFFE8EEF2); // Soft lunar white/silver
        }
        return switch (obj.type) {
            ObjectType.star => const Color(0xFFFFD700), // Base Yellow (overridden dynamically for stars)
            ObjectType.planet => const Color(0xFFFF4444), // Red
            ObjectType.satellite => const Color(0xFF00FFCC), // Vibrant cyan for satellites
            ObjectType.constellation => const Color(0xFF8AA4C7), // Cyan-blue
        };
    }

    @override
    bool shouldRepaint(covariant _InteractiveSkyPainter oldDelegate) =>
        oldDelegate.selectedObject != selectedObject ||
        oldDelegate.objects.length != objects.length ||
        oldDelegate.deviceOrientation != deviceOrientation ||
        oldDelegate.userLat != userLat ||
        oldDelegate.userLon != userLon ||
        oldDelegate.ntpTimeOffset != ntpTimeOffset ||
        oldDelegate.magnitudeLimit != magnitudeLimit ||
        oldDelegate.zoomScale != zoomScale;
}

class SkyProjection {
    /// Projects a celestial object's Azimuth/Altitude to 2D Screen coordinates using Gnomonic Projection
    static Offset? project(
        double azimuth,
        double altitude,
        DeviceOrientation orientation,
        Size screenSize,
        double fov,
    ) {
        final double camAlt = orientation.pitch * math.pi / 180.0;
        final double camAz = orientation.yaw * math.pi / 180.0;
        final double objAlt = altitude * math.pi / 180.0;
        final double objAz = azimuth * math.pi / 180.0;

        // Stereographic Projection
        final double deltaAz = objAz - camAz;
        final double cosC = math.sin(camAlt) * math.sin(objAlt) +
                            math.cos(camAlt) * math.cos(objAlt) * math.cos(deltaAz);

        // Hemisphere cutoff: if it's behind the camera, don't project it
        if (cosC <= 0.0) return null; 

        final double k = 2.0 / (1.0 + cosC);
        final double x = k * (math.cos(objAlt) * math.sin(deltaAz));
        final double y = k * (math.cos(camAlt) * math.sin(objAlt) - 
                          math.sin(camAlt) * math.cos(objAlt) * math.cos(deltaAz));

        final double focalLength = (screenSize.width / 2) / (2.0 * math.tan((fov / 4) * math.pi / 180.0));

        final double screenX = (screenSize.width / 2) + (x * focalLength);
        final double screenY = (screenSize.height / 2) - (y * focalLength);

        return rotateAroundCenter(Offset(screenX, screenY), screenSize, -orientation.roll * math.pi / 180.0);
    }

    /// Rotates a point around the center of the screen to account for device roll
    static Offset rotateAroundCenter(Offset point, Size screenSize, double angleRadians) {
        if (angleRadians == 0.0) return point;

        final center = Offset(screenSize.width / 2, screenSize.height / 2);
        final vector = point - center;
        final cosAngle = math.cos(angleRadians);
        final sinAngle = math.sin(angleRadians);

        return center + Offset(
            (vector.dx * cosAngle) - (vector.dy * sinAngle),
            (vector.dx * sinAngle) + (vector.dy * cosAngle),
        );
    }
}

import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' hide DeviceOrientation;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:ntp/ntp.dart';

import '../../data/repositories/astronomy_repository_impl.dart';
import '../../data/services/location_service_impl.dart';
import '../../domain/entities/celestial_object.dart';
import '../../domain/entities/device_location.dart';
import '../../domain/entities/device_orientation.dart';
import '../../domain/repositories/i_astronomy_repository.dart';
import '../../domain/services/i_location_service.dart';
import 'motion_provider.dart';

class SkyViewState {
    const SkyViewState({
        required this.isLoading,
        required this.skyObjects,
        required this.isUsingFallbackLocation,
        required this.locationStatusMessage,
        required this.canOpenLocationSettings,
        required this.isLocationTimedOut,
        required this.deviceOrientation,
        required this.userLat,
        required this.userLon,
        required this.ntpTimeOffset,
        required this.magnitudeLimit,
        required this.constellationData,
        required this.constellationImages,
        required this.starLookup,
    });

    final bool isLoading;
    final List<CelestialObject> skyObjects;
    final bool isUsingFallbackLocation;
    final String? locationStatusMessage;
    final bool canOpenLocationSettings;
    final bool isLocationTimedOut;
    final DeviceOrientation? deviceOrientation;
    final double userLat;
    final double userLon;
    final Duration ntpTimeOffset;
    final double magnitudeLimit;
    final Map<String, dynamic> constellationData;
    final Map<String, ui.Image> constellationImages;
    final Map<String, CelestialObject> starLookup;

    static const _unset = Object();

    SkyViewState copyWith({
        bool? isLoading,
        List<CelestialObject>? skyObjects,
        bool? isUsingFallbackLocation,
        Object? locationStatusMessage = _unset,
        bool? canOpenLocationSettings,
        bool? isLocationTimedOut,
        Object? deviceOrientation = _unset,
        double? userLat,
        double? userLon,
        Duration? ntpTimeOffset,
        double? magnitudeLimit,
        Map<String, dynamic>? constellationData,
        Map<String, ui.Image>? constellationImages,
        Map<String, CelestialObject>? starLookup,
    }) {
        return SkyViewState(
            isLoading: isLoading ?? this.isLoading,
            skyObjects: skyObjects ?? this.skyObjects,
            isUsingFallbackLocation:
                isUsingFallbackLocation ?? this.isUsingFallbackLocation,
            locationStatusMessage: locationStatusMessage == _unset
                ? this.locationStatusMessage
                : locationStatusMessage as String?,
            canOpenLocationSettings:
                canOpenLocationSettings ?? this.canOpenLocationSettings,
            isLocationTimedOut: isLocationTimedOut ?? this.isLocationTimedOut,
            deviceOrientation: deviceOrientation == _unset
                ? this.deviceOrientation
                : deviceOrientation as DeviceOrientation?,
            userLat: userLat ?? this.userLat,
            userLon: userLon ?? this.userLon,
            ntpTimeOffset: ntpTimeOffset ?? this.ntpTimeOffset,
            magnitudeLimit: magnitudeLimit ?? this.magnitudeLimit,
            constellationData: constellationData ?? this.constellationData,
            constellationImages: constellationImages ?? this.constellationImages,
            starLookup: starLookup ?? this.starLookup,
        );
    }

    factory SkyViewState.initial() {
        return const SkyViewState(
            isLoading: true,
            skyObjects: <CelestialObject>[],
            isUsingFallbackLocation: false,
            locationStatusMessage: null,
            canOpenLocationSettings: false,
            isLocationTimedOut: false,
            deviceOrientation: null,
            userLat: 41.1784, // FEUP Default
            userLon: -8.5980, // FEUP Default
            ntpTimeOffset: Duration.zero,
            magnitudeLimit: 6.0,
            constellationData: {},
            constellationImages: {},
            starLookup: {},
        );
    }
}

class SkyViewController extends Notifier<SkyViewState> {
    late final ILocationService _locationService;
    late final IAstronomyRepository _astronomyRepository;
    late final http.Client _httpClient;
    bool _initialized = false;

    // FEUP
    static const DeviceLocation _fallbackLocation = DeviceLocation(
        latitude: 41.1784,
        longitude: -8.5980,
    );

    @override
    SkyViewState build() {
        if (!_initialized) {
            _initialized = true;
            _httpClient = http.Client();
            ref.onDispose(_httpClient.close);

            _locationService = LocationServiceImpl();
            _astronomyRepository = AstronomyRepositoryImpl(httpClient: _httpClient);

            ref.listen(deviceOrientationProvider, (previous, next) {
                state = state.copyWith(deviceOrientation: next.asData?.value);
            });

            Future.microtask(_initialize);
        }

        return SkyViewState.initial();
    }

    Future<void> _initialize() async {
        state = state.copyWith(
            isLoading: true,
            isUsingFallbackLocation: false,
            locationStatusMessage: null,
            canOpenLocationSettings: false,
            isLocationTimedOut: false,
        );

        DeviceLocation location;
        bool usingFallback = false;
        String? statusMessage;
        bool canOpenSettings = false;
        bool isLocationTimedOut = false;

        try {
            location = await _locationService.getCurrentLocation().timeout(
                const Duration(seconds: 8),
            );
        } on TimeoutException {
            debugPrint('Sky View location lookup timed out.');
            location = _fallbackLocation;
            usingFallback = true;
            statusMessage = 'GPS timed out.';
            isLocationTimedOut = true;
        } catch (error) {
            final message = error.toString();
            debugPrint('Sky View location lookup failed: $message');
            location = _fallbackLocation;
            usingFallback = true;
            final normalized = message.toLowerCase();
            canOpenSettings = normalized.contains('permanently denied') ||
                normalized.contains('denied forever') ||
                normalized.contains('disabled');
            if (normalized.contains('permanently denied') ||
                normalized.contains('denied forever')) {
                statusMessage = 'Permission permanently denied.';
            } else if (normalized.contains('denied')) {
                statusMessage = 'Location permission denied.';
            } else if (normalized.contains('disabled')) {
                statusMessage = 'GPS is turned off.';
            } else if (normalized.contains('timed out')) {
                statusMessage = 'GPS timed out.';
                isLocationTimedOut = true;
            } else {
                statusMessage = 'Unable to access GPS.';
            }
        }

        List<CelestialObject> objects;
        try {
            objects = await _astronomyRepository.getSkyObjects(
                latitude: location.latitude,
                longitude: location.longitude,
            ).timeout(const Duration(seconds: 12));
            objects.sort((left, right) => left.magnitude.compareTo(right.magnitude));
        } on TimeoutException {
            debugPrint('Sky View astronomy lookup timed out.');
            objects = const <CelestialObject>[];
        } catch (error) {
            debugPrint('Sky View astronomy lookup failed: $error');
            objects = const <CelestialObject>[];
        }

        if (!ref.mounted) {
            return;
        }

        Duration currentNtpOffset = Duration.zero;
        try {
            final offsetMs = await NTP.getNtpOffset(localTime: DateTime.now())
                .timeout(const Duration(seconds: 4));
            currentNtpOffset = Duration(milliseconds: offsetMs);
        } catch (_) {
            debugPrint('NTP offset fetch failed.');
        }

        // Load constellation data and images
        Map<String, dynamic> loadedConstellationData = {};
        Map<String, ui.Image> loadedImages = {};
        
        try {
            final jsonString = await rootBundle.loadString('assets/constellation_data.json');
            loadedConstellationData = jsonDecode(jsonString) as Map<String, dynamic>;
            
            for (final conData in loadedConstellationData.values) {
                final imageNode = conData['image'];
                if (imageNode != null) {
                    final filePath = imageNode['file'] as String;
                    if (!loadedImages.containsKey(filePath)) {
                        final bytes = await rootBundle.load('assets/$filePath');
                        final image = await decodeImageFromList(bytes.buffer.asUint8List());
                        loadedImages[filePath] = image;
                    }
                }
            }
        } catch (e) {
            debugPrint('Failed to load constellation data: $e');
        }

        state = state.copyWith(
            isLoading: false,
            skyObjects: objects,
            isUsingFallbackLocation: usingFallback,
            locationStatusMessage: statusMessage,
            canOpenLocationSettings: canOpenSettings,
            isLocationTimedOut: isLocationTimedOut,
            userLat: location.latitude,
            userLon: location.longitude,
            ntpTimeOffset: currentNtpOffset,
            constellationData: loadedConstellationData,
            constellationImages: loadedImages,
            starLookup: { for (var obj in objects) obj.id: obj },
        );
    }

    Future<void> retryLocationLookup() async {
        await _initialize();
    }

    Future<void> openLocationSettings() async {
        final opened = await Geolocator.openAppSettings();
        if (!opened) {
            await Geolocator.openLocationSettings();
        }
    }

    void setMagnitudeLimit(double newLimit) {
        state = state.copyWith(magnitudeLimit: newLimit);
    }
}

final skyViewControllerProvider = NotifierProvider.autoDispose<SkyViewController, SkyViewState>(
    SkyViewController.new,
);

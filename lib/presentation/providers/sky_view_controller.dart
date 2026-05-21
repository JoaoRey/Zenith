import 'dart:async';

import 'package:flutter/foundation.dart';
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

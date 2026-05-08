import 'dart:async';

import 'package:geolocator/geolocator.dart';
import '../../domain/entities/device_location.dart';
import '../../domain/services/i_location_service.dart';

class LocationServiceImpl implements ILocationService {
	@override
	Future<DeviceLocation> getCurrentLocation() async {
		bool serviceEnabled;
		LocationPermission permission;

		// Check if the physical GPS chip is turned on
		serviceEnabled = await Geolocator.isLocationServiceEnabled();
		if (!serviceEnabled) {
		  	// Catch this in the UI and show a dialog: "Please turn on GPS"
			throw Exception('Location services are disabled.');
		}

		// Check current app permissions
		permission = await Geolocator.checkPermission();
		if (permission == LocationPermission.denied) {
		  	// Prompt the native OS permission popup
			permission = await Geolocator.requestPermission();
			if (permission == LocationPermission.denied) {
				throw Exception('Location permissions are denied.');
			}
		}

		if (permission == LocationPermission.deniedForever) {
		  	// The user clicked "Never ask again". Catch this in the UI
		  	// and provide a button that opens the phone's system settings.
			throw Exception('Location permissions are permanently denied.');
		}

		// First try a quick last-known location to avoid long GPS locks.
		final last = await Geolocator.getLastKnownPosition();
		if (last != null) {
			return DeviceLocation(latitude: last.latitude, longitude: last.longitude);
		}

		// If no cached fix, request current position but with a short timeout.
		try {
			final position = await Geolocator.getCurrentPosition(
				locationSettings: const LocationSettings(accuracy: LocationAccuracy.low),
			).timeout(const Duration(seconds: 6));

			return DeviceLocation(
				latitude: position.latitude,
				longitude: position.longitude,
			);
		} on TimeoutException {
			throw Exception('Timed out while obtaining current location.');
		}
	}
}
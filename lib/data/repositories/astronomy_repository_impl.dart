import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:ntp/ntp.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../../domain/entities/celestial_object.dart';
import '../../domain/entities/enums.dart';
import '../../domain/repositories/i_astronomy_repository.dart';
import '../../domain/repositories/i_time_repository.dart';
import '../models/celestial_object_model.dart';

class AstronomyRepositoryImpl implements IAstronomyRepository, ITimeRepository {
    AstronomyRepositoryImpl({
        http.Client? httpClient,
        String? planetApiUrl,
    }) : _httpClient = httpClient ?? http.Client(),
        _planetApiUrl = planetApiUrl ?? 'https://api.visibleplanets.dev/v3';

    static const String _dbName = 'zenith_cache.db';
    static const int _dbVersion = 1;
    static const String _planetCacheTable = 'planet_cache';
    static const String _starsAssetPath = 'assets/stars.json';

    final http.Client _httpClient;
    final String _planetApiUrl;

    Database? _database;

    /// Loads stars from assets and planets from API/cache, then merges them.
    @override
    Future<List<CelestialObject>> getSkyObjects({
        required double latitude,
        required double longitude,
    }) async {
        final stars = await _loadStaticStarsFromAssets();
        final planets = await _loadPlanetsWithCache(
            latitude: latitude,
            longitude: longitude,
        );
        return <CelestialObject>[...stars, ...planets];
    }

    @override
    Future<DateTime> getAccurateNetworkTime() async {
        return await NTP.now(); 
    }

    Future<Database> _getDatabase() async {
        if (_database != null) {
        return _database!;
        }

        final databasesPath = await getDatabasesPath();
        final dbPath = p.join(databasesPath, _dbName);
        _database = await openDatabase(
            dbPath,
            version: _dbVersion,
            onCreate: _onCreateDatabase,
        );
        return _database!;
    }

    Future<void> _onCreateDatabase(Database db, int version) async {
        await db.execute('''
            CREATE TABLE $_planetCacheTable (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                type TEXT NOT NULL,
                right_ascension REAL NOT NULL,
                declination REAL NOT NULL,
                magnitude REAL NOT NULL,
                last_updated TEXT NOT NULL
            )
            ''');
    }

    Future<List<CelestialObject>> _loadStaticStarsFromAssets() async {
        try {
            final raw = await rootBundle.loadString(_starsAssetPath);
            final decoded = jsonDecode(raw);
            if (decoded is! List) {
                throw const FormatException('assets/stars.json must contain a JSON array');
            }

            return decoded
                .cast<Map<String, dynamic>>()
                .map(CelestialObjectModel.fromJson)
                .toList(growable: false);
        } on FlutterError catch (e) {
            throw Exception('Failed to load stars asset: ${e.message}');
        }
    }

    Future<List<CelestialObject>> _loadPlanetsWithCache({
        required double latitude,
        required double longitude,
    }) async {
        final db = await _getDatabase();
        final cacheRows = await db.query(_planetCacheTable);
        final cachedModels = cacheRows.map(CelestialObjectModel.fromSqlite).toList();

        final DateTime? lastUpdated = _extractMostRecentTimestamp(cacheRows);
        final bool hasFreshCache =
            lastUpdated != null && DateTime.now().difference(lastUpdated) < const Duration(hours: 24);

        if (hasFreshCache) {
        return cachedModels;
        }

        // Cache is empty/stale: attempt API refresh first.
        try {
            final fetchedPlanets = await _fetchPlanetsFromApi(
                latitude: latitude,
                longitude: longitude,
            );
            await _replacePlanetCache(db, fetchedPlanets);
            return fetchedPlanets;
        } on SocketException {
            // Wilderness mode: when offline, ignore 24h TTL and return whatever cache exists.
            return cachedModels;
        } on TimeoutException {
            // Wilderness mode: API timeout should not block usage of stale local data.
            return cachedModels;
        }
    }

    DateTime? _extractMostRecentTimestamp(List<Map<String, Object?>> rows) {
        if (rows.isEmpty) {
            return null;
        }

        final timestamps = rows
            .map((row) => row['last_updated'])
            .whereType<String>()
            .map(DateTime.tryParse)
            .whereType<DateTime>();

        if (timestamps.isEmpty) {
            return null;
        }

        DateTime newest = timestamps.first;
        for (final ts in timestamps.skip(1)) {
            if (ts.isAfter(newest)) {
                newest = ts;
            }
        }
        return newest;
    }

    Future<List<CelestialObjectModel>> _fetchPlanetsFromApi({
        required double latitude,
        required double longitude,
    }) async {
        final uri = Uri.parse(_planetApiUrl).replace(queryParameters: {
            'latitude': latitude.toString(),
            'longitude': longitude.toString(),
            'showCoords': 'true',
            'aboveHorizon': 'false',
        });
        final response = await _httpClient.get(uri).timeout(const Duration(seconds: 10));

        if (response.statusCode < 200 || response.statusCode >= 300) {
            throw HttpException('Planet API request failed with status ${response.statusCode}');
        }

        final decoded = jsonDecode(response.body);
        final List<dynamic> rawList;
        if (decoded is List) {
            rawList = decoded;
        } else if (decoded is Map<String, dynamic> && decoded['data'] is List) {
            rawList = decoded['data'] as List<dynamic>;
        } else {
            throw const FormatException('Unexpected planet API payload shape');
        }

        return rawList
            .cast<Map<String, dynamic>>()
            .where(_isSolarSystemBody)
            .map(_solarSystemBodyFromVisiblePlanetsJson)
            .toList(growable: false);
    }

    bool _isSolarSystemBody(Map<String, dynamic> json) {
        final name = (json['name'] as String? ?? '').toLowerCase();
        const knownBodies = <String>{
            'mercury',
            'venus',
            'earth',
            'mars',
            'jupiter',
            'saturn',
            'uranus',
            'neptune',
            'pluto',
            'sun',
            'moon',
        };
        return knownBodies.contains(name);
    }

    CelestialObjectModel _solarSystemBodyFromVisiblePlanetsJson(Map<String, dynamic> json) {
        final String name = json['name'] as String? ?? 'Unknown';
        final ObjectType type = _bodyTypeForName(name);
        final double rightAscension = _rightAscensionToDecimalDegrees(
            json['rightAscension'] as Map<String, dynamic>?,
        );
        final double declination = _declinationToDecimalDegrees(
            json['declination'] as Map<String, dynamic>?,
        );
        final double magnitude = (json['magnitude'] as num?)?.toDouble() ?? 0.0;

        return CelestialObjectModel(
            id: _slugify(name),
            name: name,
            type: type,
            rightAscension: rightAscension,
            declination: declination,
            magnitude: magnitude,
        );
    }

    ObjectType _bodyTypeForName(String name) {
        switch (name.toLowerCase()) {
            case 'sun':
                return ObjectType.star;
            case 'moon':
                return ObjectType.satellite;
            default:
                return ObjectType.planet;
        }
    }

    double _rightAscensionToDecimalDegrees(Map<String, dynamic>? rightAscension) {
        if (rightAscension == null) {
            return 0.0;
        }

        final bool negative = rightAscension['negative'] as bool? ?? false;
        final double hours = (rightAscension['hours'] as num?)?.toDouble() ?? 0.0;
        final double minutes = (rightAscension['minutes'] as num?)?.toDouble() ?? 0.0;
        final double seconds = (rightAscension['seconds'] as num?)?.toDouble() ?? 0.0;

        final double decimalHours = hours + (minutes / 60.0) + (seconds / 3600.0);
        final double decimalDegrees = decimalHours * 15.0;
        return negative ? -decimalDegrees : decimalDegrees;
    }

    double _declinationToDecimalDegrees(Map<String, dynamic>? declination) {
        if (declination == null) {
            return 0.0;
        }

        final bool negative = declination['negative'] as bool? ?? false;
        final double degrees = (declination['degrees'] as num?)?.toDouble() ?? 0.0;
        final double arcminutes = (declination['arcminutes'] as num?)?.toDouble() ?? 0.0;
        final double arcseconds = (declination['arcseconds'] as num?)?.toDouble() ?? 0.0;

        final double magnitude = degrees + (arcminutes / 60.0) + (arcseconds / 3600.0);
        return negative ? -magnitude : magnitude;
    }

    String _slugify(String value) {
        final normalized = value.toLowerCase().trim();
        final slug = normalized.replaceAll(RegExp(r'[^a-z0-9]+'), '-');
        return slug.replaceAll(RegExp(r'^-+|-+?$'), '').isEmpty ? normalized : slug.replaceAll(RegExp(r'^-+|-+$'), '');
    }

    Future<void> _replacePlanetCache(Database db, List<CelestialObjectModel> planets) async {
        final nowIso = DateTime.now().toIso8601String();
        await db.transaction((txn) async {
            await txn.delete(_planetCacheTable);
            for (final planet in planets) {
                await txn.insert(
                _planetCacheTable,
                planet.toSqlite(lastUpdatedIso: nowIso),
                conflictAlgorithm: ConflictAlgorithm.replace,
                );
            }
        });
    }

    /// Fetch APOD (Astronomy Picture of the Day) from NASA API for a specific date.
    /// Uses provided `apiKey` or falls back to DEMO_KEY. Returns the saved local path
    /// or null on failure.
    Future<String?> fetchAndSaveApodForDate(DateTime date, {String? apiKey}) async {
        final key = apiKey ?? 'DEMO_KEY';
        final dateStr = date.toUtc().toIso8601String().split('T').first; // YYYY-MM-DD
        final uri = Uri.parse('https://api.nasa.gov/planetary/apod').replace(queryParameters: {
            'api_key': key,
            'date': dateStr,
        });

        try {
            final resp = await _httpClient.get(uri).timeout(const Duration(seconds: 10));
            if (resp.statusCode < 200 || resp.statusCode >= 300) return null;

            final decoded = jsonDecode(resp.body) as Map<String, dynamic>?;
            if (decoded == null) return null;

            // APOD may return 'media_type' == 'image' or 'video'. We only handle images.
            if ((decoded['media_type'] as String?)?.toLowerCase() != 'image') return null;

            final imageUrl = decoded['hdurl'] as String? ?? decoded['url'] as String?;
            if (imageUrl == null) return null;

            final imageResp = await _httpClient.get(Uri.parse(imageUrl)).timeout(const Duration(seconds: 15));
            if (imageResp.statusCode < 200 || imageResp.statusCode >= 300) return null;

            final ext = p.extension(Uri.parse(imageUrl).path).isEmpty ? '.jpg' : p.extension(Uri.parse(imageUrl).path);
            final filename = 'apod-$dateStr$ext';
            
            // Use app cache directory for reliable path
            final cacheDir = await getApplicationCacheDirectory();
            final apodDir = Directory(p.join(cacheDir.path, 'apod'));
            if (!await apodDir.exists()) await apodDir.create(recursive: true);
            
            final file = File(p.join(apodDir.path, filename));
            await file.writeAsBytes(imageResp.bodyBytes);

            return file.path;
        } catch (e) {
            return null;
        }
    }
}
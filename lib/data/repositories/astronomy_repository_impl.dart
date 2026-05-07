import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show FlutterError, debugPrint, kDebugMode;
import 'package:flutter/services.dart' show rootBundle;
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:http/http.dart' as http;
import 'package:ntp/ntp.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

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
        final key = apiKey ?? dotenv.env['NASA_API_KEY'] ?? 'DEMO_KEY';
        final dateStr = date.toUtc().toIso8601String().split('T').first; // YYYY-MM-DD
        // Use app cache directory for reliable path
        final cacheDir = await getApplicationCacheDirectory();
        final apodDir = Directory(p.join(cacheDir.path, 'apod'));
        if (!await apodDir.exists()) await apodDir.create(recursive: true);

        // Output image path (thumbnail or original image)
        final imageExt = '.jpg';
        final imageFilename = 'apod-$dateStr$imageExt';
        final imageFile = File(p.join(apodDir.path, imageFilename));

        // Cache hit: reuse the file if already downloaded today.
        if (await imageFile.exists() && (await imageFile.length()) > 0) {
            if (kDebugMode) {
                debugPrint('APOD cache hit: ${imageFile.path}');
            }
            return imageFile.path;
        }

        final uri = Uri.parse('https://api.nasa.gov/planetary/apod').replace(queryParameters: {
            'api_key': key,
            'date': dateStr,
            'thumbs': 'true',
        });

        try {
            final resp = await _httpClient.get(uri).timeout(const Duration(seconds: 10));
            if (resp.statusCode < 200 || resp.statusCode >= 300) return null;

            final decoded = jsonDecode(resp.body) as Map<String, dynamic>?;
            if (decoded == null) return null;

            // APOD may return 'media_type' == 'image' or 'video'.
            final mediaType = (decoded['media_type'] as String?)?.toLowerCase();
            final sourceUrl = decoded['hdurl'] as String? ?? decoded['url'] as String?;
            final thumbnailUrl = decoded['thumbnail_url'] as String?;
            if (mediaType == null || (sourceUrl == null && thumbnailUrl == null)) return null;

            if (mediaType == 'image') {
                if (sourceUrl == null) return null;
                if (kDebugMode) {
                    debugPrint('APOD image: downloading $sourceUrl');
                }
                final imageResp = await _httpClient.get(Uri.parse(sourceUrl)).timeout(const Duration(seconds: 15));
                if (imageResp.statusCode < 200 || imageResp.statusCode >= 300) return null;
                await imageFile.writeAsBytes(imageResp.bodyBytes);
                return imageFile.path;
            }

            // Handle videos: try to obtain an image thumbnail.

            if (thumbnailUrl != null && thumbnailUrl.isNotEmpty) {
                if (kDebugMode) {
                    debugPrint('APOD video: trying thumbnail_url');
                }
                final thumbResp = await _httpClient.get(Uri.parse(thumbnailUrl)).timeout(const Duration(seconds: 15));
                if (thumbResp.statusCode >= 200 && thumbResp.statusCode < 300) {
                    await imageFile.writeAsBytes(thumbResp.bodyBytes);
                    return imageFile.path;
                }
            }

            // If it's a YouTube link, construct the standard thumbnail URL (no ffmpeg needed).
            if (sourceUrl != null && _isYouTubeUrl(sourceUrl)) {
                if (kDebugMode) {
                    debugPrint('APOD video: trying YouTube thumbnails');
                }
                final thumbUrls = _youtubeThumbnailUrlsFrom(sourceUrl);
                for (final thumbUrl in thumbUrls) {
                    final thumbResp = await _httpClient.get(Uri.parse(thumbUrl)).timeout(const Duration(seconds: 15));
                    if (thumbResp.statusCode >= 200 && thumbResp.statusCode < 300) {
                        await imageFile.writeAsBytes(thumbResp.bodyBytes);
                        return imageFile.path;
                    }
                }
                return null;
            }

            // If the video URL points directly to a downloadable file, extract a frame directly from the URL.
            if (sourceUrl != null && _isDirectVideoUrl(sourceUrl)) {
                try {
                    if (kDebugMode) {
                        debugPrint('APOD video: extracting frame from URL');
                    }
                    final ok = await _extractFrameFromUrlWithFfmpeg(sourceUrl, imageFile.path);
                    if (ok) return imageFile.path;
                    return null;
                } on ProcessException {
                    return null;
                } catch (e) {
                    return null;
                }
            }

            // Unknown video host (e.g., Vimeo, embedded players) — we skip extracting thumbnail for now.
            return null;
        } catch (e) {
            return null;
        }
    }

    bool _isYouTubeUrl(String url) {
        final lower = url.toLowerCase();
        return lower.contains('youtube.com') || lower.contains('youtu.be');
    }

    String? _youtubeVideoId(String url) {
        try {
            final uri = Uri.parse(url);
            if (uri.host.contains('youtu.be')) {
                final segs = uri.pathSegments;
                if (segs.isNotEmpty) return segs.last;
            }
            if (uri.host.contains('youtube.com')) {
                // look for v= query param
                final v = uri.queryParameters['v'];
                if (v != null && v.isNotEmpty) return v;
                // embed url
                final segs = uri.pathSegments;
                if (segs.contains('embed')) {
                    final idx = segs.indexOf('embed');
                    if (idx + 1 < segs.length) return segs[idx + 1];
                }
            }
        } catch (_) {}
        return null;
    }

    List<String> _youtubeThumbnailUrlsFrom(String url) {
        final id = _youtubeVideoId(url);
        if (id == null) return <String>[];
        return <String>[
            'https://img.youtube.com/vi/$id/maxresdefault.jpg',
            'https://img.youtube.com/vi/$id/hqdefault.jpg',
            'https://img.youtube.com/vi/$id/mqdefault.jpg',
        ];
    }

    bool _isDirectVideoUrl(String url) {
        final ext = p.extension(Uri.parse(url).path).toLowerCase();
        const allowed = {'.mp4', '.mov', '.webm', '.m4v', '.ogg', '.ogv'};
        return allowed.contains(ext);
    }

    Future<bool> _extractFrameFromUrlWithFfmpeg(String videoUrl, String outputImagePath) async {
        try {
            if (Platform.isAndroid || Platform.isIOS) {
                if (kDebugMode) {
                    debugPrint('APOD ffmpeg: using ffmpeg_kit_flutter_new');
                }
                final session = await FFmpegKit.execute(
                    '-y -ss 00:00:01.000 -i "$videoUrl" -vframes 1 "$outputImagePath"',
                );
                final rc = await session.getReturnCode();
                if (rc == null || !ReturnCode.isSuccess(rc)) {
                    if (kDebugMode) {
                        final output = await session.getOutput();
                        debugPrint('APOD ffmpeg failed: $output');
                    }
                    return false;
                }
            } else {
                // Seek to 1 second and extract one frame
                final result = await Process.run('ffmpeg', [
                    '-y',
                    '-ss',
                    '00:00:01.000',
                    '-i',
                    videoUrl,
                    '-vframes',
                    '1',
                    outputImagePath,
                ]);

                if (result.exitCode != 0) {
                    return false;
                }
            }

            final outFile = File(outputImagePath);
            return await outFile.exists() && (await outFile.length()) > 0;
        } on ProcessException {
            return false;
        }
    }
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show FlutterError, compute, debugPrint, kDebugMode;
import 'package:flutter/services.dart' show rootBundle;
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:http/http.dart' as http;
import 'package:ntp/ntp.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:astronomia/astronomia.dart';
import 'package:astronomia/planetposition.dart' as planet;
import 'package:astronomia/solar.dart' as solar;
import 'package:astronomia/moonposition.dart' as moon;
import 'package:astronomia/illum.dart' as illum;

import '../../domain/entities/celestial_object.dart';
import '../../domain/entities/enums.dart';
import '../../domain/repositories/i_astronomy_repository.dart';
import '../../domain/repositories/i_time_repository.dart';
import '../models/celestial_object_model.dart';

class AstronomyRepositoryImpl implements IAstronomyRepository, ITimeRepository {
    AstronomyRepositoryImpl({
        http.Client? httpClient,
    }) : _httpClient = httpClient ?? http.Client();

    static const String _starsAssetPath = 'assets/stars.json';

    final http.Client _httpClient;

    /// Loads stars from assets and planets from API/cache, then merges them.
    @override
    Future<List<CelestialObject>> getSkyObjects({
        required double latitude,
        required double longitude,
    }) async {
        final trueNtpTime = await getAccurateNetworkTime();
        final stars = await _loadStaticStarsFromAssets();
        final planets = _calculateLivePlanets(trueNtpTime);

        return <CelestialObject>[...stars, ...planets];
    }

    /// Loads stars from assets and live solar system bodies using device time only.
    /// Intended for catalog/search use without location or NTP.
    Future<List<CelestialObject>> getCatalogObjects({DateTime? time}) async {
        final stars = await _loadStaticStarsFromAssets();
        final planets = _calculateLivePlanets(time ?? DateTime.now().toUtc());
        return <CelestialObject>[...stars, ...planets];
    }

    @override
    Future<DateTime> getAccurateNetworkTime() async {
        try {
            return await NTP.now().timeout(const Duration(seconds: 6));
        } catch (error) {
            if (kDebugMode) {
                debugPrint('NTP lookup failed, using device time: $error');
            }
            return DateTime.now().toUtc();
        }
    }
    
    Future<List<CelestialObject>> _loadStaticStarsFromAssets() async {
        try {
            final raw = await rootBundle.loadString(_starsAssetPath);
            // Parse the JSON in a background isolate to avoid blocking the UI
            return await compute(_parseStarsJson, raw);
        } on FlutterError catch (e) {
            throw Exception('Failed to load stars asset: ${e.message}');
        }
    }

    /// Top-level function for use with compute() — runs in a background isolate.
    static List<CelestialObject> _parseStarsJson(String raw) {
        final decoded = jsonDecode(raw);
        if (decoded is! List) {
            throw const FormatException('assets/stars.json must contain a JSON array');
        }
        return decoded
            .cast<Map<String, dynamic>>()
            .map(CelestialObjectModel.fromJson)
            .toList(growable: false);
    }

    ({double ra, double dec, double r, double delta, double phaseAngle}) _getPlanetRaDec(double jd, int planetIndex) {
        final earthPos = planet.Planet(planet.planetEarth).position(jd);
        final pPos = planet.Planet(planetIndex).position(jd);

        final xE = earthPos.range * math.cos(earthPos.lat) * math.cos(earthPos.lon);
        final yE = earthPos.range * math.cos(earthPos.lat) * math.sin(earthPos.lon);
        final zE = earthPos.range * math.sin(earthPos.lat);

        final xP = pPos.range * math.cos(pPos.lat) * math.cos(pPos.lon);
        final yP = pPos.range * math.cos(pPos.lat) * math.sin(pPos.lon);
        final zP = pPos.range * math.sin(pPos.lat);

        final x = xP - xE;
        final y = yP - yE;
        final z = zP - zE;

        final delta = math.sqrt(x * x + y * y + z * z);

        final lon = math.atan2(y, x);
        final lat = math.atan2(z, math.sqrt(x * x + y * y));

        final eps = meanObliquity(jd);
        final eq = eclToEq(lon, lat, math.sin(eps), math.cos(eps));
        
        final r = pPos.range;
        final R = earthPos.range;
        final cosPhase = ((delta * delta) + (r * r) - (R * R)) / (2 * delta * r);
        final phaseAngle = math.acos(cosPhase.clamp(-1.0, 1.0));

        return (ra: eq.ra, dec: eq.dec, r: r, delta: delta, phaseAngle: phaseAngle);
    }

    /// Offline math engine using the VSOP87 algorithm
    List<CelestialObject> _calculateLivePlanets(DateTime time) {
        // Convert standard time to Julian Day (The math standard for astronomy)
        // Ensure time is UTC for accurate calculation
        final utcTime = time.toUtc();
        final double fractionOfDay = (utcTime.hour + (utcTime.minute / 60.0) + (utcTime.second / 3600.0)) / 24.0;
        final double jd = calendarGregorianToJD(
            utcTime.year,
            utcTime.month,
            utcTime.day + fractionOfDay,
        );

        final List<CelestialObject> liveObjects = [];

        // --- SUN ---
        // Calculate Apparent Equatorial Coordinates (Right Ascension & Declination)
        final sunEq = solar.apparentEquatorial(jd);
        liveObjects.add(CelestialObjectModel(
            id: 'sun',
            name: 'Sun',
            type: ObjectType.star,
            rightAscension: toDeg(sunEq.ra), 
            declination: toDeg(sunEq.dec),   
            distanceLy: 0.0000158,
            magnitude: -26.74, 
            spectralType: 'G2V',
            colorIndex: 0.656,
            designation: 'Sol',
        ));

        // --- MOON ---
        final moonPos = moon.position(jd);
        final moonEps = meanObliquity(jd);
        final moonEq = eclToEq(moonPos.lon, moonPos.lat, math.sin(moonEps), math.cos(moonEps));
        liveObjects.add(CelestialObjectModel(
            id: 'moon',
            name: 'Moon',
            type: ObjectType.satellite,
            rightAscension: toDeg(moonEq.ra),
            declination: toDeg(moonEq.dec),
            magnitude: -12.6, 
            distanceLy: moonPos.delta / 9460730472580.0, // Convert km to Light Years
            spectralType: 'Rocky Satellite',
            colorIndex: 0.8,
        ));

        // --- PLANETS ---
        // Astronomia provides the VSOP87 datasets for all planets.
        // We calculate their heliocentric position, convert to Geocentric Equatorial, and get dynamic magnitudes.
        
        String getPlanetType(int planetIndex) {
            switch (planetIndex) {
                case planet.planetMercury:
                case planet.planetVenus:
                case planet.planetMars:
                    return 'Terrestrial Planet';
                case planet.planetJupiter:
                case planet.planetSaturn:
                    return 'Gas Giant';
                case planet.planetUranus:
                case planet.planetNeptune:
                    return 'Ice Giant';
                default:
                    return 'Planet';
            }
        }
        void addPlanet(String id, String name, int planetIndex) {
            final data = _getPlanetRaDec(jd, planetIndex);
            
            double mag = 0.0;
            switch (planetIndex) {
                case planet.planetMercury:
                    mag = illum.magnitudeMercury(data.r, data.delta, data.phaseAngle);
                    break;
                case planet.planetVenus:
                    mag = illum.magnitudeVenus(data.r, data.delta, data.phaseAngle);
                    break;
                case planet.planetMars:
                    mag = illum.magnitudeMars(data.r, data.delta, data.phaseAngle);
                    break;
                case planet.planetJupiter:
                    mag = illum.magnitudeJupiter(data.r, data.delta);
                    break;
                case planet.planetSaturn:
                    // Using 0.4 for ring inclination and 0 for deltaU for a rough dynamic approximation
                    mag = illum.magnitudeSaturn(data.r, data.delta, 0.4, 0.0);
                    break;
                case planet.planetUranus:
                    mag = illum.magnitudeUranus(data.r, data.delta);
                    break;
                case planet.planetNeptune:
                    mag = illum.magnitudeNeptune(data.r, data.delta);
                    break;
            }

            liveObjects.add(CelestialObjectModel(
                id: id,
                name: name,
                type: ObjectType.planet,
                rightAscension: toDeg(data.ra),
                declination: toDeg(data.dec),
                magnitude: mag,
                distanceLy: data.delta * 0.0000158125, // Convert AU to Light Years
                spectralType: getPlanetType(planetIndex),
            ));
        }
        
        addPlanet('mercury', 'Mercury', planet.planetMercury);
        addPlanet('venus', 'Venus', planet.planetVenus);
        addPlanet('mars', 'Mars', planet.planetMars);
        addPlanet('jupiter', 'Jupiter', planet.planetJupiter);
        addPlanet('saturn', 'Saturn', planet.planetSaturn);
        addPlanet('uranus', 'Uranus', planet.planetUranus);
        addPlanet('neptune', 'Neptune', planet.planetNeptune);

        return liveObjects;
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
            final sourceUrl = decoded['url'] as String? ?? decoded['hdurl'] as String?;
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

import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

Future<void> main() async {
  final client = http.Client();
  try {
    final outDir = Directory(p.join(Directory.current.path, 'assets', 'fetched_images'));
    if (!await outDir.exists()) await outDir.create(recursive: true);

    final now = DateTime.now().toUtc();
    final dates = List.generate(3, (i) => now.subtract(Duration(days: i)));
    final apiKey = Platform.environment['NASA_API_KEY'] ?? 'DEMO_KEY';

    for (final d in dates) {
      final dateStr = d.toIso8601String().split('T').first;
      final uri = Uri.parse('https://api.nasa.gov/planetary/apod').replace(queryParameters: {
        'api_key': apiKey,
        'date': dateStr,
        'thumbs': 'true',
      });

      print('Fetching APOD for $dateStr...');
      try {
        final resp = await client.get(uri).timeout(Duration(seconds: 10));
        if (resp.statusCode < 200 || resp.statusCode >= 300) {
          print('  APOD request failed: ${resp.statusCode}');
          continue;
        }
        final decoded = jsonDecode(resp.body) as Map<String, dynamic>?;
        if (decoded == null) continue;
        final mediaType = (decoded['media_type'] as String?)?.toLowerCase();
        final sourceUrl = decoded['url'] as String? ?? decoded['hdurl'] as String?;
        final thumbnailUrl = decoded['thumbnail_url'] as String?;

        if (mediaType == 'image') {
          if (sourceUrl == null) continue;
          final imageResp = await client.get(Uri.parse(sourceUrl)).timeout(Duration(seconds: 15));
          if (imageResp.statusCode < 200 || imageResp.statusCode >= 300) {
            print('  Image download failed: ${imageResp.statusCode}');
            continue;
          }

          final ext = p.extension(Uri.parse(sourceUrl).path).isEmpty ? '.jpg' : p.extension(Uri.parse(sourceUrl).path);
          final filename = 'apod-$dateStr$ext';
          final file = File(p.join(outDir.path, filename));
          await file.writeAsBytes(imageResp.bodyBytes);
          print('  Saved: assets/fetched_images/$filename');
          continue;
        }

        // Video: try thumbnail_url first
        if (thumbnailUrl != null && thumbnailUrl.isNotEmpty) {
          final imageResp = await client.get(Uri.parse(thumbnailUrl)).timeout(Duration(seconds: 15));
          if (imageResp.statusCode >= 200 && imageResp.statusCode < 300) {
            final filename = 'apod-$dateStr.jpg';
            final file = File(p.join(outDir.path, filename));
            await file.writeAsBytes(imageResp.bodyBytes);
            print('  Saved: assets/fetched_images/$filename');
            continue;
          }
        }

        // Video: if direct video URL, download and extract a frame using ffmpeg
        if (sourceUrl != null) {
          final ext = p.extension(Uri.parse(sourceUrl).path).toLowerCase();
          const allowed = {'.mp4', '.mov', '.webm', '.m4v', '.ogg', '.ogv'};
          if (allowed.contains(ext)) {
            final videoFile = File(p.join(outDir.path, 'apod-$dateStr$ext'));
            final videoResp = await client.get(Uri.parse(sourceUrl)).timeout(Duration(seconds: 30));
            if (videoResp.statusCode < 200 || videoResp.statusCode >= 300) {
              print('  Video download failed: ${videoResp.statusCode}');
              continue;
            }
            await videoFile.writeAsBytes(videoResp.bodyBytes);

            final outputImage = File(p.join(outDir.path, 'apod-$dateStr.jpg'));
            final result = await Process.run('ffmpeg', [
              '-y',
              '-i',
              videoFile.path,
              '-ss',
              '00:00:01.000',
              '-vframes',
              '1',
              outputImage.path,
            ]);
            if (result.exitCode == 0) {
              print('  Saved: assets/fetched_images/${p.basename(outputImage.path)}');
              continue;
            }
            print('  ffmpeg failed: ${result.exitCode}');
          }
        }

        print('  APOD for $dateStr is not an image');
      } catch (e) {
        print('  Error fetching APOD for $dateStr: $e');
      }
    }

    // Also fetch a Wikimedia thumbnail for ISS for convenience
    final issQuery = Uri.parse('https://en.wikipedia.org/w/api.php').replace(queryParameters: {
      'action': 'query',
      'titles': 'International Space Station',
      'prop': 'pageimages',
      'format': 'json',
      'pithumbsize': '1000',
      'origin': '*',
    });
    print('Fetching ISS thumbnail...');
    try {
      final r = await client.get(issQuery).timeout(Duration(seconds: 10));
      final decoded = jsonDecode(r.body) as Map<String, dynamic>?;
      final pages = (decoded?['query'] as Map<String, dynamic>?)?['pages'] as Map<String, dynamic>?;
      String? thumbUrl;
      for (final page in pages?.values ?? []) {
        final thumb = (page as Map<String, dynamic>?)?['thumbnail'] as Map<String, dynamic>?;
        if (thumb != null && thumb['source'] is String) {
          thumbUrl = thumb['source'] as String;
          break;
        }
      }
      if (thumbUrl != null) {
        final imageResp = await client.get(Uri.parse(thumbUrl)).timeout(Duration(seconds: 15));
        final ext = p.extension(Uri.parse(thumbUrl).path).isEmpty ? '.jpg' : p.extension(Uri.parse(thumbUrl).path);
        final filename = 'iss$ext';
        final file = File(p.join(outDir.path, filename));
        await file.writeAsBytes(imageResp.bodyBytes);
        print('  Saved ISS thumbnail: assets/fetched_images/$filename');
      } else {
        print('  No thumbnail found for ISS');
      }
    } catch (e) {
      print('  Error fetching ISS thumbnail: $e');
    }
  } finally {
    client.close();
  }
}

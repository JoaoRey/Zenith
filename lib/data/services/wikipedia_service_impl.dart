import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/services/i_wikipedia_service.dart';

class WikipediaServiceImpl implements IWikipediaService {
  final http.Client _httpClient;

  WikipediaServiceImpl({http.Client? httpClient}) : _httpClient = httpClient ?? http.Client();

  @override

  Future<({String summary, String? imageUrl})?> getSummary(String queryName) async {
        final candidates = _buildCandidateTitles(queryName);
    
    // Check cache first
    final cacheDir = await getApplicationCacheDirectory();
    final wikiDir = Directory(p.join(cacheDir.path, 'wikipedia'));
    if (!await wikiDir.exists()) await wikiDir.create(recursive: true);

    final safeFilename = queryName.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
    final cacheFile = File(p.join(wikiDir.path, '$safeFilename.json'));

    if (await cacheFile.exists()) {
        try {
            final content = await cacheFile.readAsString();
            final decoded = jsonDecode(content);
            if (decoded['extract'] != null) {
                                _fetchAndCacheForCandidates(candidates, cacheFile).ignore();
                return (
                  summary: decoded['extract'] as String,
                  imageUrl: decoded['imageUrl'] as String?,
                );
            }
        } catch (_) {
            // Cache read error, proceed to network
        }
    }

    // No cache or cache invalid, wait for network
        return await _fetchAndCacheForCandidates(candidates, cacheFile);
  }

    List<String> _buildCandidateTitles(String queryName) {
        final normalized = queryName.trim();
        final key = normalized.toLowerCase();

        const overrides = <String, List<String>>{
            'mercury': ['Mercury (planet)'],
        };

        final candidates = <String>[normalized];
        final extra = overrides[key];
        if (extra != null) {
            for (final value in extra) {
                if (!candidates.contains(value)) {
                    candidates.add(value);
                }
            }
        }
        return candidates;
    }

    Future<({String summary, String? imageUrl})?> _fetchAndCacheForCandidates(
        List<String> titles,
        File cacheFile,
    ) async {
        for (final title in titles) {
            final result = await _fetchAndCache(title, cacheFile);
            if (result != null) {
                return result;
            }
        }
        return null;
    }

    Future<({String summary, String? imageUrl})?> _fetchAndCache(String title, File cacheFile) async {
    try {
                final normalizedTitle = Uri.encodeComponent(title);
                final uri = Uri.parse('https://en.wikipedia.org/api/rest_v1/page/summary/$normalizedTitle');
        final response = await _httpClient.get(uri).timeout(const Duration(seconds: 5));

        if (response.statusCode == 200) {
            final decoded = jsonDecode(response.body) as Map<String, dynamic>;
            final extract = decoded['extract'] as String?;
            final type = decoded['type'] as String?;
            
            // Check for thumbnail
            String? imageUrl;
            final thumbnail = decoded['thumbnail'];
            if (thumbnail is Map && thumbnail['source'] is String) {
                imageUrl = thumbnail['source'] as String;
            } else {
                final original = decoded['originalimage'];
                if (original is Map && original['source'] is String) {
                    imageUrl = original['source'] as String;
                }
            }
            
            // Avoid returning disambiguation page text
            if (extract != null && type != 'disambiguation') {
                await cacheFile.writeAsString(jsonEncode({
                    'extract': extract,
                    'imageUrl': imageUrl,
                }));
                return (summary: extract, imageUrl: imageUrl);
            }
        }
    } catch (_) {
        // Network error, return null
    }
    return null;
  }
}

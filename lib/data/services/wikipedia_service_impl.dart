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

  Future<String?> getSummary(String queryName) async {
    final normalizedTitle = Uri.encodeComponent(queryName);
    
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
                _fetchAndCache(normalizedTitle, cacheFile).ignore();
                return decoded['extract'] as String;
            }
        } catch (_) {
            // Cache read error, proceed to network
        }
    }

    // No cache or cache invalid, wait for network
    return await _fetchAndCache(normalizedTitle, cacheFile);
  }

  Future<String?> _fetchAndCache(String title, File cacheFile) async {
    try {
        final uri = Uri.parse('https://en.wikipedia.org/api/rest_v1/page/summary/$title');
        final response = await _httpClient.get(uri).timeout(const Duration(seconds: 5));

        if (response.statusCode == 200) {
            final decoded = jsonDecode(response.body) as Map<String, dynamic>;
            final extract = decoded['extract'] as String?;
            final type = decoded['type'] as String?;
            
            // Avoid returning disambiguation page text
            if (extract != null && type != 'disambiguation') {
                await cacheFile.writeAsString(jsonEncode({'extract': extract}));
                return extract;
            }
        }
    } catch (_) {
        // Network error, return null
    }
    return null;
  }
}

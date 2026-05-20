abstract class IWikipediaService {
  /// Fetches a Wikipedia summary and optional image URL for the given celestial object [queryName].
  /// Returns a record with summary and imageUrl, or null if offline/unavailable.
  Future<({String summary, String? imageUrl})?> getSummary(String queryName);
}

abstract class IWikipediaService {
  /// Fetches a Wikipedia summary and optional image URL for the given celestial object [queryName].
  /// Returns a record with summary, imageUrl, and optional cached imagePath,
  /// or null if offline/unavailable.
  Future<({String summary, String? imageUrl, String? imagePath})?> getSummary(String queryName);
}

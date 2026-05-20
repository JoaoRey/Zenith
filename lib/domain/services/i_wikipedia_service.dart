abstract class IWikipediaService {
  /// Fetches a Wikipedia summary for the given celestial object [queryName].
  /// Returns a rich text summary or null if offline/unavailable.
  Future<String?> getSummary(String queryName);
}

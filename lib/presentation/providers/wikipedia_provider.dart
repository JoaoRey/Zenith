import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/services/wikipedia_service_impl.dart';
import '../../domain/services/i_wikipedia_service.dart';

final wikipediaServiceProvider = Provider<IWikipediaService>((ref) {
  return WikipediaServiceImpl();
});

final wikipediaSummaryProvider = FutureProvider.family<({String summary, String? imageUrl, String? imagePath})?, ({String primary, String? fallback})>(
  (ref, query) async {
    final service = ref.read(wikipediaServiceProvider);
    final primary = query.primary.trim();
    final fallback = query.fallback?.trim();

    if (primary.isNotEmpty) {
      final primaryResult = await service.getSummary(primary);
      if (primaryResult != null) return primaryResult;
    }

    if (fallback != null && fallback.isNotEmpty && fallback != primary) {
      return await service.getSummary(fallback);
    }

    return null;
  },
);

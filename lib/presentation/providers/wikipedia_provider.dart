import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/services/wikipedia_service_impl.dart';
import '../../domain/services/i_wikipedia_service.dart';

final wikipediaServiceProvider = Provider<IWikipediaService>((ref) {
  return WikipediaServiceImpl();
});

final wikipediaSummaryProvider = FutureProvider.family<({String summary, String? imageUrl, String? imagePath})?, String>((ref, queryName) async {
  final service = ref.read(wikipediaServiceProvider);
  return await service.getSummary(queryName);
});

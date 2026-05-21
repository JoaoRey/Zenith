import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/services/sync_service_impl.dart';
import '../../domain/services/i_sync_service.dart';
import 'favorites_provider.dart';

final syncServiceProvider = Provider<ISyncService>((ref) {
  final firestore = FirebaseFirestore.instance;
  final favoritesRepository = ref.watch(favoritesRepositoryProvider);
  return SyncServiceImpl(ref, firestore, favoritesRepository);
});

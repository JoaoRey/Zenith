import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/repositories/i_favorites_repository.dart';
import '../../presentation/providers/favorites_provider.dart';
import '../../presentation/providers/settings_provider.dart';
import '../../domain/entities/celestial_object.dart';
import '../../domain/entities/enums.dart';
import '../../domain/services/i_sync_service.dart';
import '../../presentation/providers/auth_provider.dart';

class SyncServiceImpl implements ISyncService {
  SyncServiceImpl(this.ref, this.firestore, this.favoritesRepository);

  final Ref ref;
  final FirebaseFirestore firestore;
  final IFavoritesRepository favoritesRepository;

  @override
  /// Pushes local anonymous data to Firestore (used on Registration or first-time Google Sign In)
  Future<void> pushLocalDataToCloud(String uid) async {
    final batch = firestore.batch();
    final userRef = firestore.collection('users').doc(uid);

    // 1. Push settings
    batch.set(
      userRef,
      {
        'settings': {
          'hapticFeedback': ref.read(hapticFeedbackProvider),
          'constellationLabels': ref.read(constellationLabelsProvider),
          'frameRate': ref.read(frameRateProvider),
        }
      },
      SetOptions(merge: true),
    );

    // 2. Push favorites
    final localFavorites = await favoritesRepository.fetchFavorites();
    final favoritesRef = userRef.collection('favorites');
    
    for (final fav in localFavorites) {
      batch.set(favoritesRef.doc(fav.id), {
        'id': fav.id,
        'name': fav.name,
        'type': _typeToString(fav.type),
        'rightAscension': fav.rightAscension,
        'declination': fav.declination,
        'magnitude': fav.magnitude,
      });
    }

    await batch.commit();
  }

  @override
  /// Pulls remote data from Firestore to override local data (used on Login)
  Future<void> pullCloudDataToLocal(String uid) async {
    final userDoc = await firestore.collection('users').doc(uid).get();

    // 1. Pull settings
    if (userDoc.exists && userDoc.data()!.containsKey('settings')) {
      final settings = userDoc.data()!['settings'] as Map<String, dynamic>;
      if (settings.containsKey('hapticFeedback')) {
        ref.read(hapticFeedbackProvider.notifier).toggle(settings['hapticFeedback'] as bool);
      }
      if (settings.containsKey('constellationLabels')) {
        ref.read(constellationLabelsProvider.notifier).toggle(settings['constellationLabels'] as bool);
      }
      if (settings.containsKey('frameRate')) {
        ref.read(frameRateProvider.notifier).set(settings['frameRate'] as int);
      }
    }

    // 2. Pull favorites
    final favoritesSnapshot = await firestore.collection('users').doc(uid).collection('favorites').get();
    
    // Wipe local SQLite favorites
    await favoritesRepository.clearFavorites();
    
    // Insert remote favorites
    for (final doc in favoritesSnapshot.docs) {
      final data = doc.data();
      final obj = CelestialObject(
        id: data['id'] as String,
        name: data['name'] as String,
        type: _parseType(data['type'] as String),
        rightAscension: (data['rightAscension'] as num).toDouble(),
        declination: (data['declination'] as num).toDouble(),
        magnitude: (data['magnitude'] as num).toDouble(),
      );
      await favoritesRepository.addFavorite(obj);
    }
    
    // Refresh the Riverpod favorites state to show in UI
    await ref.read(favoritesControllerProvider.notifier).refreshFavorites();
  }

  @override
  /// Clears local data (used on Logout)
  Future<void> clearLocalData() async {
    // 1. Reset Settings
    resetSettingsToDefaults(ref);
    
    // 2. Wipe Favorites
    await favoritesRepository.clearFavorites();
    ref.read(favoritesControllerProvider.notifier).clearLocalState();
  }

  @override
  /// Handles syncing for Google Auth (determines if push or pull is needed)
  Future<void> handleGoogleAuthSync(String uid) async {
    final userDoc = await firestore.collection('users').doc(uid).get();
    
    // If user has settings or favorites stored in cloud, treat as Login (Pull)
    if (userDoc.exists && userDoc.data()!.containsKey('settings')) {
      await pullCloudDataToLocal(uid);
    } else {
      // Treat as new account Registration (Push)
      await pushLocalDataToCloud(uid);
    }
  }

  @override
  /// Syncs a single setting to the cloud if the user is logged in
  Future<void> syncSetting(String key, dynamic value) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return;

    await firestore.collection('users').doc(user.id).set({
      'settings': { key: value }
    }, SetOptions(merge: true));
  }

  @override
  /// Syncs an added favorite to the cloud if the user is logged in
  Future<void> syncFavoriteAdded(CelestialObject fav) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return;

    await firestore
        .collection('users')
        .doc(user.id)
        .collection('favorites')
        .doc(fav.id)
        .set({
          'id': fav.id,
          'name': fav.name,
          'type': _typeToString(fav.type),
          'rightAscension': fav.rightAscension,
          'declination': fav.declination,
          'magnitude': fav.magnitude,
        });
  }

  @override
  /// Syncs a removed favorite to the cloud if the user is logged in
  Future<void> syncFavoriteRemoved(String id) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return;

    await firestore
        .collection('users')
        .doc(user.id)
        .collection('favorites')
        .doc(id)
        .delete();
  }

  ObjectType _parseType(String typeStr) {
    switch (typeStr.toLowerCase()) {
      case 'planet':
        return ObjectType.planet;
      case 'star':
        return ObjectType.star;
      case 'satellite':
        return ObjectType.satellite;
      case 'constellation':
        return ObjectType.constellation;
      default:
        return ObjectType.star;
    }
  }

  String _typeToString(ObjectType type) {
    switch (type) {
      case ObjectType.planet:
        return 'planet';
      case ObjectType.star:
        return 'star';
      case ObjectType.satellite:
        return 'satellite';
      case ObjectType.constellation:
        return 'constellation';
    }
  }
}

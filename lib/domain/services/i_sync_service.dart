import '../entities/celestial_object.dart';

abstract class ISyncService {
  /// Pushes local anonymous data to Firestore (used on Registration or first-time Google Sign In)
  Future<void> pushLocalDataToCloud(String uid);

  /// Pulls remote data from Firestore to override local data (used on Login)
  Future<void> pullCloudDataToLocal(String uid);

  /// Clears local data (used on Logout)
  Future<void> clearLocalData();

  /// Handles syncing for Google Auth (determines if push or pull is needed)
  Future<void> handleGoogleAuthSync(String uid);

  /// Syncs a single setting to the cloud if the user is logged in
  Future<void> syncSetting(String key, dynamic value);

  /// Syncs an added favorite to the cloud if the user is logged in
  Future<void> syncFavoriteAdded(CelestialObject fav);

  /// Syncs a removed favorite to the cloud if the user is logged in
  Future<void> syncFavoriteRemoved(String id);
}

import '../../domain/entities/observation_log.dart';

class ObservationLogModel extends ObservationLog {
    ObservationLogModel({
        required super.id,
        required super.userId,
        required super.targetId,
        required super.timestamp,
        required super.latitude,
        required super.longitude,
        required super.notes,
        required super.isSynced,
    });

    // --- 1. LOCAL SQLITE MAPPINGS --- //

    factory ObservationLogModel.fromSqlite(Map<String, dynamic> map) {
        return ObservationLogModel(
        id: map['id'] as String,
        userId: map['userId'] as String,
        targetId: map['targetId'] as String,
        timestamp: DateTime.parse(map['timestamp'] as String),
        latitude: (map['latitude'] as num).toDouble(),
        longitude: (map['longitude'] as num).toDouble(),
        notes: map['notes'] as String,
        isSynced: (map['isSynced'] as int) == 1,
        );
    }

    Map<String, dynamic> toSqlite() {
        return {
        'id': id,
        'userId': userId,
        'targetId': targetId,
        'timestamp': timestamp.toIso8601String(),
        'latitude': latitude,
        'longitude': longitude,
        'notes': notes,
        'isSynced': isSynced ? 1 : 0, 
        };
    }

    // --- 2. CLOUD FIRESTORE REST MAPPINGS --- //

    factory ObservationLogModel.fromFirestore(Map<String, dynamic> json) {
        final fields = json['fields'] ?? {};
        return ObservationLogModel(
        // Firestore REST returns the full document path as 'name'
        id: json['name']?.split('/').last ?? '', 
        userId: fields['userId']?['stringValue'] ?? '',
        targetId: fields['targetId']?['stringValue'] ?? '',
        timestamp: DateTime.parse(fields['timestamp']?['timestampValue'] ?? DateTime.now().toIso8601String()),
        latitude: (fields['latitude']?['doubleValue'] ?? 0.0).toDouble(),
        longitude: (fields['longitude']?['doubleValue'] ?? 0.0).toDouble(),
        notes: fields['notes']?['stringValue'] ?? '',
        isSynced: true,
        );
    }

    Map<String, dynamic> toFirestore() {
        return {
        'fields': {
            'userId': {'stringValue': userId},
            'targetId': {'stringValue': targetId},
            'timestamp': {'timestampValue': timestamp.toUtc().toIso8601String()},
            'latitude': {'doubleValue': latitude},
            'longitude': {'doubleValue': longitude},
            'notes': {'stringValue': notes},
            // Note: no need to send isSynced to the cloud
        }
        };
    }
}
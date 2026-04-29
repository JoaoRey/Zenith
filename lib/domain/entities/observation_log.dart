class ObservationLog {
    final String id;
    final String userId;
    final String targetId;
    final DateTime timestamp;
    final double latitude;
    final double longitude;
    final String notes;
    final bool isSynced;

    ObservationLog({
        required this.id,
        required this.userId,
        required this.targetId,
        required this.timestamp,
        required this.latitude,
        required this.longitude,
        required this.notes,
        required this.isSynced,
    });
}
class LocalSkyPosition {
    final double altitude; // Degrees (-90 to +90)
    final double azimuth;  // Degrees (0 to 360)

    LocalSkyPosition({
        required this.altitude,
        required this.azimuth,
    });
}
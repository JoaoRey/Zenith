import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ntp/ntp.dart';
import 'package:geolocator/geolocator.dart';

import '../widgets/zenith_snackbar.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/celestial_object.dart';
import '../providers/auth_provider.dart';
import '../providers/sync_provider.dart';
import '../providers/favorites_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/sky_view_controller.dart';
import 'favorites_screen.dart';
import 'login_screen.dart';
import 'register_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key, this.onOpenSkyObject});

  final ValueChanged<CelestialObject>? onOpenSkyObject;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _isOnline = false;
  late Timer _connectivityTimer;
  
  double _userLat = 41.1784; // Fallback FEUP
  double _userLon = -8.5980;
  bool _isUsingFallbackLocation = true;
  Duration _ntpTimeOffset = Duration.zero;
  bool _isLoadingTelemetry = true;

  @override
  void initState() {
    super.initState();
    _checkConnectivity();
    _connectivityTimer = Timer.periodic(const Duration(seconds: 3), (_) => _checkConnectivity());
    _fetchTelemetry();
  }

  Future<void> _fetchTelemetry() async {
    Duration ntpOffset = Duration.zero;
    try {
      ntpOffset = Duration(milliseconds: await NTP.getNtpOffset(
        localTime: DateTime.now(),
        lookUpAddress: 'time.google.com',
      ));
    } catch (_) {}

    double lat = 41.1784;
    double lon = -8.5980;
    bool usingFallback = true;
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (serviceEnabled) {
        LocationPermission permission = await Geolocator.checkPermission();
        if (permission != LocationPermission.denied && permission != LocationPermission.deniedForever) {
          Position position = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 5))
          );
          lat = position.latitude;
          lon = position.longitude;
          usingFallback = false;
        }
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        _userLat = lat;
        _userLon = lon;
        _isUsingFallbackLocation = usingFallback;
        _ntpTimeOffset = ntpOffset;
        _isLoadingTelemetry = false;
      });
    }
  }

  Future<void> _checkConnectivity() async {
    bool hasConnection = false;
    try {
      final result = await InternetAddress.lookup('example.com');
      if (result.isNotEmpty && result[0].rawAddress.isNotEmpty) {
        hasConnection = true;
      }
    } catch (_) {
      hasConnection = false;
    }
    
    if (mounted && _isOnline != hasConnection) {
      setState(() => _isOnline = hasConnection);
    }
  }

  @override
  void dispose() {
    _connectivityTimer.cancel();
    super.dispose();
  }

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A2235),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Sign Out', style: TextStyle(color: Colors.white)),
        content: Text('Are you sure you want to sign out?', style: TextStyle(color: Colors.white.withValues(alpha: 0.7))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: TextStyle(color: Colors.white.withValues(alpha: 0.5)))),
          TextButton(onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign Out', style: TextStyle(color: Color(0xFFFF6B6B)))),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(syncServiceProvider).clearLocalData();
      await ref.read(authRepositoryProvider).signOut();
    }
  }

  void _openFavorites() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FavoritesScreen(
          onSelectObject: (object) {
            widget.onOpenSkyObject?.call(object);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final favoritesState = ref.watch(favoritesControllerProvider);
    final hapticFeedback = ref.watch(hapticFeedbackProvider);
    final constellationLabels = ref.watch(constellationLabelsProvider);
    final frameRate = ref.watch(frameRateProvider);
    final favoritesCount = favoritesState.value?.length ?? 0;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0F1A),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Zenith',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 24, fontStyle: FontStyle.italic),
              ),
              const SizedBox(height: 6),
              Text(
                'SETTINGS',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.4), letterSpacing: 3, fontSize: 11),
              ),
              const SizedBox(height: 24),

              // User profile card or authentication section
              if (user != null) ...[
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withValues(alpha: 0.06),
                        const Color(0xFF78DFFF).withValues(alpha: 0.06),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFF78DFFF).withValues(alpha: 0.16)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF78DFFF), Color(0xFF6C63FF)],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF78DFFF).withValues(alpha: 0.18),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            _userInitial(user),
                            style: const TextStyle(
                              color: Color(0xFF060B15),
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _displayName(user),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                height: 1.1,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              user.email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.58), fontSize: 13),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                              ),
                              child: Text(
                                _formatCreatedAt(user.createdAt),
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.75),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
              ] else ...[
                // Authentication section when user is not logged in
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF78DFFF).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFF78DFFF).withValues(alpha: 0.2)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Save Your Progress',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Log in or register to save your favorites and preferences across devices.',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 14, height: 1.5),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const LoginScreen()),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF78DFFF),
                            foregroundColor: const Color(0xFF071018),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: const Text('Log In', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const RegisterScreen()),
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: const Color(0xFF78DFFF).withValues(alpha: 0.4)),
                            foregroundColor: const Color(0xFF78DFFF),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: const Text('Create Account', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                        ),
                      ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              try {
                                final user = await ref.read(authRepositoryProvider).signInWithGoogle();
                                if (user != null) {
                                  await ref.read(syncServiceProvider).handleGoogleAuthSync(user.id);
                                  if (!context.mounted) return;
                                  Navigator.of(context).popUntil((route) => route.isFirst);
                                }
                              } catch (e) {
                                if (!context.mounted) return;
                                final message = e.toString().replaceAll('Exception: ', '');
                                showZenithSnackBar(context, message, type: SnackBarType.error);
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFF071018),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            icon: const Icon(Icons.login),
                            label: const Text('Continue with Google', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
              ],

              _SectionCard(
                title: 'Favorites',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Keep your saved stars and planets organized in one place.',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.6), height: 1.5),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _openFavorites,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF78DFFF),
                          foregroundColor: const Color(0xFF071018),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.favorite),
                        label: Text(
                          favoritesCount == 0 ? 'View favorites' : 'View favorites ($favoritesCount)',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),


              _SectionCard(
                title: 'System Telemetry',
                child: _isLoadingTelemetry
                  ? const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(color: Color(0xFF78DFFF), strokeWidth: 2)))
                  : Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        _isUsingFallbackLocation ? Icons.location_off : Icons.gps_fixed,
                        color: _isUsingFallbackLocation ? Colors.orange : const Color(0xFF78DFFF),
                      ),
                      title: const Text('Observer Location', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        'Lat: ${_userLat.toStringAsFixed(4)}°, Lon: ${_userLon.toStringAsFixed(4)}°',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.45)),
                      ),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.schedule, color: Color(0xFF78DFFF)),
                      title: const Text('Time Synchronization', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        'NTP Offset: ${_ntpTimeOffset.inMilliseconds} ms',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.45)),
                      ),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        !_isOnline ? Icons.cloud_off : Icons.cloud_done,
                        color: !_isOnline ? Colors.orange : const Color(0xFF78DFFF),
                      ),
                      title: const Text('Network Status', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        _isOnline ? 'Online & Connected' : 'Offline',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.45)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              _SectionCard(
                title: 'Performance',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Frame Rate', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text('Controls sensor polling speed and star density', style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 13)),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(value: 30, label: Text('30 FPS'), icon: Icon(Icons.battery_saver, size: 18)),
                          ButtonSegment(value: 60, label: Text('60 FPS'), icon: Icon(Icons.speed, size: 18)),
                        ],
                        selected: {frameRate},
                        onSelectionChanged: (value) => ref.read(frameRateProvider.notifier).set(value.first),
                        style: ButtonStyle(
                          backgroundColor: WidgetStateProperty.resolveWith((states) {
                            if (states.contains(WidgetState.selected)) return const Color(0xFF78DFFF).withValues(alpha: 0.15);
                            return Colors.white.withValues(alpha: 0.04);
                          }),
                          foregroundColor: WidgetStateProperty.resolveWith((states) {
                            if (states.contains(WidgetState.selected)) return const Color(0xFF78DFFF);
                            return Colors.white.withValues(alpha: 0.5);
                          }),
                          side: WidgetStateProperty.all(BorderSide(color: Colors.white.withValues(alpha: 0.1))),
                          shape: WidgetStateProperty.all(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _SectionCard(
                title: 'Interaction',
                child: Column(
                  children: [
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Haptic Feedback', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                      subtitle: Text('Subtle vibrations when interacting with objects', style: TextStyle(color: Colors.white.withValues(alpha: 0.45))),
                      value: hapticFeedback,
                      activeThumbColor: const Color(0xFF78DFFF),
                      onChanged: (value) => ref.read(hapticFeedbackProvider.notifier).toggle(value),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _SectionCard(
                title: 'Visual experience',
                child: Column(
                  children: [
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Constellations', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                      subtitle: Text('Draw lines and artwork in the sky', style: TextStyle(color: Colors.white.withValues(alpha: 0.45))),
                      value: constellationLabels,
                      activeThumbColor: const Color(0xFF78DFFF),
                      onChanged: (value) => ref.read(constellationLabelsProvider.notifier).toggle(value),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Dimmer stars appear automatically as you zoom in on the sky view.',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 13, height: 1.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Sign-out button (only show if logged in)
              if (user != null) ...[
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: OutlinedButton.icon(
                    onPressed: _signOut,
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: const Color(0xFFFF6B6B).withValues(alpha: 0.35)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      foregroundColor: const Color(0xFFFF6B6B),
                    ),
                    icon: const Icon(Icons.logout, size: 20),
                    label: const Text('Sign Out', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ),
                const SizedBox(height: 18),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String _displayName(AppUser user) {
  final rawName = user.name.isNotEmpty
      ? user.name
      : (user.email.contains('@') ? user.email.split('@').first : user.email);
  if (rawName.isEmpty) return 'Guest';
  return rawName[0].toUpperCase() + rawName.substring(1);
}

String _userInitial(AppUser user) {
  final name = _displayName(user);
  return name.isNotEmpty ? name[0].toUpperCase() : '?';
}

String _formatCreatedAt(DateTime? createdAt) {
  if (createdAt == null) return 'Created date unavailable';

  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  return 'Created ${createdAt.day} ${months[createdAt.month - 1]} ${createdAt.year}';
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title.toUpperCase(), style: const TextStyle(color: Color(0xFF6A819B), fontSize: 11, letterSpacing: 2)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

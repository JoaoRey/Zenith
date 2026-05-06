import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../data/demo_celestial_objects.dart';
import '../../data/repositories/astronomy_repository_impl.dart';
import '../models/celestial_object_ui.dart';
import 'apod_viewer_screen.dart';
import 'celestial_object_detail_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';
  String? _apodImagePath;
  bool _loadingApod = true;
  late final AstronomyRepositoryImpl _astronomyRepo;

  @override
  void initState() {
    super.initState();
    _astronomyRepo = AstronomyRepositoryImpl(httpClient: http.Client());
    _loadApodForToday();
  }

  Future<void> _loadApodForToday() async {
    try {
      final path = await _astronomyRepo.fetchAndSaveApodForDate(DateTime.now());
      if (mounted) {
        setState(() {
          _apodImagePath = path;
          _loadingApod = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadingApod = false);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = demoCelestialObjects
      .where((object) => object.name.toLowerCase().contains(_query.toLowerCase()) || object.categoryLabel.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    final isEmpty = _query.trim().isEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0F1A),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Zenith',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 24, fontStyle: FontStyle.italic),
              ),
              const SizedBox(height: 22),
              TextField(
                controller: _controller,
                onChanged: (value) => setState(() => _query = value),
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Search the firmament...',
                  hintStyle: TextStyle(color: Colors.white.withOpacity(0.28)),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 24),
              if (isEmpty)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'THE COSMOS',
                        style: TextStyle(color: Color(0xFF6A819B), fontSize: 11, letterSpacing: 1.5),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Astronomy Picture of the Day',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontFamily: 'serif'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 16),
                      if (_loadingApod)
                        Expanded(
                          child: Center(
                            child: CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white.withOpacity(0.3)),
                            ),
                          ),
                        )
                      else if (_apodImagePath != null)
                        Expanded(
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () => Navigator.of(context).push(
                                PageRouteBuilder(
                                  transitionDuration: const Duration(milliseconds: 280),
                                  pageBuilder: (_, animation, secondaryAnimation) => ApodViewerScreen(imagePath: _apodImagePath!),
                                  transitionsBuilder: (_, animation, secondaryAnimation, child) {
                                    return FadeTransition(
                                      opacity: animation,
                                      child: child,
                                    );
                                  },
                                ),
                              ),
                              borderRadius: BorderRadius.circular(18),
                              splashColor: Colors.white.withOpacity(0.10),
                              highlightColor: Colors.white.withOpacity(0.04),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(18),
                                child: Container(
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.white.withOpacity(0.1)),
                                  ),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Image.file(
                                        File(_apodImagePath!),
                                        fit: BoxFit.cover,
                                      ),
                                      Positioned(
                                        left: 0,
                                        right: 0,
                                        bottom: 0,
                                        child: Container(
                                          padding: const EdgeInsets.fromLTRB(14, 34, 14, 12),
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                              colors: [
                                                Colors.transparent,
                                                Colors.black.withOpacity(0.72),
                                              ],
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Row(
                                                children: [
                                                  Icon(
                                                    Icons.open_in_full_rounded,
                                                    size: 16,
                                                    color: Colors.white.withOpacity(0.9),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    'Tap to zoom',
                                                    style: TextStyle(
                                                      color: Colors.white.withOpacity(0.9),
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.w600,
                                                      letterSpacing: 0.2,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                                decoration: BoxDecoration(
                                                  color: Colors.white.withOpacity(0.12),
                                                  borderRadius: BorderRadius.circular(999),
                                                  border: Border.all(color: Colors.white.withOpacity(0.15)),
                                                ),
                                                child: const Text(
                                                  'Fullscreen',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        Expanded(
                          child: Center(
                            child: Text(
                              'No astronomy image available today',
                              style: TextStyle(color: Colors.white.withOpacity(0.5)),
                            ),
                          ),
                        ),
                    ],
                  ),
                )
              else ...[
                const Text(
                  'THE FIXED SPHERES',
                  style: TextStyle(color: Color(0xFF6A819B), fontSize: 11, letterSpacing: 1.5),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Celestial Objects',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontFamily: 'serif'),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final object = filtered[index];
                      return GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          PageRouteBuilder(
                            transitionDuration: const Duration(milliseconds: 280),
                            pageBuilder: (_, animation, secondaryAnimation) => CelestialObjectDetailScreen(object: object),
                            transitionsBuilder: (_, animation, secondaryAnimation, child) {
                              return FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: animation.drive(
                                    Tween(begin: const Offset(0, 0.06), end: Offset.zero)
                                        .chain(CurveTween(curve: Curves.easeOutCubic)),
                                  ),
                                  child: child,
                                ),
                              );
                            },
                          ),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.04),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: Colors.white.withOpacity(0.05)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: object.accentColor.withOpacity(0.16),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(object.icon, color: object.accentColor),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(object.name, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
                                    const SizedBox(height: 4),
                                    Text(object.shortDescription, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withOpacity(0.55), fontSize: 13)),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(object.categoryLabel, style: const TextStyle(color: Color(0xFF7EA9C7), fontSize: 12, letterSpacing: 1.2)),
                                  const SizedBox(height: 4),
                                  Text(object.magnitude.toStringAsFixed(2), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../data/demo_celestial_objects.dart';
import '../models/celestial_object_ui.dart';
import 'celestial_object_detail_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: const [
                  Text('THE FIXED SPHERES', style: TextStyle(color: Color(0xFF6A819B), fontSize: 11, letterSpacing: 1.5)),
                  Text('Celestial Objects', style: TextStyle(color: Colors.white, fontSize: 22, fontFamily: 'serif')),
                ],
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
          ),
        ),
      ),
    );
  }
}

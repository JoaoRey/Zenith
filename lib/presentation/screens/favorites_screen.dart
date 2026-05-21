import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/celestial_object.dart';
import '../models/celestial_object_ui.dart';
import '../providers/favorites_provider.dart';
import 'celestial_object_detail_screen.dart';

class FavoritesScreen extends ConsumerStatefulWidget {
  const FavoritesScreen({super.key, required this.onSelectObject});

  final ValueChanged<CelestialObject> onSelectObject;

  @override
  ConsumerState<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends ConsumerState<FavoritesScreen> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final favoritesState = ref.watch(favoritesControllerProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF0A0F1A),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
                      onPressed: () => Navigator.of(context).pop(),
                      splashRadius: 24,
                    ),
                  ),
                  Column(
                    children: [
                      const Text(
                        'Zenith',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontSize: 24, fontStyle: FontStyle.italic),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'FAVORITES',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.4), letterSpacing: 3, fontSize: 11),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _controller,
                onChanged: (value) => setState(() => _query = value),
                style: const TextStyle(color: Color(0xFF071018)),
                decoration: InputDecoration(
                  hintText: 'Search favorites...',
                  hintStyle: TextStyle(color: Color(0xFF071018).withValues(alpha: 0.4)),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 18),
              Expanded(
                child: favoritesState.when(
                  data: (favorites) {
                    final trimmed = _query.trim().toLowerCase();
                    final filtered = trimmed.isEmpty
                        ? favorites
                        : favorites
                            .where((object) =>
                                object.name.toLowerCase().contains(trimmed) ||
                                object.categoryLabel.toLowerCase().contains(trimmed))
                            .toList(growable: false);

                    if (filtered.isEmpty) {
                      return Center(
                        child: Text(
                          trimmed.isEmpty ? 'No favorites yet.' : 'No matches for your search.',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.6)),
                        ),
                      );
                    }

                    return ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final object = filtered[index];
                        return _FavoriteTile(
                          object: object,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => CelestialObjectDetailScreen(
                                  object: object,
                                  onSelectObject: (obj) {
                                    widget.onSelectObject(obj);
                                    Navigator.of(context).pop(); // Close favorites list
                                  },
                                ),
                              ),
                            );
                          },
                        );
                      },
                    );
                  },
                  loading: () => const Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF78DFFF),
                      ),
                    ),
                  ),
                  error: (_, _) => Center(
                    child: Text(
                      'Unable to load favorites right now.',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.6)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FavoriteTile extends StatelessWidget {
  const _FavoriteTile({required this.object, required this.onTap});

  final CelestialObject object;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: object.accentColor.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(object.icon, color: object.accentColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    object.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    object.categoryLabel,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, size: 14, color: Colors.white.withValues(alpha: 0.4)),
          ],
        ),
      ),
    );
  }
}

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../data/repositories/astronomy_repository_impl.dart';
import '../../domain/entities/celestial_object.dart';
import '../models/celestial_object_ui.dart';
import 'apod_viewer_screen.dart';
import 'celestial_object_detail_screen.dart';

class _SearchableObject {
  final CelestialObject object;
  final String searchableText;
  
  _SearchableObject(this.object, this.searchableText);
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.onSelectObject});
  final ValueChanged<CelestialObject> onSelectObject;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';
  String? _apodImagePath;
  bool _loadingApod = true;
  bool _loadingObjects = true;
  String? _objectsError;
  List<CelestialObject> _celestialObjects = const <CelestialObject>[];
  List<_SearchableObject> _searchableObjects = const <_SearchableObject>[];
  late final http.Client _httpClient;
  late final AstronomyRepositoryImpl _astronomyRepo;

  @override
  void initState() {
    super.initState();
    _httpClient = http.Client();
    _astronomyRepo = AstronomyRepositoryImpl(httpClient: _httpClient);
    _loadApodForToday();
    _loadCelestialObjects();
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
    } catch (_) {
      if (mounted) {
        setState(() => _loadingApod = false);
      }
    }
  }

  Future<void> _loadCelestialObjects() async {
    try {
      final objects = await _astronomyRepo.getCatalogObjects();
      
      final searchables = objects.map((obj) {
        final raw = '${obj.name} ${obj.categoryLabel} ${obj.designation ?? ''} ${obj.constellation ?? ''}'.toLowerCase();
        return _SearchableObject(obj, _normalizeString(raw));
      }).toList();
      
      if (mounted) {
        setState(() {
          _celestialObjects = objects;
          _searchableObjects = searchables;
          _loadingObjects = false;
          _objectsError = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _celestialObjects = const <CelestialObject>[];
          _searchableObjects = const <_SearchableObject>[];
          _loadingObjects = false;
          _objectsError = 'Unable to load catalog.';
        });
      }
    }
  }

  @override
  void dispose() {
    _httpClient.close();
    _controller.dispose();
    super.dispose();
  }

  String _normalizeString(String text) {
    // Fast-path: If the string is purely ASCII, skip the heavy diacritic replacement loop
    bool isAscii = true;
    for (int i = 0; i < text.length; i++) {
      if (text.codeUnitAt(i) >= 128) {
        isAscii = false;
        break;
      }
    }
    if (isAscii) return text;

    var withDia = 'ÀÁÂÃÄÅàáâãäåÒÓÔÕÕÖØòóôõöøÈÉÊËèéêëðÇçÐÌÍÎÏìíîïÙÚÛÜùúûüÑñŠšŸÿýŽž';
    var withoutDia = 'AAAAAAaaaaaaOOOOOOOooooooEEEEeeeeeCcDIIIIiiiiUUUUuuuuNnSsYyyZz';
    var result = text;
    for (int i = 0; i < withDia.length; i++) {
      result = result.replaceAll(withDia[i], withoutDia[i]);
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final rawQuery = _query.trim().toLowerCase();
    final query = _normalizeString(rawQuery);
    final isEmpty = query.isEmpty;
    final filtered = isEmpty
        ? const <CelestialObject>[]
        : () {
            final results = _searchableObjects
                .where((item) => item.searchableText.contains(query))
                .map((item) => item.object)
                .toList();
    
            results.sort((left, right) {
              final leftIsCon = left.categoryLabel == 'Constellation';
              final rightIsCon = right.categoryLabel == 'Constellation';
              
              if (leftIsCon && !rightIsCon) return -1;
              if (!leftIsCon && rightIsCon) return 1;
              
              return left.name.toLowerCase().compareTo(right.name.toLowerCase());
            });

            if (results.length > 200) {
              return results.sublist(0, 200);
            }
            return results;
          }();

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
              Theme(
                data: Theme.of(context).copyWith(
                  textSelectionTheme: const TextSelectionThemeData(
                    cursorColor: Color(0xFF78DFFF),
                    selectionColor: Color(0xFF78DFFF),
                    selectionHandleColor: Color(0xFF78DFFF),
                  ),
                ),
                child: TextField(
                  controller: _controller,
                  onChanged: (value) => setState(() => _query = value),
                  style: const TextStyle(color: Color(0xFF071018), fontWeight: FontWeight.w600),
                  cursorColor: const Color(0xFF071018),
                  decoration: InputDecoration(
                    hintText: 'Search the firmament...',
                    hintStyle: TextStyle(color: const Color(0xFF071018).withValues(alpha: 0.55)),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            color: Colors.black,
                            onPressed: () {
                              _controller.clear();
                              setState(() => _query = '');
                            },
                          ),
                  ),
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
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white.withValues(alpha: 0.3)),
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
                              splashColor: Colors.white.withValues(alpha: 0.10),
                              highlightColor: Colors.white.withValues(alpha: 0.04),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(18),
                                child: Container(
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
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
                                                Colors.black.withValues(alpha: 0.72),
                                              ],
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Row(
                                                children: [
                                                  Icon(
                                                    Icons.fullscreen_rounded,
                                                    size: 16,
                                                    color: Colors.white.withValues(alpha: 0.9),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    'Open fullscreen',
                                                    style: TextStyle(
                                                      color: Colors.white.withValues(alpha: 0.9),
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.w600,
                                                      letterSpacing: 0.2,
                                                    ),
                                                  ),
                                                ],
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
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
                            ),
                          ),
                        ),
                    ],
                  ),
                )
              else ...[
                const Text(
                  'THE COSMOS',
                  style: TextStyle(color: Color(0xFF6A819B), fontSize: 11, letterSpacing: 1.5),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Celestial Objects',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontFamily: 'serif'),
                ),
                const SizedBox(height: 16),
                if (_loadingObjects)
                  Expanded(
                    child: Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white.withValues(alpha: 0.3)),
                      ),
                    ),
                  )
                else if (_objectsError != null)
                  Expanded(
                    child: Center(
                      child: Text(
                        _objectsError!,
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
                      ),
                    ),
                  )
                else if (filtered.isEmpty)
                  Expanded(
                    child: Center(
                      child: Text(
                        'No results found',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final object = filtered[index];
                        return GestureDetector(
                          onTap: () => Navigator.of(context).push(
                            PageRouteBuilder(
                              transitionDuration: const Duration(milliseconds: 280),
                              pageBuilder: (_, animation, secondaryAnimation) => CelestialObjectDetailScreen(
                                object: object,
                                onSelectObject: widget.onSelectObject,
                              ),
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
                              color: Colors.white.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: object.accentColor.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(14),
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
                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 16),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        object.categoryLabel.toUpperCase(),
                                        style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11, letterSpacing: 1.2),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(Icons.chevron_right, color: Colors.white.withValues(alpha: 0.4)),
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

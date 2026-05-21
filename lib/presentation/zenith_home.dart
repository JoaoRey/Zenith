import 'package:flutter/material.dart';

import '../domain/entities/celestial_object.dart';
import 'screens/search_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/sky_view_screen.dart';

class ZenithHome extends StatefulWidget {
  const ZenithHome({super.key});

  @override
  State<ZenithHome> createState() => _ZenithHomeState();
}

class _ZenithHomeState extends State<ZenithHome> {
  int _selectedIndex = 0;
  CelestialObject? _skySelection;

  void _openSkyObject(CelestialObject object) {
    setState(() {
      _selectedIndex = 0;
      _skySelection = object;
    });
  }

  List<Widget> _buildPages() {
    return [
      SkyViewScreen(initialSelection: _skySelection),
      SearchScreen(onSelectObject: _openSkyObject),
      SettingsScreen(onOpenSkyObject: _openSkyObject),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          final slide = Tween(begin: const Offset(0.04, 0), end: Offset.zero).animate(animation);
          return FadeTransition(opacity: animation, child: SlideTransition(position: slide, child: child));
        },
        child: KeyedSubtree(
          key: ValueKey(_selectedIndex),
          child: _buildPages()[_selectedIndex],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Container(
          height: 72,
          decoration: BoxDecoration(
            color: const Color(0xFF232839).withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _NavIconButton(
                icon: Icons.explore,
                active: _selectedIndex == 0,
                onTap: () => setState(() => _selectedIndex = 0),
              ),
              _NavIconButton(
                icon: Icons.search,
                active: _selectedIndex == 1,
                onTap: () => setState(() => _selectedIndex = 1),
              ),
              _NavIconButton(
                icon: Icons.settings,
                active: _selectedIndex == 2,
                onTap: () => setState(() => _selectedIndex = 2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavIconButton extends StatelessWidget {
  const _NavIconButton({required this.icon, required this.onTap, required this.active});

  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: active ? const Color(0xFF7BD7FF) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          boxShadow: active
              ? [BoxShadow(color: const Color(0xFF7BD7FF).withValues(alpha: 0.35), blurRadius: 18, spreadRadius: 1)]
              : null,
        ),
        child: Icon(icon, color: active ? const Color(0xFF071018) : const Color(0xFF8D94A8)),
      ),
    );
  }
}

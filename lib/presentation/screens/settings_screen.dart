import 'package:flutter/material.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _constellationLabels = true;
  bool _nightMode = true;
  bool _automaticLocation = true;
  double _brightnessThreshold = 6.5;
  bool _northernHemisphere = true;

  @override
  Widget build(BuildContext context) {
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
                style: TextStyle(color: Colors.white.withOpacity(0.4), letterSpacing: 3, fontSize: 11),
              ),
              const SizedBox(height: 24),
              _SectionCard(
                title: 'Instrument alignment',
                child: Column(
                  children: [
                    const _FeatureBlock(
                      title: 'Precision Calibration',
                      description: 'Align your device sensors for more accurate constellation mapping.',
                      icon: Icons.center_focus_strong,
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {},
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF78DFFF),
                          foregroundColor: const Color(0xFF071018),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        icon: const Icon(Icons.explore),
                        label: const Text('Calibrate Compass'),
                      ),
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
                      title: const Text('Constellation Labels', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                      subtitle: Text('Identify celestial patterns', style: TextStyle(color: Colors.white.withOpacity(0.45))),
                      value: _constellationLabels,
                      onChanged: (value) => setState(() => _constellationLabels = value),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Star Brightness Threshold', style: TextStyle(color: Colors.white.withOpacity(0.8), fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Slider(
                            value: _brightnessThreshold,
                            min: 0,
                            max: 10,
                            divisions: 20,
                            onChanged: (value) => setState(() => _brightnessThreshold = value),
                          ),
                        ),
                        Text(_brightnessThreshold.toStringAsFixed(1), style: const TextStyle(color: Color(0xFF78DFFF), fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Hemisphere', style: TextStyle(color: Colors.white.withOpacity(0.8), fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: true, label: Text('Northern')),
                        ButtonSegment(value: false, label: Text('Southern')),
                      ],
                      selected: {_northernHemisphere},
                      onSelectionChanged: (selection) => setState(() => _northernHemisphere = selection.first),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _SectionCard(
                title: 'Environment',
                child: Column(
                  children: [
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Night Mode', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                      subtitle: Text('Deep red tint for scotopic vision', style: TextStyle(color: Colors.white.withOpacity(0.45))),
                      value: _nightMode,
                      onChanged: (value) => setState(() => _nightMode = value),
                    ),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Automatic Location', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                      subtitle: Text('Sync coordinates with GPS', style: TextStyle(color: Colors.white.withOpacity(0.45))),
                      value: _automaticLocation,
                      onChanged: (value) => setState(() => _automaticLocation = value),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Container(
                height: 90,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.03),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    margin: const EdgeInsets.all(14),
                    height: 12,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: LinearGradient(colors: [Colors.white.withOpacity(0.02), const Color(0xFF78DFFF).withOpacity(0.14), Colors.white.withOpacity(0.02)]),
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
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

class _FeatureBlock extends StatelessWidget {
  const _FeatureBlock({required this.title, required this.description, required this.icon});

  final String title;
  final String description;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: const Color(0xFF78DFFF).withOpacity(0.14),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: const Color(0xFF78DFFF)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(description, style: TextStyle(color: Colors.white.withOpacity(0.55), height: 1.4)),
            ],
          ),
        ),
      ],
    );
  }
}

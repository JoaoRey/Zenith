import 'package:flutter/material.dart';
import '../data/repositories/astronomy_repository_impl.dart';
import '../domain/usecases/sync_network_time_usecase.dart';

class TimeSyncTestScreen extends StatefulWidget {
  const TimeSyncTestScreen({super.key});

  @override
  State<TimeSyncTestScreen> createState() => _TimeSyncTestScreenState();
}

class _TimeSyncTestScreenState extends State<TimeSyncTestScreen> {
  // We instantiate the architecture layers here just for testing
  final _repository = AstronomyRepositoryImpl();
  late final _syncUseCase = SyncNetworkTimeUseCase(_repository);

  bool _isLoading = false;
  Duration? _calculatedOffset;
  DateTime? _deviceTime;
  DateTime? _correctedTime;

  Future<void> _runTimeSync() async {
    setState(() => _isLoading = true);

    // 1. Run your Use Case!
    final offset = await _syncUseCase.execute();

    // 2. Grab the current "broken" device time
    final currentDeviceTime = DateTime.now();

    // 3. Apply the math
    final trueTime = currentDeviceTime.add(offset);

    setState(() {
      _calculatedOffset = offset;
      _deviceTime = currentDeviceTime;
      _correctedTime = trueTime;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AR Engine: Time Sync Test')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_isLoading)
                const Center(child: CircularProgressIndicator())
              else if (_calculatedOffset != null) ...[
                _buildDataRow('Raw Device Time:', _deviceTime.toString(), Colors.red),
                const SizedBox(height: 16),
                _buildDataRow('Calculated Offset:', '${_calculatedOffset!.inMilliseconds} ms', Colors.orange),
                const SizedBox(height: 16),
                _buildDataRow('True Atomic Time:', _correctedTime.toString(), Colors.green),
                const SizedBox(height: 32),
                Text(
                  'Your phone clock is off by ${_calculatedOffset!.inMilliseconds} milliseconds!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ] else
                const Text(
                  'Press the button to ping the NTP server.',
                  textAlign: TextAlign.center,
                ),
              const SizedBox(height: 48),
              ElevatedButton(
                onPressed: _runTimeSync,
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.all(16)),
                child: const Text('Sync Time', style: TextStyle(fontSize: 20)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Helper widget to make the text look nice
  Widget _buildDataRow(String label, String value, Color valueColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 16, color: Colors.grey)),
        Text(
          value, 
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: valueColor)
        ),
      ],
    );
  }
}
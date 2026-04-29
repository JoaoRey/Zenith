import '../repositories/i_astronomy_repository.dart';

class SyncNetworkTimeUseCase {
    final IAstronomyRepository _repository;

    SyncNetworkTimeUseCase(this._repository);

    /// Returns a [Duration] which represents the exact offset between 
    /// the phone's broken internal clock and the true atomic time.
    Future<Duration> execute() async {
        try {
            // When we ask for the time
            final deviceTimeBefore = DateTime.now();
    
            final trueNetworkTime = await _repository.getAccurateNetworkTime();
    
            // When we received the answer
            final deviceTimeAfter = DateTime.now();
    
            // Calculate Latency 
            // The time it took for the request to go out and come back.
            // We divide by 2 because we only care about the trip BACK.
            final roundTripLatency = deviceTimeAfter.difference(deviceTimeBefore);
            final latencyOffset = Duration(milliseconds: roundTripLatency.inMilliseconds ~/ 2);
    
            // Adjust the server time to account for the travel delay
            final perfectlyAccurateTime = trueNetworkTime.add(latencyOffset);
    
            // Calculate the final offset against the phone's current internal clock
            final timeOffset = perfectlyAccurateTime.difference(deviceTimeAfter);
    
            return timeOffset;

        } catch (e) {
            // If the user is totally offline in the wilderness, we gracefully fail
            // and return an offset of zero, trusting their hardware clock as a fallback.
            return Duration.zero; 
        }
    }
}
abstract class ITimeRepository {
    /// Fetches the exact UTC time from an NTP (Network Time Protocol) server.
    Future<DateTime> getAccurateNetworkTime();
}

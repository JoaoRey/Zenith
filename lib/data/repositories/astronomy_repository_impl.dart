import 'package:ntp/ntp.dart';
import '../../domain/repositories/i_astronomy_repository.dart';

class AstronomyRepositoryImpl implements IAstronomyRepository {
    @override
    Future<DateTime> getAccurateNetworkTime() async {
        return await NTP.now(); 
    }
}
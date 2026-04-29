import '../../domain/entities/app_user.dart';

class AppUserModel extends AppUser {
    AppUserModel({
        required super.id,
        required super.name,
        required super.email,
    });

    factory AppUserModel.fromFirebase(Map<String, dynamic> json) {
        return AppUserModel(
        id: json['uid'] ?? '',
        name: json['displayName'] ?? '',
        email: json['email'] ?? '',
        );
    }
}
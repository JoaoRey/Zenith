class AppUser {
    final String id;
    final String name;
    final String email;
    final DateTime? createdAt;

    AppUser({
        required this.id,
        required this.name,
        required this.email,
        this.createdAt,
    });
}
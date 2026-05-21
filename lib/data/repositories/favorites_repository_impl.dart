import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../domain/entities/celestial_object.dart';
import '../../domain/entities/enums.dart';
import '../../domain/repositories/i_favorites_repository.dart';

class FavoritesRepositoryImpl implements IFavoritesRepository {
  static const String _dbName = 'zenith_favorites.db';
  static const int _dbVersion = 1;
  static const String _favoritesTable = 'favorites';

  Database? _database;

  Future<Database> _getDatabase() async {
    if (_database != null) {
      return _database!;
    }

    final databasesPath = await getDatabasesPath();
    final dbPath = p.join(databasesPath, _dbName);
    _database = await openDatabase(
      dbPath,
      version: _dbVersion,
      onCreate: _onCreateDatabase,
    );
    return _database!;
  }

  Future<void> _onCreateDatabase(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $_favoritesTable (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        right_ascension REAL NOT NULL,
        declination REAL NOT NULL,
        magnitude REAL NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
  }

  @override
  Future<List<CelestialObject>> fetchFavorites() async {
    final db = await _getDatabase();
    final rows = await db.query(
      _favoritesTable,
      orderBy: 'created_at DESC',
    );

    return rows.map(_fromSqlite).toList(growable: false);
  }

  @override
  Future<void> addFavorite(CelestialObject object) async {
    final db = await _getDatabase();
    await db.insert(
      _favoritesTable,
      _toSqlite(object),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> removeFavorite(String id) async {
    final db = await _getDatabase();
    await db.delete(
      _favoritesTable,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> clearFavorites() async {
    final db = await _getDatabase();
    await db.delete(_favoritesTable);
  }

  Map<String, dynamic> _toSqlite(CelestialObject object) {
    return {
      'id': object.id,
      'name': object.name,
      'type': _typeToString(object.type),
      'right_ascension': object.rightAscension,
      'declination': object.declination,
      'magnitude': object.magnitude,
      'created_at': DateTime.now().toIso8601String(),
    };
  }

  CelestialObject _fromSqlite(Map<String, Object?> map) {
    return CelestialObject(
      id: map['id'] as String,
      name: map['name'] as String,
      type: _parseType(map['type'].toString()),
      rightAscension: (map['right_ascension'] as num).toDouble(),
      declination: (map['declination'] as num).toDouble(),
      magnitude: (map['magnitude'] as num).toDouble(),
    );
  }

  ObjectType _parseType(String typeStr) {
    switch (typeStr.toLowerCase()) {
      case 'planet':
        return ObjectType.planet;
      case 'star':
        return ObjectType.star;
      case 'satellite':
        return ObjectType.satellite;
      case 'constellation':
        return ObjectType.constellation;
      default:
        return ObjectType.star;
    }
  }

  String _typeToString(ObjectType type) {
    switch (type) {
      case ObjectType.planet:
        return 'planet';
      case ObjectType.star:
        return 'star';
      case ObjectType.satellite:
        return 'satellite';
      case ObjectType.constellation:
        return 'constellation';
    }
  }
}

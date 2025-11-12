import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/user.dart';

class DBService {
  static final DBService _instance = DBService._internal();
  DBService._internal();
  static DBService get instance => _instance;

  Database? _db;
  Box? _hiveBox;

  Future<void> init() async {
    if (kIsWeb) {
      await Hive.initFlutter();
      _hiveBox = await Hive.openBox('usersBox');
    } else {
      _db = await _initDB('app.db');
    }
  }

  Future<Database> _initDB(String fileName) async {
    final documentsDirectory = await getApplicationDocumentsDirectory();
    final path = join(documentsDirectory.path, fileName);

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
CREATE TABLE users(
id INTEGER PRIMARY KEY AUTOINCREMENT,
username TEXT UNIQUE,
password TEXT
)
''');
      },
    );
  }

  Future<int> createUser(User user) async {
    if (kIsWeb) {
      final exists = _hiveBox!.values
          .cast<Map>()
          .any((u) => u['username'] == user.username);
      if (exists) throw Exception('User already exists');
      await _hiveBox!.add({
        'username': user.username,
        'password': user.passwordHash,
      });
      return 1;
    } else {
      final db = await database;
      return await db.rawInsert(
        'INSERT INTO users (username, password) VALUES (?, ?)',
        [user.username, user.passwordHash],
      );
    }
  }

  Future<User?> getUserByUsername(String username) async {
    if (kIsWeb) {
      final map = _hiveBox!.values
          .cast<Map>()
          .firstWhere((u) => u['username'] == username, orElse: () => {});
      if (map.isEmpty) return null;
      return User(username: map['username'], passwordHash: map['password']);
    } else {
      final db = await database;
      final maps = await db.rawQuery(
        'SELECT * FROM users WHERE username = ?',
        [username],
      );
      if (maps.isNotEmpty) return User.fromMap(maps.first);
      return null;
    }
  }

  Future<void> close() async {
    if (kIsWeb) {
      await _hiveBox?.close();
    } else {
      final db = await database;
      await db.close();
    }
  }

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDB('app.db');
    return _db!;
  }
}

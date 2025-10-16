import 'dart:async';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/item.dart';

class DBHelper {
  static final DBHelper _instance = DBHelper._internal();
  factory DBHelper() => _instance;
  DBHelper._internal();

  static Database? _db;

  Future<Database> get db async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final databasesPath = await getDatabasesPath();
    final path = join(databasesPath, 'toko_assalam.db');
    return await openDatabase(path, version: 1, onCreate: _onCreate);
  }

  FutureOr<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kategori TEXT,
        kode TEXT,
        nama TEXT,
        harga_beli REAL,
        harga_jual REAL,
        deskripsi TEXT,
        foto_path TEXT
      )
    ''');
  }

  Future<int> insertItem(Item item) async {
    final database = await db;
    return await database.insert('items', item.toMap());
  }

  Future<int> updateItem(Item item) async {
    final database = await db;
    return await database.update('items', item.toMap(), where: 'id=?', whereArgs: [item.id]);
  }

  Future<int> deleteItem(int id) async {
    final database = await db;
    return await database.delete('items', where: 'id=?', whereArgs: [id]);
  }

  Future<List<Item>> getAllItems() async {
    final database = await db;
    final res = await database.query('items', orderBy: 'kategori, nama');
    return res.map((e) => Item.fromMap(e)).toList();
  }
}

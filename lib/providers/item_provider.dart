import 'package:flutter/foundation.dart';
import '../models/item.dart';
import '../db/db_helper.dart';

class ItemProvider extends ChangeNotifier {
  final DBHelper _db = DBHelper();
  List<Item> _items = [];
  List<Item> get items => _items;

  Future<void> loadItems() async {
    _items = await _db.getAllItems();
    notifyListeners();
  }

  Future<void> addItem(Item item) async {
    await _db.insertItem(item);
    await loadItems();
  }

  Future<void> updateItem(Item item) async {
    await _db.updateItem(item);
    await loadItems();
  }

  Future<void> deleteItem(int id) async {
    await _db.deleteItem(id);
    await loadItems();
  }
}

import 'dart:io';
import 'package:csv/csv.dart';
// ignore_for_file: use_build_context_synchronously
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../models/item.dart';
import '../providers/item_provider.dart';
import 'package:provider/provider.dart';

// Simple in-app remap rules (subset of tools/remap_categories.py)
const Map<String, String> _keywordMap = {
  'ac': 'AC',
  'air conditioner': 'AC',
  'kulkas': 'Kulkas',
  'refrigerator': 'Kulkas',
  'tv': 'TV',
  'televisi': 'TV',
  'lcd': 'TV',
  'led': 'TV',
  'mesin cuci': 'Mesin Cuci',
  'washing machine': 'Mesin Cuci',
  'speaker': 'Audio',
  'sound': 'Audio',
  'laptop': 'Laptop',
  'notebook': 'Laptop',
};

String _detectCategoryFromName(String name) {
  final n = name.toLowerCase();
  for (final e in _keywordMap.entries) {
    if (n.contains(e.key)) return e.value;
  }
  return '';
}

String _cleanPrice(String? raw) {
  if (raw == null) return '';
  var s = raw.replaceAll(RegExp(r'[^0-9]'), '');
  return s;
}

class CsvImporter {
  // expected headers: kategori,kode,nama,harga_beli,harga_jual,deskripsi,foto_path(optional)
  static Future<void> importCsv(BuildContext context, {bool autoRemap = false, bool interactiveMap = false}) async {
    final res = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['csv']);
    if (res == null) return;
    final file = File(res.files.single.path!);
    final content = await file.readAsString();
    List<List<dynamic>> rows;
    try {
      final raw = const CsvToListConverter(eol: '\n').convert(content);
      rows = (raw as List).cast<List<dynamic>>();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal membaca CSV')));
      return;
    }

    // try to parse header if present (first row contains non-numeric strings)
    final header = rows.first.map((e) => e.toString().toLowerCase()).toList();
    final hasHeader = header.any((h) => h.contains('nama') || h.contains('kategori') || h.contains('kode'));

  // helper to map row by header names
  List<String> rowToList(List<dynamic> row) => row.map((e) => e.toString()).toList();

    final prov = Provider.of<ItemProvider>(context, listen: false);
    var success = 0;
    var failed = 0;
    for (var i = (hasHeader ? 1 : 0); i < rows.length; i++) {
      final row = rowToList(rows[i]);
      if (row.isEmpty) continue;
      try {
        String kategori = '';
        String kode = '';
        String nama = '';
        String hargaBeli = '';
        String hargaJual = '';
        String deskripsi = '';
        String fotoPath = '';

        if (hasHeader) {
          for (var c = 0; c < header.length; c++) {
            final key = header[c];
            final val = c < row.length ? row[c] : '';
            if (key.contains('kategori')) kategori = val;
            else if (key.contains('kode')) kode = val;
            else if (key.contains('nama') || key.contains('product')) nama = val;
            else if (key.contains('harga_beli') || key.contains('harga beli') || key.contains('purchase')) hargaBeli = val;
            else if (key.contains('harga_jual') || key.contains('harga jual') || key.contains('sell')) hargaJual = val;
            else if (key.contains('deskripsi') || key.contains('description')) deskripsi = val;
            else if (key.contains('foto') || key.contains('image')) fotoPath = val;
          }
        } else {
          // fallback to assumed order
          kategori = row.length > 0 ? row[0] : '';
          kode = row.length > 1 ? row[1] : '';
          nama = row.length > 2 ? row[2] : '';
          hargaBeli = row.length > 3 ? row[3] : '';
          hargaJual = row.length > 4 ? row[4] : '';
          deskripsi = row.length > 5 ? row[5] : '';
          fotoPath = row.length > 6 ? row[6] : '';
        }

        // auto-remap category if requested
        if (autoRemap && (kategori.isEmpty || kategori.toLowerCase() == 'lainnya')) {
          final detected = _detectCategoryFromName(nama);
          if (detected.isNotEmpty) kategori = detected;
        }

        final item = Item(
          kategori: kategori,
          kode: kode,
          nama: nama,
          hargaBeli: double.tryParse(_cleanPrice(hargaBeli)) ?? 0,
          hargaJual: double.tryParse(_cleanPrice(hargaJual)) ?? 0,
          deskripsi: deskripsi,
          fotoPath: fotoPath.isEmpty ? null : fotoPath,
        );
        await prov.addItem(item);
        success += 1;
      } catch (e) {
        // count and log bad row for diagnosis
        failed += 1;
        print('CSV import: failed to import row $i -> $e');
      }
    }
    final msg = 'Import selesai: $success berhasil, $failed gagal';
    // Show summary
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }
}

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/item_provider.dart';
import 'item_form_screen.dart';

/// Clean, single implementation for the items grid screen.
class ItemsScreen extends StatefulWidget {
  const ItemsScreen({super.key});

  @override
  State<ItemsScreen> createState() => _ItemsScreenState();
}

class _ItemsScreenState extends State<ItemsScreen> {
  String _filterKategori = '';
  String _search = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<ItemProvider>(context, listen: false).loadItems();
    });
  }

  @override
  Widget build(BuildContext context) {
    final prov = Provider.of<ItemProvider>(context);
    final items = prov.items.where((it) {
      if (_filterKategori.isNotEmpty && it.kategori != _filterKategori) return false;
      if (_search.isNotEmpty && !it.nama.toLowerCase().contains(_search.toLowerCase())) return false;
      return true;
    }).toList();

    // Use spread from an iterable directly to avoid unnecessary toList() lint
    final categories = prov.items.map((e) => e.kategori).toSet().toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Data Barang')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      onChanged: (v) => setState(() => _search = v),
                      decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search nama'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  DropdownButton<String>(
                    value: _filterKategori.isEmpty ? '' : _filterKategori,
                    items: [
                      const DropdownMenuItem(value: '', child: Text('All')),
                      ...categories.map((c) => DropdownMenuItem(value: c, child: Text(c))),
                    ],
                    onChanged: (v) => setState(() => _filterKategori = v ?? ''),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 4 / 3,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: items.length,
                  itemBuilder: (context, idx) {
                    final it = items[idx];
                    return Card(
                      child: InkWell(
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ItemFormScreen(item: it))),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (it.fotoPath != null && it.fotoPath!.isNotEmpty)
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(6),
                                        child: SizedBox(
                                          width: double.infinity,
                                          height: 90,
                                          child: Image.file(
                                            File(it.fotoPath!),
                                            fit: BoxFit.cover,
                                            errorBuilder: (c, e, s) => Container(color: Colors.grey[200]),
                                          ),
                                        ),
                                      ),
                                    const SizedBox(height: 6),
                                    Text(
                                      it.nama,
                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 2,
                                    ),
                                    const SizedBox(height: 6),
                                    Text(it.kode, style: const TextStyle(color: Colors.grey)),
                                  ],
                                ),
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('Rp ${it.hargaJual.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                                  IconButton(
                                    onPressed: () async {
                                      // Use context only for calling dialogs; guard UI operations with mounted after awaits.
                                      final confirmed = await showDialog<bool>(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: const Text('Hapus item'),
                                          content: const Text('Yakin ingin menghapus item ini?'),
                                          actions: [
                                            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
                                            TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Hapus')),
                                          ],
                                        ),
                                      );

                                      if (confirmed != true) return;

                                      final typed = await showDialog<String?>(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: const Text('Konfirmasi Hapus (ketik kode atau HAPUS)'),
                                          content: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text('Untuk menghapus, ketik kode item: ${it.kode} atau tulis HAPUS'),
                                              const SizedBox(height: 8),
                                              TextField(
                                                autofocus: true,
                                                decoration: const InputDecoration(hintText: 'Ketik di sini'),
                                                onSubmitted: (v) => Navigator.of(ctx).pop(v),
                                              ),
                                            ],
                                          ),
                                          actions: [
                                            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
                                          ],
                                        ),
                                      );

                                      if (typed == null) return;

                                      if (typed.trim().toUpperCase() == 'HAPUS' || typed.trim() == it.kode) {
                                        await prov.deleteItem(it.id!);
                                        if (!mounted) return;
                                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Item dihapus')));
                                      }
                                    },
                                    icon: const Icon(Icons.delete, color: Colors.red),
                                  ),
                                ],
                              )
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ItemFormScreen())),
        child: const Icon(Icons.add),
      ),
    );
  }
}

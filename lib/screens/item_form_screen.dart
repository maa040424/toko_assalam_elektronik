import 'package:flutter/material.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../models/item.dart';
import '../providers/item_provider.dart';

class ItemFormScreen extends StatefulWidget {
  final Item? item;
  const ItemFormScreen({super.key, this.item});

  @override
  State<ItemFormScreen> createState() => _ItemFormScreenState();
}

class _ItemFormScreenState extends State<ItemFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController kategoriController;
  late TextEditingController kodeController;
  late TextEditingController namaController;
  late TextEditingController hargaBeliController;
  late TextEditingController hargaJualController;
  late TextEditingController deskripsiController;
  String? fotoPath;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    kategoriController = TextEditingController(text: it?.kategori ?? '');
    kodeController = TextEditingController(text: it?.kode ?? '');
    namaController = TextEditingController(text: it?.nama ?? '');
    hargaBeliController = TextEditingController(text: it?.hargaBeli.toString() ?? '0');
    hargaJualController = TextEditingController(text: it?.hargaJual.toString() ?? '0');
    deskripsiController = TextEditingController(text: it?.deskripsi ?? '');
    fotoPath = it?.fotoPath;
  }

  Future<void> _pickImage() async {
    final p = ImagePicker();
    final f = await p.pickImage(source: ImageSource.gallery, maxWidth: 1200);
    if (f != null) setState(() => fotoPath = f.path);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final provider = Provider.of<ItemProvider>(context, listen: false);
    final item = Item(
      id: widget.item?.id,
      kategori: kategoriController.text.trim(),
      kode: kodeController.text.trim(),
      nama: namaController.text.trim(),
      hargaBeli: double.tryParse(hargaBeliController.text) ?? 0,
      hargaJual: double.tryParse(hargaJualController.text) ?? 0,
      deskripsi: deskripsiController.text.trim(),
      fotoPath: fotoPath,
    );
    if (widget.item == null) {
      provider.addItem(item);
    } else {
      provider.updateItem(item);
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.item == null ? 'Tambah Barang' : 'Edit Barang')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: SingleChildScrollView(
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(controller: kategoriController, decoration: const InputDecoration(labelText: 'Kategori'), validator: (v) => v == null || v.isEmpty ? 'required' : null),
                  TextFormField(controller: kodeController, decoration: const InputDecoration(labelText: 'Kode Barang'), validator: (v) => v == null || v.isEmpty ? 'required' : null),
                  TextFormField(controller: namaController, decoration: const InputDecoration(labelText: 'Nama Barang'), validator: (v) => v == null || v.isEmpty ? 'required' : null),
                  TextFormField(controller: hargaBeliController, decoration: const InputDecoration(labelText: 'Harga Beli'), keyboardType: TextInputType.number),
                  TextFormField(controller: hargaJualController, decoration: const InputDecoration(labelText: 'Harga Jual'), keyboardType: TextInputType.number),
                  TextFormField(controller: deskripsiController, decoration: const InputDecoration(labelText: 'Deskripsi'), maxLines: 3),
                  const SizedBox(height: 12),
                  Row(children: [
                    ElevatedButton.icon(onPressed: _pickImage, icon: const Icon(Icons.photo), label: const Text('Pilih Foto')),
                    const SizedBox(width: 12),
                    if (fotoPath != null) Expanded(child: Text(fotoPath!.split('/').last)),
                  ]),
                  const SizedBox(height: 12),
                  if (fotoPath != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Image.file(
                        File(fotoPath!),
                        height: 160,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (c, e, s) => Container(height: 100, color: Colors.grey[200]),
                      ),
                    ),
                  const SizedBox(height: 20),
                  ElevatedButton(onPressed: _save, child: const Text('Simpan'))
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

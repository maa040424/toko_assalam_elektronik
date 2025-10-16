import 'package:flutter/material.dart';
import 'items_screen.dart';
import '../utils/csv_importer.dart';
import '../utils/pdf_exporter.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Toko: Assalam Elektronik', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 6),
            Text('Selamat datang', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 14),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.5,
              children: [
                _MenuCard(
                  icon: Icons.inventory_2,
                  label: 'Data Barang',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ItemsScreen())),
                ),
                _MenuCard(
                  icon: Icons.upload_file,
                  label: 'Import CSV',
                  onTap: () async {
                    await CsvImporter.importCsv(context, autoRemap: false);
                  },
                ),
                _MenuCard(
                  icon: Icons.auto_fix_high,
                  label: 'Import + Auto-Remap',
                  onTap: () async {
                    await CsvImporter.importCsv(context, autoRemap: true);
                  },
                ),
                _MenuCard(
                  icon: Icons.picture_as_pdf,
                  label: 'Export PDF (E-Katalog)',
                  onTap: () async {
                    await PdfExporter.exportCatalog(context);
                  },
                ),
                _MenuCard(
                  icon: Icons.picture_as_pdf,
                  label: 'Export PDF (batch)',
                  onTap: () async {
                    await PdfExporter.exportCatalogBatched(context, batchSize: 100);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _MenuCard({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 180,
      height: 120,
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 36, color: Theme.of(context).colorScheme.primary),
                const Spacer(),
                Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

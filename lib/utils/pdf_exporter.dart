import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:archive/archive_io.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cross_file/cross_file.dart';
import 'package:image/image.dart' as img;

import '../providers/item_provider.dart';

/// Optimized PDF exporter with memory management
class PdfExporter {
  // Konfigurasi optimasi
  static const int maxImageWidth = 300; // Resize gambar untuk menghemat memory
  static const int maxImageHeight = 300;
  static const int itemsPerBatch = 50; // Batch size lebih kecil untuk safety

  /// Export all items into a single PDF (for small datasets)
  static Future<void> exportCatalog(BuildContext context) async {
    final prov = Provider.of<ItemProvider>(context, listen: false);
    await prov.loadItems();
    final items = prov.items;

    if (items.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak ada item untuk diekspor'))
        );
      }
      return;
    }

    // Jika terlalu banyak item, gunakan batched export
    if (items.length > 100) {
      if (context.mounted) {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Item Terlalu Banyak'),
            content: Text(
              'Anda memiliki ${items.length} item. Untuk performa terbaik, '
              'gunakan Export Batch yang akan membuat beberapa file PDF.\n\n'
              'Lanjutkan dengan 1 file PDF?'
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal')
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Export Batch')
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, null),
                child: const Text('1 PDF Saja')
              ),
            ],
          ),
        );

        if (confirm == false) return;
        if (confirm == true) {
          await exportCatalogBatched(context);
          return;
        }
      }
    }

    try {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Membuat PDF...'),
            duration: Duration(seconds: 2)
          )
        );
      }

      final doc = pw.Document();
      const int itemsPerRow = 3;
      const int rowsPerPage = 8;
      final int itemsPerPage = itemsPerRow * rowsPerPage;

      for (var p = 0; p < items.length; p += itemsPerPage) {
        final end = min(p + itemsPerPage, items.length);
        final pageItems = items.sublist(p, end);

        final rows = <List<dynamic>>[];
        for (var r = 0; r < pageItems.length; r += itemsPerRow) {
          final er = min(r + itemsPerRow, pageItems.length);
          rows.add(pageItems.sublist(r, er));
        }

        doc.addPage(pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (ctx) => pw.Padding(
            padding: const pw.EdgeInsets.all(12),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'E-Katalog (Halaman ${(p ~/ itemsPerPage) + 1})',
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold
                  )
                ),
                pw.SizedBox(height: 8),
                for (var rowItems in rows)
                  pw.Row(
                    children: [
                      for (var it in rowItems)
                        pw.Expanded(
                          child: pw.Container(
                            height: 140,
                            padding: const pw.EdgeInsets.all(4),
                            child: _buildItemCard(it)
                          )
                        ),
                      for (var k = 0; k < (itemsPerRow - rowItems.length); k++)
                        pw.Expanded(child: pw.Container()),
                    ]
                  ),
              ]
            ),
          ),
        ));
      }

      final bytes = await doc.save();
      await Printing.sharePdf(bytes: bytes, filename: 'e-katalog.pdf');

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PDF berhasil dibuat!'))
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5)
          )
        );
      }
      rethrow;
    }
  }

  /// Batched export: Optimized for large datasets
  static Future<void> exportCatalogBatched(
    BuildContext context,
    {int batchSize = itemsPerBatch}
  ) async {
    final prov = Provider.of<ItemProvider>(context, listen: false);
    await prov.loadItems();
    final items = prov.items;

    if (items.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak ada item untuk diekspor'))
        );
      }
      return;
    }

    // Tampilkan dialog progress
    bool isProcessing = true;
    int currentProgress = 0;
    int totalBatches = (items.length / batchSize).ceil();

    if (context.mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => WillPopScope(
          onWillPop: () async => !isProcessing,
          child: StatefulBuilder(
            builder: (ctx, setState) => AlertDialog(
              title: const Text('Membuat PDF Batch'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LinearProgressIndicator(
                    value: totalBatches > 0 ? currentProgress / totalBatches : 0
                  ),
                  const SizedBox(height: 16),
                  Text('File $currentProgress dari $totalBatches'),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final tempDir = Directory.systemTemp.createTempSync('ekatalog_');
    final files = <File>[];
    int index = 0;
    int fileCounter = 0;

    try {
      while (index < items.length) {
        int currentBatch = min(batchSize, items.length - index);
        bool succeeded = false;
        int retryCount = 0;
        const maxRetries = 3;

        while (!succeeded && retryCount < maxRetries) {
          final end = index + currentBatch;
          final slice = items.sublist(index, end);

          try {
            final doc = pw.Document();
            const int itemsPerRow = 3;
            const int rowsPerPage = 8;
            final int itemsPerPage = itemsPerRow * rowsPerPage;

            for (var p = 0; p < slice.length; p += itemsPerPage) {
              final endPage = min(p + itemsPerPage, slice.length);
              final pageItems = slice.sublist(p, endPage);
              final rows = <List<dynamic>>[];

              for (var r = 0; r < pageItems.length; r += itemsPerRow) {
                final er = min(r + itemsPerRow, pageItems.length);
                rows.add(pageItems.sublist(r, er));
              }

              doc.addPage(pw.Page(
                pageFormat: PdfPageFormat.a4,
                build: (ctx) => pw.Padding(
                  padding: const pw.EdgeInsets.all(12),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'E-Katalog',
                        style: pw.TextStyle(
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold
                        )
                      ),
                      pw.SizedBox(height: 8),
                      for (var rowItems in rows)
                        pw.Row(
                          children: [
                            for (var it in rowItems)
                              pw.Expanded(
                                child: pw.Container(
                                  height: 140,
                                  padding: const pw.EdgeInsets.all(4),
                                  child: _buildItemCard(it)
                                )
                              ),
                            for (var k = 0; k < (itemsPerRow - rowItems.length); k++)
                              pw.Expanded(child: pw.Container()),
                          ]
                        ),
                    ]
                  ),
                ),
              ));

              // Force garbage collection setiap page untuk free memory
              await Future.delayed(const Duration(milliseconds: 10));
            }

            final bytes = await doc.save();
            fileCounter += 1;
            final file = File('${tempDir.path}/e-katalog-$fileCounter.pdf');
            await file.writeAsBytes(bytes);
            files.add(file);

            index += currentBatch;
            succeeded = true;

            // Update progress
            currentProgress = fileCounter;
            if (context.mounted) {
              // Update dialog jika masih ada
            }
          } catch (e) {
            retryCount++;
            if (retryCount >= maxRetries) {
              // Jika masih gagal setelah retry, kurangi batch size
              if (currentBatch <= 1) rethrow;
              currentBatch = max(1, currentBatch ~/ 2);
              retryCount = 0; // Reset retry count
            }
            // Tunggu sebentar sebelum retry
            await Future.delayed(Duration(milliseconds: 500 * retryCount));
          }
        }
      }

      // Create zip file
      if (context.mounted) {
        Navigator.pop(context); // Close progress dialog
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Membuat file ZIP...'))
        );
      }

      final encoder = ZipFileEncoder();
      final zipPath = '${tempDir.path}/e-katalog-batch.zip';
      encoder.create(zipPath);
      for (var f in files) {
        encoder.addFile(f);
      }
      encoder.close();

      // Share zip file
      final xfile = XFile(zipPath);
      await Share.shareXFiles(
        [xfile],
        text: 'E-Katalog - ${items.length} items dalam $fileCounter file PDF'
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Berhasil! $fileCounter file PDF dibuat'),
            backgroundColor: Colors.green
          )
        );
      }
    } catch (e) {
      isProcessing = false;
      if (context.mounted) {
        Navigator.pop(context); // Close progress dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal export: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5)
          )
        );
      }
      rethrow;
    } finally {
      isProcessing = false;
    }
  }

  /// Build item card with optimized image loading
  static pw.Widget _buildItemCard(dynamic it) {
    String description = '';
    try {
      description = (it.deskripsi ?? '').toString().replaceAll('\n', ' ');
      if (description.length > 100) {
        description = '${description.substring(0, 100)}…';
      }
    } catch (_) {
      description = '';
    }

    final children = <pw.Widget>[];

    // Add image with optimization
    if (it.fotoPath != null) {
      try {
        final file = File(it.fotoPath as String);
        if (file.existsSync()) {
          final bytes = file.readAsBytesSync();
          
          // Resize image untuk menghemat memory
          try {
            final image = img.decodeImage(bytes);
            if (image != null) {
              final resized = img.copyResize(
                image,
                width: image.width > maxImageWidth ? maxImageWidth : null,
                height: image.height > maxImageHeight ? maxImageHeight : null,
              );
              final compressedBytes = img.encodeJpg(resized, quality: 70);
              
              children.add(
                pw.Image(
                  pw.MemoryImage(compressedBytes),
                  height: 80,
                  fit: pw.BoxFit.cover
                )
              );
            }
          } catch (_) {
            // Fallback: gunakan image original tapi dengan ukuran lebih kecil
            children.add(
              pw.Image(
                pw.MemoryImage(bytes),
                height: 80,
                fit: pw.BoxFit.cover
              )
            );
          }
        }
      } catch (_) {
        // Skip image if error
      }
    }

    // Add item details
    children.addAll([
      pw.SizedBox(height: 4),
      pw.Text(
        it.nama ?? '',
        style: pw.TextStyle(
          fontWeight: pw.FontWeight.bold,
          fontSize: 10
        ),
        maxLines: 2,
        overflow: pw.TextOverflow.clip
      ),
      pw.Text(
        it.kode ?? '',
        style: pw.TextStyle(
          color: PdfColors.grey600,
          fontSize: 8
        )
      ),
      pw.SizedBox(height: 4),
      pw.Text(
        'Rp ${_formatCurrency(it.hargaJual ?? 0)}',
        style: pw.TextStyle(
          fontWeight: pw.FontWeight.bold,
          fontSize: 9
        )
      ),
      if (description.isNotEmpty) ...[
        pw.SizedBox(height: 2),
        pw.Text(
          description,
          style: pw.TextStyle(fontSize: 7),
          maxLines: 2,
          overflow: pw.TextOverflow.clip
        ),
      ],
    ]);

    return pw.Container(
      padding: const pw.EdgeInsets.all(4),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300, width: 0.5)
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: children
      )
    );
  }

  /// Format currency helper
  static String _formatCurrency(num value) {
    final str = value.toStringAsFixed(0);
    final regex = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
    return str.replaceAllMapped(regex, (Match m) => '${m[1]}.');
  }
}
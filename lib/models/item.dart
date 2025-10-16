class Item {
  int? id;
  String kategori;
  String kode;
  String nama;
  double hargaBeli;
  double hargaJual;
  String deskripsi;
  String? fotoPath;

  Item({
    this.id,
    required this.kategori,
    required this.kode,
    required this.nama,
    required this.hargaBeli,
    required this.hargaJual,
    required this.deskripsi,
    this.fotoPath,
  });

  factory Item.fromMap(Map<String, dynamic> m) => Item(
        id: m['id'] as int?,
        kategori: m['kategori'] ?? '',
        kode: m['kode'] ?? '',
        nama: m['nama'] ?? '',
        hargaBeli: (m['harga_beli'] ?? 0).toDouble(),
        hargaJual: (m['harga_jual'] ?? 0).toDouble(),
        deskripsi: m['deskripsi'] ?? '',
        fotoPath: m['foto_path'],
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'kategori': kategori,
        'kode': kode,
        'nama': nama,
        'harga_beli': hargaBeli,
        'harga_jual': hargaJual,
        'deskripsi': deskripsi,
        'foto_path': fotoPath,
      };
}

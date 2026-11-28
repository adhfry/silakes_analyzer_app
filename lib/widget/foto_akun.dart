import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../tema.dart';
import 'umum.dart';

/// Memilih foto dari kamera atau galeri. Diganti tiruan pada uji widget.
typedef PemilihFoto = Future<XFile?> Function(ImageSource sumber);

Future<XFile?> pilihFotoBawaan(ImageSource sumber) =>
    // Diperkecil di ponsel lebih dulu agar unggahan ringan; layanan tetap memeriksa dan memperkecil lagi.
    ImagePicker().pickImage(source: sumber, maxWidth: 1024, maxHeight: 1024, imageQuality: 85);

const maksFoto = 2 * 1024 * 1024;

enum PilihanFoto { kamera, galeri, hapus }

/// Lembar bawah pilihan foto akun: kamera, galeri, dan hapus (bila sudah ada foto).
Future<PilihanFoto?> menuFoto(BuildContext context, {required bool adaFoto, String judul = 'Foto akun'}) =>
    showModalBottomSheet<PilihanFoto>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(judul, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Warna.brand900)),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Ambil foto dengan kamera'),
            onTap: () => Navigator.pop(context, PilihanFoto.kamera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Pilih dari galeri'),
            onTap: () => Navigator.pop(context, PilihanFoto.galeri),
          ),
          if (adaFoto)
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Warna.galatTeks),
              title: const Text('Hapus foto', style: TextStyle(color: Warna.galatTeks)),
              onTap: () => Navigator.pop(context, PilihanFoto.hapus),
            ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Text('JPG atau PNG, paling besar 2 MB. Foto diperkecil dan data lokasi dibuang sebelum disimpan.',
                style: TextStyle(fontSize: 13, color: Warna.bodyLemah)),
          ),
        ]),
      ),
    );

/// Mengambil foto lewat `pemilih` dan memeriksa ukurannya. Mengembalikan null (dengan pesan bila perlu) bila
/// dibatalkan, kamera atau galeri gagal dibuka, atau foto lebih dari 2 MB.
Future<({Uint8List isi, String nama})?> ambilFoto(BuildContext context, PemilihFoto pemilih, ImageSource sumber) async {
  final XFile? berkas;
  try {
    berkas = await pemilih(sumber);
  } on Exception {
    if (context.mounted) {
      pesan(context, sumber == ImageSource.camera ? 'Kamera tidak dapat dibuka.' : 'Galeri tidak dapat dibuka.',
          galat: true);
    }
    return null;
  }
  if (berkas == null) return null;
  final isi = await berkas.readAsBytes();
  if (isi.length > maksFoto) {
    if (context.mounted) pesan(context, 'Ukuran foto paling besar 2 MB. Pilih foto lain.', galat: true);
    return null;
  }
  return (isi: isi, nama: berkas.name);
}

/// Dialog konfirmasi hapus foto. `isi` menjelaskan apa yang tampil sesudahnya.
Future<bool> konfirmasiHapusFoto(BuildContext context, {required String judul, required String isi}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(judul),
        content: Text(isi),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Warna.galatTeks),
            child: const Text('Hapus'),
          ),
        ],
      ),
    ) ??
    false;

import 'package:flutter/material.dart';

import '../keamanan.dart';
import '../tema.dart';

/// Tata letak halaman PIN (layar kunci dan pengaturan PIN).
///
/// Bagian atas: [kepala], enam penanda angka PIN (hijau bila terisi, abu-abu bila belum), dan [bawahPenanda] (tombol
/// sidik jari, pesan galat, tautan lupa PIN). Papan angka melebar penuh di bagian bawah layar, dekat ibu jari, dengan
/// tombol Reset dan Hapus di kiri dan kanan angka 0. Angka PIN tidak pernah ditampilkan.
class PapanPin extends StatelessWidget {
  const PapanPin({
    super.key,
    required this.nilai,
    required this.onAngka,
    required this.onHapus,
    required this.onReset,
    this.kepala = const [],
    this.bawahPenanda = const [],
    this.aktif = true,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 12),
  });

  final String nilai;
  final ValueChanged<String> onAngka;
  final VoidCallback onHapus;
  final VoidCallback onReset;
  final List<Widget> kepala;
  final List<Widget> bawahPenanda;
  final bool aktif;
  /// Jarak isi bagian atas; halaman yang memakai JudulHalaman (sudah berjarak sendiri) memakai jarak kiri-kanan 0.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    const n = KunciAplikasi.panjangPin;
    return Column(children: [
      Expanded(
        child: SingleChildScrollView(
          padding: padding,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ...kepala,
            const SizedBox(height: 20),
            Semantics(
              liveRegion: true,
              label: '${nilai.length} dari $n angka PIN terisi',
              excludeSemantics: true,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < n; i++) _Penanda(terisi: i < nilai.length),
              ]),
            ),
            ...bawahPenanda,
          ]),
        ),
      ),
      _PapanAngka(nilai: nilai, n: n, aktif: aktif, onAngka: onAngka, onHapus: onHapus, onReset: onReset),
    ]);
  }
}

/// Penanda satu angka PIN: lingkaran hijau penuh bila terisi; lingkaran abu-abu bergaris bila belum, sehingga
/// perbedaannya tidak hanya warna.
class _Penanda extends StatelessWidget {
  const _Penanda({required this.terisi});
  final bool terisi;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        width: 18,
        height: 18,
        margin: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: terisi ? Warna.amanTeks : Warna.garis,
          border: Border.all(color: terisi ? Warna.amanTeks : Warna.garisTegas, width: 2),
        ),
      );
}

/// Papan angka selebar layar: empat baris tiga tombol yang melebar mengikuti lebar layar. Baris terakhir berisi
/// Reset, 0, dan Hapus. Tombol fungsi bergaris tanpa latar agar terbedakan dari tombol angka berlatar.
class _PapanAngka extends StatelessWidget {
  const _PapanAngka({
    required this.nilai,
    required this.n,
    required this.aktif,
    required this.onAngka,
    required this.onHapus,
    required this.onReset,
  });
  final String nilai;
  final int n;
  final bool aktif;
  final ValueChanged<String> onAngka;
  final VoidCallback onHapus;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    Widget angka(String d) => Expanded(
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Semantics(
              button: true,
              label: d,
              excludeSemantics: true,
              child: SizedBox(
                height: 60,
                child: FilledButton.tonal(
                  onPressed: aktif && nilai.length < n ? () => onAngka(d) : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: Warna.brand50,
                    foregroundColor: Warna.brand900,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
                    padding: EdgeInsets.zero,
                  ),
                  child: Text(d, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ),
        );
    final adaIsi = aktif && nilai.isNotEmpty;
    Widget fungsi(String label, IconData ikon, String petunjuk, VoidCallback aksi) => Expanded(
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Tooltip(
              message: petunjuk,
              child: SizedBox(
                height: 60,
                child: OutlinedButton(
                  onPressed: adaIsi ? aksi : null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Warna.brand900,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
                    padding: EdgeInsets.zero,
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(ikon, size: 22),
                    const SizedBox(height: 2),
                    Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
            ),
          ),
        );
    return Container(
      decoration: const BoxDecoration(color: Warna.permukaan, border: Border(top: BorderSide(color: Warna.garis))),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [angka('1'), angka('2'), angka('3')]),
          Row(children: [angka('4'), angka('5'), angka('6')]),
          Row(children: [angka('7'), angka('8'), angka('9')]),
          Row(children: [
            fungsi('Reset', Icons.restart_alt, 'Kosongkan semua angka PIN', onReset),
            angka('0'),
            fungsi('Hapus', Icons.backspace_outlined, 'Hapus angka terakhir', onHapus),
          ]),
        ]),
      ),
    );
  }
}

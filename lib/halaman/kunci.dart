import 'package:flutter/material.dart';

import '../main.dart';
import '../tema.dart';
import '../widget/isian.dart';
import '../widget/papan_pin.dart';
import '../widget/umum.dart';

/// Layar kunci: muncul saat aplikasi dibuka dengan sesi tersimpan, atau kembali dari latar belakang lebih dari
/// satu menit, bila PIN aktif. Bila sidik jari aktif, dialog sidik jari langsung muncul dengan PIN sebagai cadangan.
class HalamanKunci extends StatefulWidget {
  const HalamanKunci({super.key});

  @override
  State<HalamanKunci> createState() => _HalamanKunciState();
}

class _HalamanKunciState extends State<HalamanKunci> {
  String _pin = '';
  String? _galat;
  bool _proses = false;
  bool _biometrik = false;
  bool _awal = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_awal) {
      _awal = false;
      _siapkan();
    }
  }

  Future<void> _siapkan() async {
    final aktif = await SesiScope.of(context).kunci.biometrikAktif();
    if (!mounted) return;
    setState(() => _biometrik = aktif);
    if (aktif) await _sidikJari();
  }

  Future<void> _sidikJari() async {
    final sesi = SesiScope.of(context);
    if (await sesi.kunci.biometrik.autentikasi('Buka SiLAKES Analyzer dengan sidik jari')) sesi.bukaKunci();
  }

  Future<void> _angka(String d) async {
    if (_proses) return;
    setState(() {
      _pin += d;
      _galat = null;
    });
    if (_pin.length < 6) return;
    final sesi = SesiScope.of(context);
    setState(() => _proses = true);
    final hasil = await sesi.kunci.periksa(sesi.pengguna!['id_pengguna'] as int, _pin);
    if (!mounted) return;
    if (hasil.benar) {
      sesi.bukaKunci();
      return;
    }
    if (hasil.sisa == 0) {
      await sesi.keluarDariKunci(karenaSalah: true);
      return;
    }
    setState(() {
      _proses = false;
      _pin = '';
      _galat = 'PIN salah. Sisa ${hasil.sisa} percobaan. Setelah habis, Anda wajib masuk dengan kata sandi.';
    });
  }

  Future<void> _lupaPin() async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Lupa PIN?'),
        content: const Text('PIN dan sidik jari di ponsel ini akan dinonaktifkan, lalu Anda masuk lagi dengan '
            'username dan kata sandi. PIN dapat dibuat ulang di tab Akun.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Masuk dengan kata sandi')),
        ],
      ),
    );
    if (ya == true && mounted) await SesiScope.of(context).keluarDariKunci(karenaSalah: false);
  }

  @override
  Widget build(BuildContext context) {
    final nama = SesiScope.of(context).pengguna?['nama'] as String? ?? '';
    return Scaffold(
      backgroundColor: Warna.permukaan,
      body: SafeArea(
        child: PapanPin(
          nilai: _pin,
          aktif: !_proses,
          onAngka: _angka,
          onHapus: () => setState(() => _pin = _pin.substring(0, _pin.length - 1)),
          onReset: () => setState(() => _pin = ''),
          padding: const EdgeInsets.fromLTRB(16, 32, 16, 12),
          kepala: [
            const Center(child: Logo(ukuran: 64)),
            const SizedBox(height: 12),
            Text('Halo, $nama',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Warna.brand900)),
            const SizedBox(height: 4),
            Text(
              _biometrik
                  ? 'Sentuh sensor sidik jari, atau masukkan PIN untuk membuka aplikasi.'
                  : 'Masukkan PIN untuk membuka aplikasi.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Warna.bodyLemah),
            ),
          ],
          bawahPenanda: [
            if (_biometrik) ...[
              const SizedBox(height: 12),
              Center(
                child: OutlinedButton.icon(
                  onPressed: _proses ? null : _sidikJari,
                  style: OutlinedButton.styleFrom(minimumSize: const Size(44, 48)),
                  icon: const Icon(Icons.fingerprint, size: 26),
                  label: const Text('Gunakan sidik jari'),
                ),
              ),
            ],
            if (_galat != null) ...[const SizedBox(height: 12), KotakPesan(_galat!)],
            const SizedBox(height: 4),
            Center(
              child: TextButton(
                onPressed: _proses ? null : _lupaPin,
                style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                child: const Text('Lupa PIN? Masuk dengan kata sandi'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

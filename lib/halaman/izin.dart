import 'package:flutter/material.dart';

import '../main.dart';
import '../push.dart';
import '../tema.dart';
import '../widget/isian.dart';
import '../widget/umum.dart';

/// Gerbang izin: aplikasi baru dapat dipakai setelah notifikasi perangkat diizinkan. Izin diperiksa saat aplikasi
/// dibuka dan setiap kali kembali ke depan layar, sehingga notifikasi yang dimatikan lewat pengaturan Android
/// menutup aplikasi lagi dengan halaman ini.
class GerbangIzin extends StatefulWidget {
  const GerbangIzin({super.key, required this.push, required this.child});
  final Push push;
  final Widget child;

  @override
  State<GerbangIzin> createState() => _GerbangIzinState();
}

class _GerbangIzinState extends State<GerbangIzin> with WidgetsBindingObserver {
  bool? _diizinkan;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _periksa();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _periksa();
  }

  Future<void> _periksa() async {
    final ok = await widget.push.izinNotifikasi();
    if (mounted && ok != _diizinkan) setState(() => _diizinkan = ok);
  }

  @override
  Widget build(BuildContext context) => switch (_diizinkan) {
    null => const HalamanSplash(),
    true => widget.child,
    false => HalamanIzin(push: widget.push, onDiizinkan: () => setState(() => _diizinkan = true)),
  };
}

/// Halaman izin aplikasi: daftar izin yang dipakai, dengan notifikasi sebagai izin wajib. Tidak ada tombol lewati.
class HalamanIzin extends StatefulWidget {
  const HalamanIzin({super.key, required this.push, required this.onDiizinkan});
  final Push push;
  final VoidCallback onDiizinkan;

  @override
  State<HalamanIzin> createState() => _HalamanIzinState();
}

class _HalamanIzinState extends State<HalamanIzin> {
  bool _proses = false;
  bool _ditolak = false;

  Future<void> _izinkan() async {
    setState(() => _proses = true);
    final ok = await widget.push.mintaIzinNotifikasi();
    if (!mounted) return;
    if (ok) {
      widget.onDiizinkan();
      return;
    }
    setState(() {
      _proses = false;
      _ditolak = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Warna.permukaan,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 32, 16, 24),
          children: [
            const Center(child: Logo(ukuran: 64)),
            const SizedBox(height: 16),
            const Text(
              'Izin Aplikasi',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Warna.brand900),
            ),
            const SizedBox(height: 6),
            const Text(
              'SiLAKES Analyzer memerlukan izin berikut sebelum dapat dipakai.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Warna.bodyLemah),
            ),
            const SizedBox(height: 20),
            Kartu(
              tebal: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.notifications_active_outlined, color: Warna.brand700, size: 28),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Notifikasi',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Warna.brand900),
                        ),
                      ),
                      Lencana('Wajib', isi: true),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Memberi tahu profil baru yang perlu ditinjau, pemberitahuan dan pesan admin, balasan tiket layanan '
                    'pelanggan, dan peristiwa keamanan akun seperti kata sandi yang diubah. Aplikasi tidak dapat dipakai tanpa izin ini.',
                    style: TextStyle(fontSize: 14, color: Warna.body, height: 1.4),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        _ditolak ? Icons.block : Icons.radio_button_unchecked,
                        size: 18,
                        color: _ditolak ? Warna.galatTeks : Warna.bodyLemah,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _ditolak ? 'Ditolak' : 'Belum diizinkan',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _ditolak ? Warna.galatTeks : Warna.bodyLemah,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Kartu(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.photo_camera_outlined, color: Warna.bodyLemah),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Kamera dan galeri hanya dibuka saat Anda mengganti foto profil, dan sidik jari hanya dipakai bila '
                      'Anda mengaktifkannya di tab Akun. Keduanya tidak memerlukan izin terpisah.',
                      style: TextStyle(fontSize: 13, color: Warna.bodyLemah, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
            if (_ditolak) ...[
              const SizedBox(height: 16),
              const KotakPesan(
                'Notifikasi belum diizinkan. Ketuk Buka Pengaturan, aktifkan Notifikasi untuk SiLAKES '
                'Analyzer, lalu kembali ke aplikasi ini.',
              ),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _proses ? null : _izinkan,
              icon: const Icon(Icons.notifications_active_outlined),
              label: const Text('Izinkan Notifikasi'),
            ),
            if (_ditolak) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: widget.push.bukaPengaturanNotifikasi,
                icon: const Icon(Icons.settings_outlined),
                label: const Text('Buka Pengaturan'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

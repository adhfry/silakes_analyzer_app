import 'package:flutter/material.dart';

import '../format.dart' as fmt;
import '../main.dart';
import '../tema.dart';
import '../widget/foto_akun.dart';
import '../widget/umum.dart';
import 'atur_pin.dart';
import 'pesan_admin.dart';
import 'tiket.dart';
import 'ubah_profil.dart';
import 'ubah_sandi.dart';

/// Menu Akun pada navigasi bawah: identitas dan foto akun, keamanan akun (ubah dan lupa kata sandi), dan logout.
class HalamanAkun extends StatefulWidget {
  const HalamanAkun({super.key, this.kembali, this.pemilihFoto = pilihFotoBawaan});
  final VoidCallback? kembali;
  final PemilihFoto pemilihFoto;

  @override
  State<HalamanAkun> createState() => _HalamanAkunState();
}

class _HalamanAkunState extends State<HalamanAkun> {
  bool _awal = true;
  bool _pinAktif = false;
  bool _biometrikAktif = false;
  bool _biometrikTersedia = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_awal) {
      _awal = false;
      _muatKunci();
    }
  }

  Future<void> _muatKunci() async {
    final kunci = SesiScope.of(context).kunci;
    final pin = await kunci.pinAktif();
    final bio = await kunci.biometrikAktif();
    final tersedia = await kunci.biometrik.tersedia();
    if (!mounted) return;
    setState(() {
      _pinAktif = pin;
      _biometrikAktif = bio;
      _biometrikTersedia = tersedia;
    });
  }

  Future<bool> _bukaAturPin(ModePin mode) async =>
      await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => HalamanAturPin(mode: mode))) ?? false;

  Future<void> _aturPin(bool aktifkan) async {
    final selesai = await _bukaAturPin(aktifkan ? ModePin.buat : ModePin.matikan);
    if (!mounted) return;
    await _muatKunci();
    if (!selesai || !mounted) return;
    if (!aktifkan) {
      pesan(context, 'PIN dan sidik jari dinonaktifkan.');
      return;
    }
    pesan(context, 'PIN aktif. Aplikasi meminta PIN saat dibuka.');
    if (_biometrikTersedia) await _sarankanBiometrik();
  }

  /// Setelah PIN aktif, pengguna ditawari sidik jari sekaligus mengaktifkannya dari dialog yang sama.
  Future<void> _sarankanBiometrik() async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.fingerprint, size: 40, color: Warna.brand700),
        title: const Text('Aktifkan sidik jari juga?'),
        content: const Text(
          'Buka aplikasi lebih cepat dengan sidik jari. PIN tetap dapat dipakai bila sidik jari '
          'tidak terbaca.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Nanti')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Aktifkan')),
        ],
      ),
    );
    if (ya == true && mounted) await _aturBiometrik(true);
  }

  Future<void> _aturBiometrik(bool aktifkan) async {
    final sesi = SesiScope.of(context);
    if (aktifkan && !await sesi.kunci.biometrik.autentikasi('Konfirmasi sidik jari untuk mengaktifkannya')) {
      if (mounted) pesan(context, 'Sidik jari belum dikenali. Sidik jari tidak diaktifkan.', galat: true);
      return;
    }
    await sesi.kunci.aturBiometrik(aktifkan);
    await _muatKunci();
    if (mounted) pesan(context, aktifkan ? 'Sidik jari aktif untuk membuka aplikasi.' : 'Sidik jari dinonaktifkan.');
  }

  Future<void> _ubahPin() async {
    if (await _bukaAturPin(ModePin.ubah) && mounted) pesan(context, 'PIN berhasil diubah.');
  }

  String get _keteranganBiometrik {
    if (!_pinAktif) return 'Aktifkan PIN terlebih dahulu; PIN menjadi cadangan bila sidik jari tidak terbaca.';
    if (!_biometrikTersedia) return 'Ponsel ini tidak mendukung sidik jari atau belum ada sidik jari yang terdaftar.';
    return _biometrikAktif
        ? 'Aplikasi dibuka dengan sidik jari, PIN sebagai cadangan.'
        : 'Buka aplikasi dengan sidik jari.';
  }

  Future<void> _keluar() async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar dari aplikasi?'),
        content: const Text('Anda perlu memasukkan kata sandi lagi untuk masuk.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Keluar')),
        ],
      ),
    );
    if (ya == true && mounted) await SesiScope.of(context).keluar();
  }

  Future<void> _ubahProfil() async {
    final hasil = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => HalamanUbahProfil(pemilihFoto: widget.pemilihFoto)),
    );
    if (hasil != null && mounted) pesan(context, hasil);
  }

  Future<void> _ubahSandi() async {
    final hasil = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const HalamanUbahSandi()));
    if (hasil != null && mounted) pesan(context, hasil);
  }

  @override
  Widget build(BuildContext context) {
    final p = SesiScope.of(context).pengguna!;
    final admin = p['peran'] == 'admin';
    final email = p['email'] as String?;
    final daftar = ListView(
      padding: EdgeInsets.only(bottom: admin ? 0 : 80),
      children: [
        KepalaSub('Akun', kembali: widget.kembali),
        const JudulHalaman('Akun', 'Akun yang sedang digunakan pada aplikasi ini.'),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Kartu(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Avatar(fmt.inisial(p['nama'] as String), ukuran: 72, foto: fotoAkun(context, p)),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p['nama'] as String,
                                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                              ),
                              Text('@${p['username']}', style: const TextStyle(fontSize: 13, color: Warna.bodyLemah)),
                              const SizedBox(height: 6),
                              Lencana(admin ? 'Admin' : 'Petugas Laboratorium'),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Email panjang dilipat, tidak dipotong, karena alamat ini tujuan kode OTP.
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(Icons.mail_outline, size: 18, color: Warna.bodyLemah),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            email ?? 'Belum ada email',
                            style: TextStyle(fontSize: 14, color: email == null ? Warna.bodyLemah : Warna.body),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (email == null)
                      const Text(
                        'Email diperlukan untuk kode OTP. Minta admin menambahkan email atau menautkan akun ke data '
                        'pegawai SiLAKES.',
                        style: TextStyle(fontSize: 13, color: Warna.bodyLemah),
                      ),
                    const SizedBox(height: 10),
                    Tooltip(
                      message: 'Ubah foto, nama, dan email akun dalam satu form',
                      child: OutlinedButton.icon(
                        onPressed: _ubahProfil,
                        icon: const Icon(Icons.manage_accounts_outlined),
                        label: const Text('Ubah Profil'),
                      ),
                    ),
                  ],
                ),
              ),
              if (!admin) ...[
                const SizedBox(height: 12),
                Kartu(
                  padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
                  child: Material(
                    type: MaterialType.transparency,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.campaign_outlined),
                      title: const Text('Pemberitahuan dan pesan admin'),
                      subtitle: const Text('Baca pemberitahuan dan pesan dari admin, lalu balas bila perlu.'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () =>
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const HalamanPesanAdmin())),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Kartu(
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
                // Material transparan di dalam kartu agar efek sentuh ListTile terlihat di atas latar kartu.
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const JudulKartu('Keamanan Akun', ikon: Icons.shield_outlined),
                      const SizedBox(height: 4),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.lock_reset),
                        title: const Text('Ubah kata sandi'),
                        subtitle: const Text('Masukkan kata sandi saat ini, lalu kode OTP dari email akun.'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _ubahSandi,
                      ),
                      const Divider(),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.pin_outlined),
                        title: const Text('Kunci aplikasi dengan PIN'),
                        subtitle: Text(
                          SesiScope.of(context).ingatSaya
                              ? 'Aplikasi meminta PIN 6 angka saat dibuka dan setelah ditinggal lebih dari 1 menit.'
                              : 'Aplikasi meminta PIN setelah ditinggal lebih dari 1 menit. Tanpa Ingat saya, kata sandi '
                                    'tetap diminta setiap aplikasi dibuka.',
                        ),
                        value: _pinAktif,
                        onChanged: _aturPin,
                      ),
                      if (_pinAktif)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.password),
                          title: const Text('Ubah PIN'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _ubahPin,
                        ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.fingerprint),
                        title: const Text('Buka dengan sidik jari'),
                        subtitle: Text(_keteranganBiometrik),
                        value: _biometrikAktif,
                        onChanged: _pinAktif && _biometrikTersedia ? _aturBiometrik : null,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(onPressed: _keluar, icon: const Icon(Icons.logout), label: const Text('Keluar')),
            ],
          ),
        ),
      ],
    );
    // Ruang bawah 80 dp pada akun petugas: tombol Butuh Bantuan (TombolBantuanAkun) tidak menutupi tombol Keluar.
    return daftar;
  }
}

/// Tombol Butuh Bantuan untuk tab Akun petugas. Dipasang pada Scaffold shell petugas, bukan pada halaman akun,
/// agar Flutter mengangkat tombol ini di atas pesan singkat (SnackBar) yang tampil pada Scaffold yang sama.
/// Layanan pelanggan (saran, kritik, laporan bug) hanya dibuka dari tombol ini.
class TombolBantuanAkun extends StatelessWidget {
  const TombolBantuanAkun({super.key});

  @override
  Widget build(BuildContext context) {
    final sesi = SesiScope.of(context);
    return TombolBantuan(
      sesiAktif: ((sesi.belumDibaca['tiket_aktif'] as int?) ?? 0) > 0,
      onPressed: () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const HalamanDaftarTiket()));
        await sesi.segarkanLonceng();
      },
    );
  }
}

/// Tombol mengambang Butuh Bantuan dengan ikon layanan pelanggan. Titik merah berkedip selama ada tiket yang sedang
/// diproses admin, yaitu sesi obrolan dengan admin masih berjalan.
class TombolBantuan extends StatelessWidget {
  const TombolBantuan({super.key, required this.sesiAktif, required this.onPressed});
  final bool sesiAktif;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: sesiAktif ? 'Sesi obrolan dengan admin sedang berjalan' : null,
      child: FloatingActionButton.extended(
        heroTag: 'bantuan',
        tooltip: 'Saran, kritik, dan laporan bug ke admin',
        backgroundColor: Warna.brand700,
        foregroundColor: Colors.white,
        onPressed: onPressed,
        icon: Stack(
          clipBehavior: Clip.none,
          children: [
            const Icon(Icons.support_agent),
            if (sesiAktif) const Positioned(right: -3, top: -3, child: TitikSesiAktif()),
          ],
        ),
        label: const Text('Butuh Bantuan?', style: TextStyle(fontWeight: FontWeight.w600)),
      ),
    );
  }
}

/// Titik merah bergaris putih yang meredup dan menyala bergantian (0,8 detik) sebagai tanda sesi obrolan berjalan.
/// Bila animasi dimatikan di pengaturan aksesibilitas Android, titik tetap menyala tanpa berkedip.
class TitikSesiAktif extends StatefulWidget {
  const TitikSesiAktif({super.key = const Key('titik_sesi_aktif')});

  @override
  State<TitikSesiAktif> createState() => _TitikSesiAktifState();
}

class _TitikSesiAktifState extends State<TitikSesiAktif> with SingleTickerProviderStateMixin {
  late final _kedip = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
  late final _redup = Tween<double>(begin: 0.25, end: 1).animate(_kedip);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _kedip
        ..stop()
        ..value = 1;
    } else if (!_kedip.isAnimating) {
      _kedip.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _kedip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _redup,
    child: Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: Warna.tandaMerah,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
      ),
    ),
  );
}

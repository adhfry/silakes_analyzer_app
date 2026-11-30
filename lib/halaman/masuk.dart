import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart';
import '../tema.dart';
import '../widget/isian.dart';
import '../widget/umum.dart';
import 'aktivasi.dart';
import 'lupa_sandi.dart';

/// Halaman login sesuai wireframe (b) pada Gambar rancangan splash screen dan login:
/// satu halaman masuk untuk petugas laboratorium dan admin.
class HalamanMasuk extends StatefulWidget {
  const HalamanMasuk({super.key});

  @override
  State<HalamanMasuk> createState() => _HalamanMasukState();
}

class _HalamanMasukState extends State<HalamanMasuk> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _sandi = TextEditingController();
  bool _proses = false;
  bool _tampilSandi = false;
  // Setelah percobaan masuk pertama, pesan galat diperbarui setiap kali isian diubah.
  bool _sudahDicoba = false;
  String? _galat;
  String? _info;
  bool _ingat = false;
  bool _awal = true;

  /// Pilihan "Ingat saya" terakhir dipakai lagi, dan username yang diingat diisi otomatis.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_awal) {
      _awal = false;
      final sesi = SesiScope.of(context);
      _ingat = sesi.ingatSaya;
      _username.text = sesi.usernameIngat ?? '';
    }
  }

  Future<void> _lupaSandi() => _bukaPemulihan(HalamanLupaSandi(identitasAwal: _username.text.trim()));

  Future<void> _aktivasi() => _bukaPemulihan(HalamanAktivasi(usernameAwal: _username.text.trim()));

  /// Lupa kata sandi dan aktivasi akun kembali dengan pesan berhasil; username diisi dan kata sandi dikosongkan.
  Future<void> _bukaPemulihan(Widget halaman) async {
    final hasil = await Navigator.push<HasilLupaSandi>(context, MaterialPageRoute(builder: (_) => halaman));
    if (hasil == null || !mounted) return;
    if (!hasil.identitas.contains('@')) _username.text = hasil.identitas;
    _sandi.clear();
    setState(() {
      _info = hasil.pesan;
      _galat = null;
    });
  }

  Future<void> _masuk() async {
    if (!_sudahDicoba) setState(() => _sudahDicoba = true);
    if (!_form.currentState!.validate()) return;
    setState(() {
      _proses = true;
      _galat = null;
      _info = null;
    });
    try {
      await SesiScope.of(context).masukDengan(_username.text.trim(), _sandi.text, ingat: _ingat);
    } on ApiGalat catch (e) {
      if (mounted) setState(() => _galat = e.pesan);
    } finally {
      if (mounted) setState(() => _proses = false);
    }
  }

  bool get _berubah =>
      _username.text.isNotEmpty ||
      _sandi.text.isNotEmpty ||
      _galat != null ||
      _info != null ||
      SesiScope.of(context).pesanSesi != null ||
      SesiScope.of(context).infoSesi != null;

  void _reset() {
    _form.currentState!.reset();
    _username.clear();
    _sandi.clear();
    SesiScope.of(context).hapusPesan();
    setState(() {
      _sudahDicoba = false;
      _galat = null;
      _info = null;
      _tampilSandi = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final galat = _galat ?? SesiScope.of(context).pesanSesi;
    final sesiInfo = SesiScope.of(context).infoSesi;
    return Scaffold(
      backgroundColor: Warna.permukaan,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Form(
                      key: _form,
                      autovalidateMode: _sudahDicoba ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
                      onChanged: () => setState(() {}),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Center(child: Logo(ukuran: 96)),
                          const SizedBox(height: 14),
                          const Text(
                            'SiLAKES Analyzer',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: Warna.brand900),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Deteksi Anomali Pra-Analitik Laboratorium Klinis',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 14, color: Warna.bodyLemah),
                          ),
                          const SizedBox(height: 28),
                          IsianBerlabel(
                            'Username',
                            child: TextFormField(
                              controller: _username,
                              autofillHints: const [AutofillHints.username],
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                hintText: 'Masukkan username akun Anda',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                              validator: (v) => (v ?? '').trim().isEmpty ? 'Username wajib diisi.' : null,
                            ),
                          ),
                          const SizedBox(height: 14),
                          IsianBerlabel(
                            'Kata sandi',
                            child: TextFormField(
                              controller: _sandi,
                              obscureText: !_tampilSandi,
                              autofillHints: const [AutofillHints.password],
                              onFieldSubmitted: (_) => _masuk(),
                              validator: (v) => (v ?? '').isEmpty ? 'Kata sandi wajib diisi.' : null,
                              decoration: InputDecoration(
                                hintText: 'Masukkan kata sandi akun Anda',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  tooltip: _tampilSandi ? 'Sembunyikan kata sandi' : 'Tampilkan kata sandi',
                                  icon: Icon(_tampilSandi ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                                  onPressed: () => setState(() => _tampilSandi = !_tampilSandi),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Tooltip(
                                  message: 'Tetap masuk setelah aplikasi ditutup dan isi username otomatis',
                                  child: CheckboxListTile(
                                    value: _ingat,
                                    onChanged: _proses ? null : (v) => setState(() => _ingat = v ?? false),
                                    title: const Text('Ingat saya', style: TextStyle(fontSize: 14)),
                                    controlAffinity: ListTileControlAffinity.leading,
                                    contentPadding: EdgeInsets.zero,
                                    visualDensity: VisualDensity.compact,
                                    activeColor: Warna.brand700,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: _proses ? null : _lupaSandi,
                                style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                                child: const Text('Lupa kata sandi?'),
                              ),
                            ],
                          ),
                          if (galat != null) ...[const SizedBox(height: 10), KotakPesan(galat)],
                          if (galat == null && (_info ?? sesiInfo) != null) ...[
                            const SizedBox(height: 10),
                            KotakPesan((_info ?? sesiInfo)!, galat: false),
                          ],
                          const SizedBox(height: 8),
                          BarisReset(
                            adaWajib: false,
                            onReset: _proses || !_berubah ? null : _reset,
                            keteranganReset: 'Kosongkan username, kata sandi, dan pesan galat',
                          ),
                          const SizedBox(height: 8),
                          FilledButton(
                            onPressed: _proses ? null : _masuk,
                            child: _proses
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                                  )
                                : const Text('Masuk'),
                          ),
                          const SizedBox(height: 8),
                          Tooltip(
                            message: 'Untuk akun baru yang menerima email undangan dari admin',
                            child: TextButton.icon(
                              onPressed: _proses ? null : _aktivasi,
                              style: TextButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                              icon: const Icon(Icons.mark_email_read_outlined),
                              label: const Text('Aktifkan akun dengan kode undangan'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: Text(
                '© 2026 Skripsi Ahda Firly Barori · NIM 2302310186\n'
                'Program Studi Informatika, Fakultas Sains dan Teknologi\n'
                'Universitas Bahaudin Mudhary Madura',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Warna.bodyLemah, height: 1.45),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

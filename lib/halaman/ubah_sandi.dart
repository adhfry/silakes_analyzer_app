import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart';
import '../sesi.dart';
import '../widget/isian.dart';
import '../widget/kode_otp.dart';
import '../widget/umum.dart';
import 'lupa_sandi.dart' show AturanSandi, HalamanLupaSandi, HasilLupaSandi, periksaSandiBaru;

/// Kunci penyimpanan aman untuk permintaan ubah kata sandi yang sedang berjalan.
const kunciUbahSandi = 'otp_ubah_sandi';

/// Ubah kata sandi dari tab Akun: kata sandi saat ini, kata sandi baru, dan konfirmasinya, lalu kode OTP yang dikirim
/// ke email akun. Kata sandi baru baru berlaku sesudah kode benar.
///
/// Seperti lupa kata sandi, permintaan yang sedang berjalan disimpan (hanya token permintaan, tanpa kata sandi),
/// sehingga halaman yang dibuka ulang melanjutkan hitung mundur dari server tanpa mengirim kode baru.
class HalamanUbahSandi extends StatefulWidget {
  const HalamanUbahSandi({super.key});

  @override
  State<HalamanUbahSandi> createState() => _HalamanUbahSandiState();
}

class _HalamanUbahSandiState extends State<HalamanUbahSandi> with WidgetsBindingObserver {
  late final Sesi _sesi;
  bool _awal = true;
  bool _memulihkan = true;
  bool _langkahKode = false;
  bool _proses = false;
  bool _sudahDicoba = false;
  String? _galat;
  String? _info;

  final _form = GlobalKey<FormState>();
  final _saatIni = TextEditingController();
  final _baru = TextEditingController();
  final _konfirmasi = TextEditingController();
  final _kode = TextEditingController();
  bool _tampilSandi = false;

  String? _token;
  String _status = 'aktif';
  int _sisaPercobaan = 5;
  DateTime? _berlakuSampai;
  DateTime? _kirimUlangPada;
  DateTime? _cobaLagiPada;
  Timer? _detak;

  int get _idPengguna => _sesi.pengguna!['id_pengguna'] as int;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _detak = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _langkahKode) setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_awal) {
      _awal = false;
      _sesi = SesiScope.of(context);
      _pulihkan();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _detak?.cancel();
    for (final c in [_saatIni, _baru, _konfirmasi, _kode]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _langkahKode && _token != null) _segarkan();
  }

  void _terapkan(Json d) {
    final kini = DateTime.now();
    _token = d['token_permintaan'] as String;
    _status = d['status'] as String? ?? 'aktif';
    _berlakuSampai = kini.add(Duration(seconds: d['berlaku_dalam'] as int? ?? 0));
    _kirimUlangPada = kini.add(Duration(seconds: d['kirim_ulang_dalam'] as int? ?? 0));
    _sisaPercobaan = d['sisa_percobaan'] as int? ?? _sisaPercobaan;
    _cobaLagiPada = kini.add(Duration(seconds: d['coba_lagi_dalam'] as int? ?? 0));
  }

  Future<void> _simpanPermintaan() =>
      _sesi.tulisAman(kunciUbahSandi, {'id_pengguna': _idPengguna, 'token_permintaan': _token});

  Future<void> _pulihkan() async {
    final simpan = await _sesi.bacaAman(kunciUbahSandi);
    if (simpan != null) {
      // Permintaan milik akun lain di perangkat yang sama tidak dilanjutkan.
      if (simpan['id_pengguna'] == _idPengguna && simpan['token_permintaan'] != null) {
        _token = simpan['token_permintaan'] as String;
        await _segarkan();
      } else {
        await _sesi.tulisAman(kunciUbahSandi, null);
      }
    }
    if (mounted) setState(() => _memulihkan = false);
  }

  Future<void> _segarkan() async {
    try {
      _terapkan(await _sesi.api.statusOtp(_token!));
      if (_status == 'dipakai' || _status == 'diganti') {
        await _kembaliKeIsian(info: 'Permintaan kode sebelumnya sudah selesai atau diganti. Isi ulang bila perlu.');
        return;
      }
      _langkahKode = true;
    } on ApiGalat catch (e) {
      if (e.kode == 404) {
        await _kembaliKeIsian(info: 'Permintaan kode sebelumnya tidak ditemukan. Isi ulang kata sandi.');
        return;
      }
      _langkahKode = true;
      _galat = e.pesan;
    }
    if (mounted) setState(() {});
  }

  Future<void> _kembaliKeIsian({String? info}) async {
    await _sesi.tulisAman(kunciUbahSandi, null);
    _token = null;
    _kode.clear();
    if (!mounted) return;
    setState(() {
      _langkahKode = false;
      _status = 'aktif';
      _sisaPercobaan = 5;
      _sudahDicoba = false;
      _galat = null;
      _info = info;
    });
  }

  Future<void> _jalankan(Future<void> Function() aksi) async {
    if (!_sudahDicoba) setState(() => _sudahDicoba = true);
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _proses = true;
      _galat = null;
    });
    try {
      await aksi();
    } finally {
      if (mounted) setState(() => _proses = false);
    }
  }

  Future<void> _mintaKode() => _jalankan(() async {
        try {
          final d = await _sesi.api.ubahSandi(_saatIni.text, _baru.text, _konfirmasi.text);
          _terapkan(d);
          await _simpanPermintaan();
          // Kata sandi tidak disimpan di aplikasi; layanan menyimpan hash kata sandi baru sampai kode benar.
          _saatIni.clear();
          _baru.clear();
          _konfirmasi.clear();
          setState(() {
            _info = d['pesan'] as String?;
            _sudahDicoba = false;
            _langkahKode = true;
          });
        } on ApiGalat catch (e) {
          setState(() => _galat = e.pesan);
        }
      });

  Future<void> _kirimUlang() async {
    setState(() {
      _proses = true;
      _galat = null;
    });
    try {
      final d = await _sesi.api.ubahSandiKirimUlang(_token!);
      _terapkan(d);
      await _simpanPermintaan();
      setState(() {
        _info = d['pesan'] as String?;
        _kode.clear();
      });
    } on ApiGalat catch (e) {
      if (e.kode == 404) {
        await _kembaliKeIsian(info: 'Permintaan kode tidak ditemukan. Isi ulang kata sandi.');
      } else {
        setState(() {
          _galat = e.pesan;
          if (e.kirimUlangDalam != null) _kirimUlangPada = DateTime.now().add(Duration(seconds: e.kirimUlangDalam!));
        });
      }
    } finally {
      if (mounted) setState(() => _proses = false);
    }
  }

  Future<void> _verifikasi() => _jalankan(() async {
        try {
          final d = await _sesi.api.ubahSandiKonfirmasi(_token!, _kode.text.trim());
          await _sesi.tulisAman(kunciUbahSandi, null);
          await _sesi.perbaruiToken(d['token'] as String, d['pengguna'] as Json);
          if (!mounted) return;
          Navigator.pop<String>(context, d['pesan'] as String? ?? 'Kata sandi berhasil diubah.');
        } on ApiGalat catch (e) {
          if (e.kode == 404) {
            await _kembaliKeIsian(info: 'Permintaan kode tidak ditemukan. Isi ulang kata sandi.');
            return;
          }
          _form.currentState?.reset();
          setState(() {
            _galat = e.pesan;
            _kode.clear();
            _sudahDicoba = false;
            if (e.sisaPercobaan != null) _sisaPercobaan = e.sisaPercobaan!;
            if (e.cobaLagiDalam != null) {
              _cobaLagiPada = DateTime.now().add(Duration(seconds: e.cobaLagiDalam!));
            }
            if (e.kode == 410) _status = 'hangus';
          });
        }
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: _memulihkan
            ? const Kondisi.memuat()
            : Form(
                key: _form,
                autovalidateMode: _sudahDicoba ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
                onChanged: () => setState(() {}),
                child: ListView(children: [
                  const KepalaSub('Ubah Kata Sandi'),
                  JudulHalaman(
                    _langkahKode ? 'Masukkan Kode OTP' : 'Ubah Kata Sandi',
                    _langkahKode
                        ? 'Langkah 2 dari 2. Kata sandi baru berlaku sesudah kode dari email akun benar.'
                        : 'Langkah 1 dari 2. Kode OTP dikirim ke email akun untuk memastikan ini Anda.',
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (_info != null) ...[KotakPesan(_info!, galat: false), const SizedBox(height: 14)],
                      if (_langkahKode)
                        BagianKodeOtp(
                          kode: _kode,
                          status: _status,
                          berlakuSampai: _berlakuSampai,
                          kirimUlangPada: _kirimUlangPada,
                          sisaPercobaan: _sisaPercobaan,
                          cobaLagiPada: _cobaLagiPada,
                          proses: _proses,
                          galat: _galat,
                          onVerifikasi: _verifikasi,
                          onKirimUlang: _kirimUlang,
                          onResetKode: () => setState(() => _kode.clear()),
                          labelGanti: 'Isi ulang kata sandi',
                          onGanti: () => _kembaliKeIsian(),
                        )
                      else
                        ..._isian(),
                    ]),
                  ),
                ]),
              ),
      ),
    );
  }

  /// Kata sandi saat ini terlupa: pindah ke alur lupa kata sandi dengan username akun ini. Kata sandi yang diatur
  /// ulang mengakhiri sesi di perangkat ini, sehingga pengguna diarahkan masuk lagi dengan kata sandi baru.
  Future<void> _lupaSandi() async {
    final nav = Navigator.of(context);
    final hasil = await nav.push<HasilLupaSandi>(MaterialPageRoute(
        builder: (_) => HalamanLupaSandi(identitasAwal: _sesi.pengguna?['username'] as String? ?? '')));
    if (hasil == null || !mounted) return;
    nav.popUntil((r) => r.isFirst);
    await _sesi.keluar(info: 'Kata sandi sudah diatur ulang. Silakan masuk dengan kata sandi baru.');
  }

  Widget _mata() => IconButton(
        tooltip: _tampilSandi ? 'Sembunyikan kata sandi' : 'Tampilkan kata sandi',
        icon: Icon(_tampilSandi ? Icons.visibility_outlined : Icons.visibility_off_outlined),
        onPressed: () => setState(() => _tampilSandi = !_tampilSandi),
      );

  List<Widget> _isian() => [
        IsianBerlabel(
          'Kata sandi saat ini',
          wajib: true,
          child: TextFormField(
            controller: _saatIni,
            obscureText: !_tampilSandi,
            autofillHints: const [AutofillHints.password],
            decoration: InputDecoration(hintText: 'Kata sandi yang dipakai sekarang', suffixIcon: _mata()),
            validator: (v) => (v ?? '').isEmpty ? 'Kata sandi saat ini wajib diisi.' : null,
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _proses ? null : _lupaSandi,
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            child: const Text('Lupa kata sandi saat ini?'),
          ),
        ),
        const SizedBox(height: 4),
        IsianBerlabel(
          'Kata sandi baru',
          wajib: true,
          child: TextFormField(
            controller: _baru,
            obscureText: !_tampilSandi,
            autofillHints: const [AutofillHints.newPassword],
            decoration: InputDecoration(hintText: 'Kata sandi baru untuk akun Anda', suffixIcon: _mata()),
            validator: (v) {
              final pesan = periksaSandiBaru(v ?? '');
              if (pesan != null) return pesan;
              return v == _saatIni.text ? 'Kata sandi baru tidak boleh sama dengan kata sandi saat ini.' : null;
            },
          ),
        ),
        const SizedBox(height: 14),
        IsianBerlabel(
          'Konfirmasi kata sandi baru',
          wajib: true,
          child: TextFormField(
            controller: _konfirmasi,
            obscureText: !_tampilSandi,
            autofillHints: const [AutofillHints.newPassword],
            onFieldSubmitted: (_) => _mintaKode(),
            decoration: InputDecoration(hintText: 'Ketik ulang kata sandi baru', suffixIcon: _mata()),
            validator: (v) => (v ?? '') == _baru.text ? null : 'Konfirmasi tidak sama dengan kata sandi baru.',
          ),
        ),
        // Aturan di bawah kedua isian, sehingga kata sandi baru dan konfirmasinya berdampingan.
        const SizedBox(height: 10),
        AturanSandi(_baru.text),
        if (_galat != null) ...[const SizedBox(height: 14), KotakPesan(_galat!)],
        const SizedBox(height: 8),
        BarisReset(
          onReset: _proses || (_saatIni.text.isEmpty && _baru.text.isEmpty && _konfirmasi.text.isEmpty)
              ? null
              : () {
                  _form.currentState!.reset();
                  _saatIni.clear();
                  _baru.clear();
                  _konfirmasi.clear();
                  setState(() {
                    _sudahDicoba = false;
                    _galat = null;
                  });
                },
          keteranganReset: 'Kosongkan ketiga isian kata sandi',
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _proses ? null : _mintaKode,
          child: _proses
              ? const SizedBox(
                  width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
              : const Text('Kirim Kode ke Email'),
        ),
      ];
}

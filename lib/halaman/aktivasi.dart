import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../main.dart';
import '../sesi.dart';
import '../tema.dart';
import '../widget/isian.dart';
import '../widget/kode_otp.dart';
import '../widget/umum.dart';
import 'lupa_sandi.dart';

/// Kunci penyimpanan aman untuk aktivasi yang kodenya sudah benar tetapi kata sandinya belum dibuat.
const kunciAktivasi = 'aktivasi_akun';

/// Aktivasi akun baru dari admin dalam dua langkah: username dan kode aktivasi dari email undangan, lalu kata sandi
/// buatan pengguna sendiri. Admin tidak pernah mengetahui kata sandi ini.
///
/// Kode yang salah diberi jeda dari server sebelum boleh dicoba lagi: 10, 30, 60, 120 detik, lalu 5 menit. Tombol
/// Periksa Kode menampilkan hitung mundurnya.
///
/// Kode undangan hanya dapat dipakai sekali. Karena itu, setelah kode benar, izin membuat kata sandi (berlaku 60 menit,
/// tanpa hitung mundur di layar) disimpan di penyimpanan aman: bila aplikasi tertutup sebelum kata sandi disimpan,
/// halaman ini melanjutkan langkah 2 tanpa meminta kode lagi.
class HalamanAktivasi extends StatefulWidget {
  const HalamanAktivasi({super.key, this.usernameAwal = ''});
  final String usernameAwal;

  @override
  State<HalamanAktivasi> createState() => _HalamanAktivasiState();
}

class _HalamanAktivasiState extends State<HalamanAktivasi> {
  late final Sesi _sesi;
  bool _awal = true;
  bool _memulihkan = true;
  bool _proses = false;
  bool _sudahDicoba = false;
  bool _langkahSandi = false;
  String? _galat;
  String? _info;
  String? _nama;

  final _form = GlobalKey<FormState>();
  final _kunciKode = GlobalKey<FormFieldState<String>>();
  late final _username = TextEditingController(text: widget.usernameAwal);
  final _kode = TextEditingController();
  final _sandi = TextEditingController();
  final _konfirmasi = TextEditingController();
  bool _tampilSandi = false;

  String? _tokenAtur;
  DateTime? _aturSampai;
  DateTime? _cobaLagiPada;
  Timer? _detak;

  @override
  void initState() {
    super.initState();
    // Hitung mundur jeda kode salah diperbarui setiap detik; batas waktunya berasal dari server.
    _detak = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_langkahSandi && _cobaLagiPada != null) setState(() {});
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
    _detak?.cancel();
    for (final c in [_username, _kode, _sandi, _konfirmasi]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pulihkan() async {
    final simpan = await _sesi.bacaAman(kunciAktivasi);
    if (simpan != null) {
      final sampai = DateTime.fromMillisecondsSinceEpoch(simpan['atur_sampai'] as int? ?? 0);
      if (simpan['token_atur'] != null && sampai.isAfter(DateTime.now())) {
        _username.text = simpan['username'] as String? ?? '';
        _nama = simpan['nama'] as String?;
        _tokenAtur = simpan['token_atur'] as String;
        _aturSampai = sampai;
        _langkahSandi = true;
        _info = 'Kode aktivasi sudah benar. Lanjutkan dengan membuat kata sandi.';
      } else {
        await _sesi.tulisAman(kunciAktivasi, null);
      }
    }
    if (mounted) setState(() => _memulihkan = false);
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

  Future<void> _periksaKode() => _jalankan(() async {
        try {
          final d = await _sesi.api.aktivasiVerifikasi(_username.text.trim().toLowerCase(), _kode.text.trim());
          _tokenAtur = d['token_atur'] as String;
          _aturSampai = DateTime.now().add(Duration(seconds: d['berlaku_dalam'] as int? ?? 600));
          _nama = d['nama'] as String?;
          await _sesi.tulisAman(kunciAktivasi, {
            'username': _username.text.trim().toLowerCase(),
            'nama': _nama,
            'token_atur': _tokenAtur,
            'atur_sampai': _aturSampai!.millisecondsSinceEpoch,
          });
          setState(() {
            _info = null;
            _sudahDicoba = false;
            _langkahSandi = true;
          });
        } on ApiGalat catch (e) {
          // Hanya isian kode yang dikosongkan, tanpa pesan validasi lokal, agar hanya pesan server yang tampil.
          // Username tetap seperti yang diketik.
          _kunciKode.currentState?.reset();
          setState(() {
            _galat = e.pesan;
            _kode.clear();
            _sudahDicoba = false;
            if (e.cobaLagiDalam != null) _cobaLagiPada = DateTime.now().add(Duration(seconds: e.cobaLagiDalam!));
          });
        }
      });

  Future<void> _simpanSandi() => _jalankan(() async {
        try {
          final d = await _sesi.api.aktivasiAtur(_tokenAtur!, _sandi.text, _konfirmasi.text);
          await _sesi.tulisAman(kunciAktivasi, null);
          if (!mounted) return;
          Navigator.pop<HasilLupaSandi>(context, (pesan: d['pesan'] as String, identitas: _username.text.trim()));
        } on ApiGalat catch (e) {
          if (e.kode == 410) {
            await _ulang(info: e.pesan);
          } else {
            setState(() => _galat = e.pesan);
          }
        }
      });

  Future<void> _ulang({String? info}) async {
    await _sesi.tulisAman(kunciAktivasi, null);
    _tokenAtur = null;
    _kode.clear();
    _sandi.clear();
    _konfirmasi.clear();
    _form.currentState?.reset();
    if (!mounted) return;
    setState(() {
      _langkahSandi = false;
      _sudahDicoba = false;
      _galat = null;
      _info = info;
    });
  }

  Widget _tombol(String teks, VoidCallback? aksi) => FilledButton(
        onPressed: _proses ? null : aksi,
        child: _proses
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
            : Text(teks),
      );

  List<Widget> _isiKode() => [
        IsianBerlabel(
          'Username',
          wajib: true,
          child: TextFormField(
            controller: _username,
            autofillHints: const [AutofillHints.username],
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              hintText: 'Username yang tertulis di email undangan',
              prefixIcon: Icon(Icons.person_outline),
            ),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Username wajib diisi.' : null,
          ),
        ),
        const SizedBox(height: 14),
        IsianBerlabel(
          'Kode aktivasi',
          wajib: true,
          child: TextFormField(
            key: _kunciKode,
            controller: _kode,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
            onFieldSubmitted: (_) => _periksaKode(),
            decoration: const InputDecoration(
              hintText: '6 angka dari email undangan',
              prefixIcon: Icon(Icons.pin_outlined),
              counterText: '',
            ),
            validator: (v) => RegExp(r'^\d{6}$').hasMatch(v ?? '') ? null : 'Kode aktivasi berupa 6 angka.',
          ),
        ),
        const SizedBox(height: 14),
        const KotakInfo('Email undangan dikirim saat admin membuat akun Anda. Kode berlaku 72 jam dan hanya dapat '
            'dipakai sekali. Kode yang salah diberi jeda sebelum boleh dicoba lagi: 10 detik, lalu makin lama sampai '
            '5 menit. Bila kode sudah tidak berlaku, minta admin mengirim ulang undangan.'),
        if (_galat != null) ...[const SizedBox(height: 14), KotakPesan(_galat!)],
        const SizedBox(height: 8),
        BarisReset(
          onReset: _proses || (_username.text.isEmpty && _kode.text.isEmpty && _galat == null)
              ? null
              : () {
                  _form.currentState!.reset();
                  _username.clear();
                  _kode.clear();
                  setState(() {
                    _galat = null;
                    _sudahDicoba = false;
                  });
                },
          keteranganReset: 'Kosongkan username dan kode aktivasi',
        ),
        const SizedBox(height: 8),
        Builder(builder: (_) {
          final tunggu = sisaDetik(_cobaLagiPada);
          return tunggu > 0
              ? FilledButton(onPressed: null, child: Text('Coba lagi dalam ${menitDetik(tunggu)}'))
              : _tombol('Periksa Kode', _periksaKode);
        }),
      ];

  List<Widget> _isiSandi() {
    return [
      if (_nama != null) ...[
        Text('Akun $_nama (@${_username.text.trim().toLowerCase()})',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Warna.brand900)),
        const SizedBox(height: 12),
      ],
      IsianSandiBaru(
        sandi: _sandi,
        konfirmasi: _konfirmasi,
        tampil: _tampilSandi,
        onTampil: () => setState(() => _tampilSandi = !_tampilSandi),
        onKirim: _simpanSandi,
        petunjuk: 'Kata sandi yang hanya Anda ketahui',
      ),
      if (_galat != null) ...[const SizedBox(height: 14), KotakPesan(_galat!)],
      const SizedBox(height: 8),
      BarisReset(
        onReset: _proses || (_sandi.text.isEmpty && _konfirmasi.text.isEmpty)
            ? null
            : () {
                _form.currentState!.reset();
                _sandi.clear();
                _konfirmasi.clear();
                setState(() => _sudahDicoba = false);
              },
        keteranganReset: 'Kosongkan kata sandi baru dan konfirmasinya',
      ),
      const SizedBox(height: 8),
      _tombol('Aktifkan Akun', _simpanSandi),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final (judul, keterangan) = _langkahSandi
        ? ('Buat Kata Sandi', 'Langkah 2 dari 2. Kata sandi ini dipakai untuk masuk ke aplikasi.')
        : ('Aktifkan Akun', 'Langkah 1 dari 2. Isi username dan kode aktivasi dari email undangan.');
    return Scaffold(
      body: SafeArea(
        child: _memulihkan
            ? const Kondisi.memuat()
            : Form(
                key: _form,
                autovalidateMode: _sudahDicoba ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
                onChanged: () => setState(() {}),
                child: ListView(children: [
                  const KepalaSub('Aktifkan Akun'),
                  JudulHalaman(judul, keterangan),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (_info != null) ...[KotakPesan(_info!, galat: false), const SizedBox(height: 14)],
                      ...(_langkahSandi ? _isiSandi() : _isiKode()),
                    ]),
                  ),
                ]),
              ),
      ),
    );
  }
}

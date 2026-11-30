import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api.dart';
import '../format.dart' as fmt;
import '../main.dart';
import '../sesi.dart';
import '../tema.dart';
import '../widget/foto_akun.dart';
import '../widget/isian.dart';
import '../widget/kode_otp.dart';
import '../widget/umum.dart';

/// Kunci penyimpanan aman untuk permintaan ubah email yang sedang berjalan (hanya token permintaan).
const kunciUbahEmail = 'otp_ubah_email';

final _polaEmail = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Ubah profil dari tab Akun: foto, nama, dan email dalam satu form.
///
/// Foto dan nama langsung tersimpan. Email baru meminta kata sandi saat ini, lalu kode OTP yang dikirim ke email baru;
/// email akun baru berganti sesudah kode benar. Username dan peran hanya ditampilkan.
class HalamanUbahProfil extends StatefulWidget {
  const HalamanUbahProfil({super.key, this.pemilihFoto = pilihFotoBawaan});
  final PemilihFoto pemilihFoto;

  @override
  State<HalamanUbahProfil> createState() => _HalamanUbahProfilState();
}

class _HalamanUbahProfilState extends State<HalamanUbahProfil> with WidgetsBindingObserver {
  late final Sesi _sesi;
  bool _awal = true;
  bool _memulihkan = true;
  bool _langkahKode = false;
  bool _proses = false;
  bool _sudahDicoba = false;
  String? _galat;
  String? _info;

  final _form = GlobalKey<FormState>();
  final _nama = TextEditingController();
  final _email = TextEditingController();
  final _saatIni = TextEditingController();
  final _kode = TextEditingController();
  bool _tampilSandi = false;

  Uint8List? _fotoIsi;
  String? _fotoNama;
  bool _hapusFoto = false;

  String? _token;
  String _status = 'aktif';
  int _sisaPercobaan = 5;
  DateTime? _berlakuSampai;
  DateTime? _kirimUlangPada;
  DateTime? _cobaLagiPada;
  Timer? _detak;

  Json get _p => _sesi.pengguna!;
  int get _idPengguna => _p['id_pengguna'] as int;
  String get _namaAwal => _p['nama'] as String? ?? '';
  String get _emailAwal => _p['email'] as String? ?? '';
  bool get _adaFotoTersimpan => _p['ada_foto'] == true;
  bool get _emailBerubah => _email.text.trim().toLowerCase() != _emailAwal.toLowerCase();
  bool get _namaBerubah => _nama.text.trim() != _namaAwal;
  bool get _fotoBerubah => _fotoIsi != null || _hapusFoto;
  bool get _berubah => _namaBerubah || _emailBerubah || _fotoBerubah;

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
      _nama.text = _namaAwal;
      _email.text = _emailAwal;
      _pulihkan();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _detak?.cancel();
    for (final c in [_nama, _email, _saatIni, _kode]) {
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
      _sesi.tulisAman(kunciUbahEmail, {'id_pengguna': _idPengguna, 'token_permintaan': _token});

  /// Halaman yang dibuka ulang melanjutkan permintaan kode yang sedang berjalan, tanpa mengirim kode baru.
  Future<void> _pulihkan() async {
    final simpan = await _sesi.bacaAman(kunciUbahEmail);
    if (simpan != null) {
      if (simpan['id_pengguna'] == _idPengguna && simpan['token_permintaan'] != null) {
        _token = simpan['token_permintaan'] as String;
        await _segarkan();
      } else {
        await _sesi.tulisAman(kunciUbahEmail, null);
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
      _info ??= 'Masukkan kode yang dikirim ke email baru.';
    } on ApiGalat catch (e) {
      if (e.kode == 404) {
        await _kembaliKeIsian(info: 'Permintaan kode sebelumnya tidak ditemukan. Isi ulang email baru.');
        return;
      }
      _langkahKode = true;
      _galat = e.pesan;
    }
    if (mounted) setState(() {});
  }

  Future<void> _kembaliKeIsian({String? info}) async {
    await _sesi.tulisAman(kunciUbahEmail, null);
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

  Future<void> _menuFoto() async {
    final adaFoto = _fotoIsi != null || (_adaFotoTersimpan && !_hapusFoto);
    final pilihan = await menuFoto(context, adaFoto: adaFoto);
    if (!mounted || pilihan == null) return;
    if (pilihan == PilihanFoto.hapus) {
      setState(() {
        _fotoIsi = null;
        _fotoNama = null;
        _hapusFoto = _adaFotoTersimpan;
      });
      return;
    }
    final foto = await ambilFoto(
      context,
      widget.pemilihFoto,
      pilihan == PilihanFoto.kamera ? ImageSource.camera : ImageSource.gallery,
    );
    if (foto == null || !mounted) return;
    setState(() {
      _fotoIsi = foto.isi;
      _fotoNama = foto.nama;
      _hapusFoto = false;
    });
  }

  String get _keteranganFoto {
    if (_fotoIsi != null) return 'Foto baru diunggah saat profil disimpan.';
    if (_hapusFoto) return 'Foto dihapus saat profil disimpan. Inisial nama tampil sebagai pengganti.';
    return switch (_p['foto_sumber']) {
      _ when !_adaFotoTersimpan => 'Belum ada foto. Inisial nama tampil sebagai pengganti.',
      'silakes' => 'Foto diambil dari data pegawai SiLAKES.',
      'unggah' => 'Foto diunggah dari aplikasi.',
      _ => 'Foto akun tersimpan.',
    };
  }

  void _reset() {
    _form.currentState!.reset();
    _nama.text = _namaAwal;
    _email.text = _emailAwal;
    _saatIni.clear();
    setState(() {
      _fotoIsi = null;
      _fotoNama = null;
      _hapusFoto = false;
      _sudahDicoba = false;
      _galat = null;
    });
  }

  /// Foto dan nama disimpan lebih dahulu; bila email juga berubah, kode OTP diminta untuk email baru.
  Future<void> _simpan() async {
    if (!_sudahDicoba) setState(() => _sudahDicoba = true);
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _proses = true;
      _galat = null;
    });
    final tersimpan = <String>[];
    try {
      if (_namaBerubah) {
        final d = await _sesi.api.ubahProfil(_nama.text.trim());
        _sesi.perbaruiPengguna(d['pengguna'] as Json);
        tersimpan.add('nama');
      }
      if (_fotoIsi != null) {
        _sesi.perbaruiPengguna(await _sesi.api.unggahFoto(_fotoIsi!, _fotoNama ?? 'foto.jpg'));
        tersimpan.add('foto');
      } else if (_hapusFoto) {
        _sesi.perbaruiPengguna(await _sesi.api.hapusFoto());
        tersimpan.add('foto');
      }
      setState(() {
        _fotoIsi = null;
        _fotoNama = null;
        _hapusFoto = false;
      });
      if (!_emailBerubah) {
        if (mounted) Navigator.pop<String>(context, 'Profil disimpan.');
        return;
      }
      final d = await _sesi.api.ubahEmail(_email.text.trim().toLowerCase(), _saatIni.text);
      _terapkan(d);
      await _simpanPermintaan();
      _saatIni.clear();
      setState(() {
        _info = [
          if (tersimpan.isNotEmpty) 'Perubahan ${tersimpan.join(' dan ')} disimpan.',
          d['pesan'] as String,
        ].join(' ');
        _sudahDicoba = false;
        _langkahKode = true;
      });
    } on ApiGalat catch (e) {
      setState(
        () => _galat = tersimpan.isEmpty ? e.pesan : 'Perubahan ${tersimpan.join(' dan ')} disimpan. ${e.pesan}',
      );
    } finally {
      if (mounted) setState(() => _proses = false);
    }
  }

  Future<void> _kirimUlang() async {
    setState(() {
      _proses = true;
      _galat = null;
    });
    try {
      final d = await _sesi.api.ubahEmailKirimUlang(_token!);
      _terapkan(d);
      await _simpanPermintaan();
      setState(() {
        _info = d['pesan'] as String?;
        _kode.clear();
      });
    } on ApiGalat catch (e) {
      if (e.kode == 404) {
        await _kembaliKeIsian(info: 'Permintaan kode tidak ditemukan. Isi ulang email baru.');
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

  Future<void> _verifikasi() async {
    if (!_sudahDicoba) setState(() => _sudahDicoba = true);
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _proses = true;
      _galat = null;
    });
    try {
      final d = await _sesi.api.ubahEmailKonfirmasi(_token!, _kode.text.trim());
      await _sesi.tulisAman(kunciUbahEmail, null);
      _sesi.perbaruiPengguna(d['pengguna'] as Json);
      if (!mounted) return;
      Navigator.pop<String>(context, d['pesan'] as String? ?? 'Email akun berhasil diubah.');
    } on ApiGalat catch (e) {
      if (e.kode == 404) {
        await _kembaliKeIsian(info: 'Permintaan kode tidak ditemukan. Isi ulang email baru.');
        return;
      }
      _form.currentState?.reset();
      setState(() {
        _galat = e.pesan;
        _kode.clear();
        _sudahDicoba = false;
        if (e.sisaPercobaan != null) _sisaPercobaan = e.sisaPercobaan!;
        if (e.cobaLagiDalam != null) _cobaLagiPada = DateTime.now().add(Duration(seconds: e.cobaLagiDalam!));
        if (e.kode == 410) _status = 'hangus';
      });
    } finally {
      if (mounted) setState(() => _proses = false);
    }
  }

  Future<void> _konfirmasiKeluar() async {
    if (!_berubah || _langkahKode) {
      Navigator.pop(context);
      return;
    }
    final buang = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Buang perubahan?'),
        content: const Text('Perubahan foto, nama, atau email yang belum disimpan akan hilang.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Lanjut mengisi')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Warna.galatTeks),
            child: const Text('Buang'),
          ),
        ],
      ),
    );
    if (buang == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _konfirmasiKeluar();
      },
      child: Scaffold(
        body: SafeArea(
          child: _memulihkan
              ? const Kondisi.memuat()
              : Form(
                  key: _form,
                  autovalidateMode: _sudahDicoba ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
                  onChanged: () => setState(() {}),
                  child: ListView(
                    children: [
                      const KepalaSub('Ubah Profil'),
                      JudulHalaman(
                        _langkahKode ? 'Masukkan Kode OTP' : 'Ubah Profil',
                        _langkahKode
                            ? 'Langkah 2 dari 2. Email akun berganti sesudah kode dari email baru benar.'
                            : 'Foto, nama, dan email akun Anda. Email baru diverifikasi dengan kode OTP.',
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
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
                                labelGanti: 'Isi ulang email baru',
                                onGanti: () => _kembaliKeIsian(),
                              )
                            else
                              ..._isian(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  InputDecoration _dekorasi(String petunjuk, [String? bantuan]) =>
      InputDecoration(hintText: petunjuk, helperText: bantuan, helperMaxLines: 3);

  List<Widget> _isian() {
    final pratinjau = _fotoIsi != null ? MemoryImage(_fotoIsi!) : (_hapusFoto ? null : fotoAkun(context, _p));
    final adaFoto = pratinjau != null;
    final admin = _p['peran'] == 'admin';
    return [
      Row(
        children: [
          Avatar(fmt.inisial(_nama.text.trim().isEmpty ? _namaAwal : _nama.text.trim()), ukuran: 64, foto: pratinjau),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_keteranganFoto, style: const TextStyle(fontSize: 13, color: Warna.bodyLemah)),
                const SizedBox(height: 6),
                Tooltip(
                  message: 'Kamera atau galeri. JPG atau PNG, paling besar 2 MB.',
                  child: OutlinedButton.icon(
                    onPressed: _proses ? null : _menuFoto,
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: Text(adaFoto ? 'Ubah foto' : 'Tambah foto'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      IsianBerlabel(
        'Nama',
        child: TextFormField(
          controller: _nama,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          maxLength: 100,
          decoration: _dekorasi(
            'Nama lengkap beserta gelar, misalnya Siti Aminah, A.Md.Ak.',
            'Nama tampil pada akun, tindak lanjut, dan tiket.',
          ),
          validator: (v) => (v ?? '').trim().isEmpty ? 'Nama wajib diisi.' : null,
        ),
      ),
      const SizedBox(height: 14),
      IsianBerlabel(
        'Email',
        child: TextFormField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autocorrect: false,
          decoration: _dekorasi(
            'Email aktif Anda, misalnya nama@gmail.com',
            'Tujuan kode OTP. Email baru berlaku sesudah kode yang dikirim ke email baru dimasukkan.',
          ),
          validator: (v) {
            final t = (v ?? '').trim();
            if (t.isEmpty) return 'Email wajib diisi.';
            return _polaEmail.hasMatch(t) ? null : 'Format email tidak valid.';
          },
        ),
      ),
      if (_emailBerubah) ...[
        const SizedBox(height: 14),
        IsianBerlabel(
          'Kata sandi saat ini',
          child: TextFormField(
            controller: _saatIni,
            obscureText: !_tampilSandi,
            autofillHints: const [AutofillHints.password],
            onFieldSubmitted: (_) => _simpan(),
            decoration: InputDecoration(
              hintText: 'Untuk memastikan ini Anda',
              suffixIcon: IconButton(
                tooltip: _tampilSandi ? 'Sembunyikan kata sandi' : 'Tampilkan kata sandi',
                icon: Icon(_tampilSandi ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _tampilSandi = !_tampilSandi),
              ),
            ),
            validator: (v) => (v ?? '').isEmpty ? 'Kata sandi saat ini wajib diisi untuk mengganti email.' : null,
          ),
        ),
      ],
      const SizedBox(height: 14),
      Kartu(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Tidak dapat diubah sendiri', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text('Username: @${_p['username']}', style: const TextStyle(fontSize: 14)),
            Text('Peran: ${admin ? 'Admin' : 'Petugas Laboratorium'}', style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 4),
            const Text(
              'Username dipakai untuk masuk dan peran diatur admin.',
              style: TextStyle(fontSize: 13, color: Warna.bodyLemah),
            ),
          ],
        ),
      ),
      if (_galat != null) ...[const SizedBox(height: 14), KotakPesan(_galat!)],
      const SizedBox(height: 8),
      BarisReset(
        adaWajib: false,
        onReset: _proses || !_berubah ? null : _reset,
        keteranganReset: 'Kembalikan foto, nama, dan email ke data tersimpan',
      ),
      const SizedBox(height: 8),
      FilledButton(
        onPressed: _proses || !_berubah ? null : _simpan,
        child: _proses
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
              )
            : Text(_emailBerubah ? 'Simpan dan Kirim Kode' : 'Simpan Profil'),
      ),
    ];
  }
}

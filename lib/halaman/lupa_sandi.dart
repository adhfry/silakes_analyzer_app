import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart';
import '../sesi.dart';
import '../tema.dart';
import '../widget/isian.dart';
import '../widget/kode_otp.dart';
import '../widget/umum.dart';

/// Kunci penyimpanan aman untuk permintaan lupa kata sandi yang sedang berjalan.
const kunciLupaSandi = 'otp_lupa_sandi';

enum _Langkah { identitas, kode, sandiBaru }

/// Hasil halaman ini untuk halaman pemanggil: pesan berhasil dan username atau email yang dipakai.
typedef HasilLupaSandi = ({String pesan, String identitas});

/// Lupa kata sandi dengan kode OTP email, dalam tiga langkah: username atau email, kode OTP, dan kata sandi baru.
///
/// Permintaan yang sedang berjalan disimpan di penyimpanan aman. Halaman yang ditutup lalu dibuka lagi melanjutkan
/// langkah yang sama, dan sisa waktu diambil ulang dari server, sehingga hitung mundur tetap sama dan tidak ada
/// kode baru yang terkirim tanpa diminta.
class HalamanLupaSandi extends StatefulWidget {
  const HalamanLupaSandi({super.key, this.identitasAwal = ''});
  final String identitasAwal;

  @override
  State<HalamanLupaSandi> createState() => _HalamanLupaSandiState();
}

class _HalamanLupaSandiState extends State<HalamanLupaSandi> with WidgetsBindingObserver {
  late final Sesi _sesi;
  var _langkah = _Langkah.identitas;
  bool _memulihkan = true;
  bool _proses = false;
  bool _sudahDicoba = false;
  String? _galat;
  String? _info;

  final _form = GlobalKey<FormState>();
  late final _identitas = TextEditingController(text: widget.identitasAwal);
  final _kode = TextEditingController();
  final _sandi = TextEditingController();
  final _konfirmasi = TextEditingController();
  bool _tampilSandi = false;

  String? _token;
  String? _tokenAtur;
  String _status = 'aktif';
  int _sisaPercobaan = 5;
  DateTime? _berlakuSampai;
  DateTime? _kirimUlangPada;
  DateTime? _cobaLagiPada;
  DateTime? _aturSampai;
  Timer? _detak;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Hitung mundur di layar diperbarui setiap detik; batas waktunya tetap berasal dari server.
    _detak = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _langkah != _Langkah.identitas) setState(() {});
    });
  }

  bool _awal = true;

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
    for (final c in [_identitas, _kode, _sandi, _konfirmasi]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Jam ponsel dapat berubah saat aplikasi di latar belakang, sehingga sisa waktu diambil ulang dari server.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _langkah == _Langkah.kode && _token != null) _segarkan();
  }

  // ---------- penyimpanan dan sinkronisasi dengan server ----------

  Future<void> _pulihkan() async {
    final simpan = await _sesi.bacaAman(kunciLupaSandi);
    if (simpan != null) {
      _identitas.text = simpan['identitas'] as String? ?? _identitas.text;
      final aturSampai = DateTime.fromMillisecondsSinceEpoch(simpan['atur_sampai'] as int? ?? 0);
      if (simpan['token_atur'] != null && aturSampai.isAfter(DateTime.now())) {
        _tokenAtur = simpan['token_atur'] as String;
        _aturSampai = aturSampai;
        _langkah = _Langkah.sandiBaru;
      } else if (simpan['token_permintaan'] != null) {
        _token = simpan['token_permintaan'] as String;
        await _segarkan(diam: true);
      } else {
        await _sesi.tulisAman(kunciLupaSandi, null);
      }
    }
    if (mounted) setState(() => _memulihkan = false);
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
      _sesi.tulisAman(kunciLupaSandi, {'identitas': _identitas.text.trim(), 'token_permintaan': _token});

  /// Mengambil status permintaan dari server tanpa mengirim kode baru.
  Future<void> _segarkan({bool diam = false}) async {
    try {
      _terapkan(await _sesi.api.statusOtp(_token!));
      if (_status == 'dipakai' || _status == 'diganti' || _status == 'terverifikasi') {
        await _mulaiUlang(info: 'Permintaan kode sebelumnya sudah selesai atau diganti. Minta kode baru bila perlu.');
        return;
      }
      _langkah = _Langkah.kode;
    } on ApiGalat catch (e) {
      if (e.kode == 404) {
        await _mulaiUlang(info: 'Permintaan kode sebelumnya tidak ditemukan. Minta kode baru.');
        return;
      }
      // Jaringan bermasalah: tetap di langkah kode dengan data terakhir, pesan ditampilkan.
      _langkah = _Langkah.kode;
      if (!diam) _galat = e.pesan;
    }
    if (mounted) setState(() {});
  }

  Future<void> _mulaiUlang({String? info}) async {
    await _sesi.tulisAman(kunciLupaSandi, null);
    _token = null;
    _tokenAtur = null;
    _kode.clear();
    _sandi.clear();
    _konfirmasi.clear();
    _form.currentState?.reset();
    if (!mounted) return;
    setState(() {
      _langkah = _Langkah.identitas;
      _status = 'aktif';
      _sisaPercobaan = 5;
      _sudahDicoba = false;
      _galat = null;
      _info = info;
    });
  }

  // ---------- aksi setiap langkah ----------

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

  /// Isian langkah berikutnya baru dibuat, sehingga cukup mematikan validasi otomatis. FormState.reset() tidak
  /// dipakai di sini karena mengembalikan isian ke teks awalnya, termasuk username atau email yang sudah diketik.
  void _pindah(_Langkah langkah) {
    _sudahDicoba = false;
    _langkah = langkah;
  }

  Future<void> _mintaKode() => _jalankan(() async {
    try {
      final d = await _sesi.api.lupaSandi(_identitas.text.trim());
      _terapkan(d);
      await _simpanPermintaan();
      setState(() {
        _info = d['pesan'] as String?;
        _kode.clear();
        _pindah(_Langkah.kode);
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
      final d = await _sesi.api.lupaSandiKirimUlang(_token!);
      _terapkan(d);
      await _simpanPermintaan();
      setState(() {
        _info = 'Kode baru sudah dikirim. Kode sebelumnya tidak berlaku lagi.';
        _kode.clear();
        _pindah(_Langkah.kode);
      });
    } on ApiGalat catch (e) {
      if (e.kode == 404) {
        await _mulaiUlang(info: 'Permintaan kode tidak ditemukan. Minta kode baru.');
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
      final d = await _sesi.api.lupaSandiVerifikasi(_token!, _kode.text.trim());
      _tokenAtur = d['token_atur'] as String;
      _aturSampai = DateTime.now().add(Duration(seconds: d['berlaku_dalam'] as int? ?? 600));
      await _sesi.tulisAman(kunciLupaSandi, {
        'identitas': _identitas.text.trim(),
        'token_atur': _tokenAtur,
        'atur_sampai': _aturSampai!.millisecondsSinceEpoch,
      });
      setState(() {
        _info = null;
        _pindah(_Langkah.sandiBaru);
      });
    } on ApiGalat catch (e) {
      if (e.kode == 404) {
        await _mulaiUlang(info: 'Permintaan kode tidak ditemukan. Minta kode baru.');
        return;
      }
      // Isian dikosongkan tanpa pesan validasi lokal, agar hanya pesan dari server yang tampil.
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

  Future<void> _simpanSandi() => _jalankan(() async {
    try {
      final d = await _sesi.api.lupaSandiAtur(_tokenAtur!, _sandi.text, _konfirmasi.text);
      await _sesi.tulisAman(kunciLupaSandi, null);
      if (!mounted) return;
      Navigator.pop<HasilLupaSandi>(context, (pesan: d['pesan'] as String, identitas: _identitas.text.trim()));
    } on ApiGalat catch (e) {
      if (e.kode == 410) {
        await _mulaiUlang(info: e.pesan);
      } else {
        setState(() => _galat = e.pesan);
      }
    }
  });

  // ---------- tampilan ----------

  @override
  Widget build(BuildContext context) {
    final (judul, keterangan) = switch (_langkah) {
      _Langkah.identitas => (
        'Lupa Kata Sandi',
        'Langkah 1 dari 3. Kode OTP dikirim ke email yang terdaftar pada akun.',
      ),
      _Langkah.kode => ('Masukkan Kode OTP', 'Langkah 2 dari 3. Buka email akun, lalu salin kode 6 angka.'),
      _Langkah.sandiBaru => (
        'Buat Kata Sandi Baru',
        'Langkah 3 dari 3. Kata sandi ini dipakai untuk masuk berikutnya.',
      ),
    };
    return Scaffold(
      body: SafeArea(
        child: _memulihkan
            ? const Kondisi.memuat()
            : Form(
                key: _form,
                autovalidateMode: _sudahDicoba ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
                onChanged: () => setState(() {}),
                child: ListView(
                  children: [
                    const KepalaSub('Lupa Kata Sandi'),
                    JudulHalaman(judul, keterangan),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_info != null) ...[KotakPesan(_info!, galat: false), const SizedBox(height: 14)],
                          ...switch (_langkah) {
                            _Langkah.identitas => _isiIdentitas(),
                            _Langkah.kode => _isiKode(),
                            _Langkah.sandiBaru => _isiSandiBaru(),
                          },
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  List<Widget> _galatDanReset({required VoidCallback? onReset, required String keterangan}) => [
    if (_galat != null) ...[const SizedBox(height: 14), KotakPesan(_galat!)],
    const SizedBox(height: 8),
    BarisReset(adaWajib: false, onReset: _proses ? null : onReset, keteranganReset: keterangan),
    const SizedBox(height: 8),
  ];

  Widget _tombolUtama(String teks, VoidCallback? aksi) => FilledButton(
    onPressed: _proses ? null : aksi,
    child: _proses
        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
        : Text(teks),
  );

  List<Widget> _isiIdentitas() => [
    IsianBerlabel(
      'Username atau email',
      child: TextFormField(
        controller: _identitas,
        keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.username, AutofillHints.email],
        textInputAction: TextInputAction.send,
        onFieldSubmitted: (_) => _mintaKode(),
        decoration: const InputDecoration(
          hintText: 'Username atau email akun Anda',
          prefixIcon: Icon(Icons.person_outline),
        ),
        validator: (v) => (v ?? '').trim().isEmpty ? 'Username atau email wajib diisi.' : null,
      ),
    ),
    const SizedBox(height: 14),
    const KotakInfo(
      'Bila akun belum memiliki email, kode tidak dapat dikirim. Hubungi admin untuk menambahkan '
      'email akun atau menautkannya ke data pegawai SiLAKES.',
    ),
    ..._galatDanReset(
      onReset: _identitas.text.isEmpty && _galat == null
          ? null
          : () {
              _form.currentState!.reset();
              _identitas.clear();
              setState(() {
                _galat = null;
                _sudahDicoba = false;
              });
            },
      keterangan: 'Kosongkan username atau email',
    ),
    _tombolUtama('Kirim Kode', _mintaKode),
  ];

  List<Widget> _isiKode() => [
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
      labelGanti: 'Ganti username atau email',
      onGanti: () => _mulaiUlang(),
    ),
  ];

  List<Widget> _isiSandiBaru() {
    final sisa = sisaDetik(_aturSampai);
    return [
      IsianSandiBaru(
        sandi: _sandi,
        konfirmasi: _konfirmasi,
        tampil: _tampilSandi,
        onTampil: () => setState(() => _tampilSandi = !_tampilSandi),
        onKirim: _simpanSandi,
      ),
      const SizedBox(height: 10),
      Text(
        sisa > 0
            ? 'Selesaikan dalam ${menitDetik(sisa)}.'
            : 'Waktu membuat kata sandi baru sudah habis. Minta kode baru.',
        style: TextStyle(fontSize: 13, color: sisa > 0 ? Warna.bodyLemah : Warna.galatTeks),
      ),
      ..._galatDanReset(
        onReset: _sandi.text.isEmpty && _konfirmasi.text.isEmpty
            ? null
            : () {
                _form.currentState!.reset();
                _sandi.clear();
                _konfirmasi.clear();
                setState(() => _sudahDicoba = false);
              },
        keterangan: 'Kosongkan kata sandi baru dan konfirmasinya',
      ),
      sisa > 0 ? _tombolUtama('Simpan Kata Sandi', _simpanSandi) : _tombolUtama('Minta Kode Baru', () => _mulaiUlang()),
    ];
  }
}

/// Aturan kata sandi baru, sama dengan aturan layanan (app/layanan/sandi.py).
String? periksaSandiBaru(String v) {
  if (v.length < 8) return 'Kata sandi baru paling sedikit 8 karakter.';
  if (v.length > 128) return 'Kata sandi baru paling banyak 128 karakter.';
  if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'[0-9]').hasMatch(v)) {
    return 'Kata sandi baru harus memuat huruf dan angka.';
  }
  return null;
}

/// Daftar aturan kata sandi yang tercentang saat dipenuhi. Setiap aturan memakai ikon dan teks, tidak hanya warna.
class AturanSandi extends StatelessWidget {
  const AturanSandi(this.sandi, {super.key});
  final String sandi;

  @override
  Widget build(BuildContext context) {
    final aturan = [
      ('Paling sedikit 8 karakter', sandi.length >= 8),
      ('Memuat huruf', RegExp(r'[A-Za-z]').hasMatch(sandi)),
      ('Memuat angka', RegExp(r'[0-9]').hasMatch(sandi)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (teks, ok) in aturan)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                Icon(
                  ok ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 18,
                  color: ok ? Warna.amanTeks : Warna.bodyLemah,
                  semanticLabel: ok ? 'terpenuhi' : 'belum',
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(teks, style: const TextStyle(fontSize: 13, color: Warna.body)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Isian kata sandi baru dan konfirmasinya, lalu daftar aturan di bawah keduanya. Dipakai pada lupa kata sandi dan aktivasi akun.
class IsianSandiBaru extends StatelessWidget {
  const IsianSandiBaru({
    super.key,
    required this.sandi,
    required this.konfirmasi,
    required this.tampil,
    required this.onTampil,
    required this.onKirim,
    this.petunjuk = 'Kata sandi baru untuk akun Anda',
    this.labelSandi = 'Kata sandi baru',
    this.labelKonfirmasi = 'Konfirmasi kata sandi baru',
    this.petunjukKonfirmasi = 'Ketik ulang kata sandi baru',
  });
  final TextEditingController sandi;
  final TextEditingController konfirmasi;
  final bool tampil;
  final VoidCallback onTampil;
  final VoidCallback onKirim;
  final String petunjuk;
  final String labelSandi;
  final String labelKonfirmasi;
  final String petunjukKonfirmasi;

  Widget _mata() => IconButton(
    tooltip: tampil ? 'Sembunyikan kata sandi' : 'Tampilkan kata sandi',
    icon: Icon(tampil ? Icons.visibility_outlined : Icons.visibility_off_outlined),
    onPressed: onTampil,
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IsianBerlabel(
          labelSandi,
          child: TextFormField(
            controller: sandi,
            obscureText: !tampil,
            autofillHints: const [AutofillHints.newPassword],
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(hintText: petunjuk, suffixIcon: _mata()),
            validator: (v) => periksaSandiBaru(v ?? ''),
          ),
        ),
        const SizedBox(height: 14),
        IsianBerlabel(
          labelKonfirmasi,
          child: TextFormField(
            controller: konfirmasi,
            obscureText: !tampil,
            autofillHints: const [AutofillHints.newPassword],
            onFieldSubmitted: (_) => onKirim(),
            decoration: InputDecoration(hintText: petunjukKonfirmasi, suffixIcon: _mata()),
            validator: (v) =>
                (v ?? '') == sandi.text ? null : 'Konfirmasi tidak sama dengan ${labelSandi.toLowerCase()}.',
          ),
        ),
        // Aturan diletakkan di bawah kedua isian agar kata sandi baru dan konfirmasinya tetap berdampingan.
        const SizedBox(height: 10),
        AturanSandi(sandi.text),
      ],
    );
  }
}

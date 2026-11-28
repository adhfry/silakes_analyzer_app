import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api.dart';
import 'keamanan.dart';
import 'push.dart';
import 'realtime.dart';

/// Alamat layanan REST API. Bawaan: layanan produksi. Untuk pengujian di emulator ditimpa saat build:
/// --dart-define=API_URL=http://10.0.2.2:5000
const alamatBawaan =
    String.fromEnvironment('API_URL', defaultValue: 'https://analyzer.silakes.labkesdasumenep.id');

/// Sesi akun. Token JWT disimpan di penyimpanan aman Android (Keystore) hanya bila "Ingat saya" dicentang;
/// bila tidak, token hanya ada di memori dan sesi berakhir saat aplikasi ditutup.
class Sesi extends ChangeNotifier {
  /// `api`, `kunci`, `realtime`, dan `push` diganti tiruan pada uji widget. Tanpa `realtime` dan `push`, WebSocket
  /// dan notifikasi perangkat (FCM) tidak dipakai; aplikasi sungguhan memberikan keduanya dari main.dart.
  Sesi({ApiKlien? api, KunciAplikasi? kunci, Realtime? realtime, Push? push})
      : api = api ?? ApiKlien(alamat: alamatBawaan),
        kunci = kunci ?? KunciAplikasi(),
        realtime = realtime ?? Realtime.nonaktif(),
        push = push ?? PushNonaktif() {
    this.api.saatSesiBerakhir = _berakhir;
    this.realtime.peristiwa.listen((p) {
      if (p['jenis'] == 'notifikasi') segarkanLonceng();
    });
  }

  final ApiKlien api;
  final KunciAplikasi kunci;
  final Realtime realtime;
  final Push push;

  /// Jumlah notifikasi lonceng yang belum dibaca: {'tindakan', 'informasi', 'total'}.
  Json belumDibaca = const {'tindakan': 0, 'informasi': 0, 'total': 0};

  /// Tujuan dari notifikasi perangkat yang diketuk, misalnya {'tiket': 3}; dibuka oleh Aplikasi setelah masuk.
  Json? tautanDiminta;

  /// Tab yang diminta dibuka (misalnya dari lonceng): 'hasil_deteksi', 'pengguna', atau 'akun'.
  String? tabDiminta;

  /// PIN atau sidik jari aktif untuk akun yang sedang masuk.
  bool kunciAktif = false;

  /// Layar kunci sedang menutupi aplikasi.
  bool terkunci = false;
  final _aman = const FlutterSecureStorage();
  Json? pengguna;
  String? pesanSesi;
  /// Pesan informasi untuk halaman masuk setelah keluar dengan sengaja, misalnya sesudah kata sandi diatur ulang.
  String? infoSesi;

  /// Pilihan "Ingat saya" terakhir dan username yang diisi otomatis di halaman masuk.
  bool ingatSaya = false;
  String? usernameIngat;

  bool get masuk => pengguna != null;
  bool get admin => pengguna?['peran'] == 'admin';

  Future<void> muat() async {
    ingatSaya = await _aman.read(key: 'ingat_saya') == '1';
    usernameIngat = ingatSaya ? await _aman.read(key: 'username_ingat') : null;
    // Token dari versi sebelum "Ingat saya" ada, atau yang tertinggal saat pilihan dimatikan, tidak dipakai.
    if (!ingatSaya) {
      await _hapusToken();
      notifyListeners();
      return;
    }
    api.token = await _aman.read(key: 'token');
    if (api.token == null) {
      notifyListeners();
      return;
    }
    try {
      pengguna = await api.saya();
      await _segarkanKunci();
      terkunci = kunciAktif;
      _mulaiLayananSesi();
    } on ApiGalat catch (e) {
      if (e.sesiBerakhir) {
        await _hapusToken();
      } else {
        pesanSesi = e.pesan;
      }
    }
    notifyListeners();
  }

  Future<void> masukDengan(String username, String kataSandi, {required bool ingat}) async {
    final hasil = await api.masuk(username, kataSandi);
    api.token = hasil['token'] as String;
    ingatSaya = ingat;
    if (ingat) {
      usernameIngat = username;
      await _aman.write(key: 'token', value: api.token);
      await _aman.write(key: 'ingat_saya', value: '1');
      await _aman.write(key: 'username_ingat', value: username);
    } else {
      usernameIngat = null;
      await _aman.delete(key: 'token');
      await _aman.write(key: 'ingat_saya', value: '0');
      await _aman.delete(key: 'username_ingat');
    }
    pengguna = hasil['pengguna'] as Json;
    pesanSesi = null;
    infoSesi = null;
    // PIN milik akun lain di perangkat ini tidak berlaku untuk akun yang baru masuk.
    if (await kunci.pinAktif() && !await kunci.milik(pengguna!['id_pengguna'] as int)) await kunci.hapusSemua();
    await _segarkanKunci();
    terkunci = false;
    notifyListeners();
    _mulaiLayananSesi();
  }

  /// WebSocket, token FCM, dan lonceng untuk akun yang baru masuk. Kegagalan di sini tidak menggagalkan masuk.
  void _mulaiLayananSesi() {
    if (api.token == null) return;
    realtime.sambung(api.uriRealtime, api.token!);
    segarkanLonceng();
    unawaited(push.mulai(
      daftarToken: (t) async {
        try {
          if (masuk) await api.daftarPerangkat(t);
        } on ApiGalat {
          // token didaftarkan lagi saat aplikasi dibuka berikutnya
        }
      },
      saatDibuka: bukaData,
      saatDiterimaDepan: (_) => segarkanLonceng(),
    ).catchError((Object _) {
      // Firebase tidak tersedia atau izin gagal ditanyakan: notifikasi tetap tampil di lonceng lewat WebSocket.
    }));
  }

  /// Aplikasi kembali ke depan layar: WebSocket disambung lagi dan lonceng disegarkan.
  void keDepan() {
    if (!masuk || api.token == null) return;
    realtime.sambung(api.uriRealtime, api.token!);
    segarkanLonceng();
  }

  /// Aplikasi ke latar belakang: WebSocket ditutup sehingga layanan mengirim notifikasi lewat FCM.
  void keLatar() => realtime.putus();

  Future<void> segarkanLonceng() async {
    if (!masuk) return;
    try {
      belumDibaca = await api.jumlahNotifikasi();
      notifyListeners();
    } on ApiGalat {
      // jumlah lama tetap tampil; dicoba lagi pada peristiwa berikutnya
    }
  }

  void perbaruiLonceng(Json jumlah) {
    belumDibaca = jumlah;
    notifyListeners();
  }

  /// Data notifikasi FCM yang diketuk: {'tautan': '{"tiket": 3}'} atau tautan berbentuk Json.
  void bukaData(Json data) {
    final t = data['tautan'];
    Json? tautan;
    if (t is Map) {
      tautan = Map<String, dynamic>.from(t);
    } else if (t is String && t.isNotEmpty) {
      try {
        tautan = jsonDecode(t) as Json;
      } on FormatException {
        tautan = null;
      }
    }
    if (tautan == null) return;
    tautanDiminta = tautan;
    notifyListeners();
  }

  Json? ambilTautan() {
    final t = tautanDiminta;
    tautanDiminta = null;
    return t;
  }

  void mintaTab(String nama) {
    tabDiminta = nama;
    notifyListeners();
  }

  String? ambilTab() {
    final t = tabDiminta;
    tabDiminta = null;
    return t;
  }

  Future<void> _segarkanKunci() async {
    final p = pengguna;
    kunciAktif = p != null && await kunci.pinAktif() && await kunci.milik(p['id_pengguna'] as int);
  }

  /// Dipanggil tab Akun sesudah PIN atau sidik jari diaktifkan atau dimatikan.
  Future<void> perbaruiKunci() async {
    await _segarkanKunci();
    notifyListeners();
  }

  /// Aplikasi kembali dari latar belakang: dikunci lagi bila PIN aktif dan cukup lama ditinggal.
  void kunciBila(Duration diLatar) {
    if (masuk && kunciAktif && !terkunci && diLatar >= KunciAplikasi.kunciUlangSetelah) {
      terkunci = true;
      notifyListeners();
    }
  }

  void bukaKunci() {
    terkunci = false;
    notifyListeners();
  }

  /// PIN salah 5 kali (PIN dan biometrik sudah dihapus KunciAplikasi) atau pengguna memilih lupa PIN.
  /// PIN salah 5 kali tampil sebagai peringatan (merah) di halaman masuk; lupa PIN sebagai informasi.
  Future<void> keluarDariKunci({required bool karenaSalah}) async {
    await kunci.hapusSemua();
    if (!karenaSalah) {
      await keluar(info: 'PIN dan sidik jari dinonaktifkan. Masuk dengan kata sandi, lalu aktifkan lagi di tab Akun.');
      return;
    }
    pesanSesi = 'PIN salah ${KunciAplikasi.maksSalah} kali. Demi keamanan, PIN dan sidik jari dinonaktifkan. '
        'Masuk lagi dengan kata sandi.';
    await keluar();
  }

  /// Data akun terbaru dari layanan, misalnya sesudah foto diubah.
  void perbaruiPengguna(Json p) {
    pengguna = p;
    notifyListeners();
  }

  /// Token baru sesudah kata sandi diubah: token lama sudah ditolak layanan, sehingga perangkat ini memakai token
  /// baru dan menyimpannya bila "Ingat saya" aktif.
  Future<void> perbaruiToken(String token, Json p) async {
    api.token = token;
    if (ingatSaya) await _aman.write(key: 'token', value: token);
    perbaruiPengguna(p);
    realtime.sambung(api.uriRealtime, token);
  }

  /// Dipakai tombol Reset halaman masuk.
  void hapusPesan() {
    if (pesanSesi == null && infoSesi == null) return;
    pesanSesi = null;
    infoSesi = null;
    notifyListeners();
  }

  /// Username yang diingat tetap disimpan setelah keluar, sehingga halaman masuk mengisinya kembali.
  Future<void> keluar({String? info}) async {
    realtime.putus();
    // Token FCM perangkat ini dilepas dari akun, sehingga notifikasi akun ini tidak lagi sampai ke ponsel ini.
    // Paling lama 5 detik: logout tidak boleh tertahan karena layanan Firebase tidak terjangkau.
    final tokenFcm = await push.token().timeout(const Duration(seconds: 5), onTimeout: () => null);
    if (tokenFcm != null && api.token != null) {
      try {
        await api.hapusPerangkat(tokenFcm);
      } on ApiGalat {
        // tidak menghalangi keluar
      }
    }
    belumDibaca = const {'tindakan': 0, 'informasi': 0, 'total': 0};
    await _hapusToken();
    pengguna = null;
    terkunci = false;
    kunciAktif = false;
    infoSesi = info;
    notifyListeners();
  }

  Future<void> _hapusToken() async {
    api.token = null;
    await _aman.delete(key: 'token');
  }

  void _berakhir() {
    if (pengguna == null) return;
    realtime.putus();
    belumDibaca = const {'tindakan': 0, 'informasi': 0, 'total': 0};
    pesanSesi = 'Sesi berakhir atau akun dinonaktifkan. Silakan masuk kembali.';
    _hapusToken();
    pengguna = null;
    terkunci = false;
    kunciAktif = false;
    notifyListeners();
  }

  /// Data kecil berbentuk JSON di penyimpanan aman, misalnya permintaan kode OTP yang sedang berjalan.
  Future<Json?> bacaAman(String kunci) async {
    final teks = await _aman.read(key: kunci);
    if (teks == null) return null;
    try {
      return jsonDecode(teks) as Json;
    } on FormatException {
      await _aman.delete(key: kunci);
      return null;
    }
  }

  Future<void> tulisAman(String kunci, Json? isi) async {
    if (isi == null) {
      await _aman.delete(key: kunci);
    } else {
      await _aman.write(key: kunci, value: jsonEncode(isi));
    }
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class ApiGalat implements Exception {
  ApiGalat(this.pesan, {this.kode, this.data = const {}});
  final String pesan;
  final int? kode;

  /// Isi lain dari jawaban galat server, misalnya sisa detik jeda kirim ulang dan sisa percobaan kode OTP.
  final Map<String, dynamic> data;
  bool get sesiBerakhir => kode == 401;
  int? get kirimUlangDalam => data['kirim_ulang_dalam'] as int?;
  int? get sisaPercobaan => data['sisa_percobaan'] as int?;

  /// Detik sampai kode OTP atau kode aktivasi boleh dicoba lagi setelah salah (jeda bertingkat dari server).
  int? get cobaLagiDalam => data['coba_lagi_dalam'] as int?;
  @override
  String toString() => pesan;
}

typedef Json = Map<String, dynamic>;

/// Klien REST API layanan Flask. Semua permintaan memakai token JWT pada header Authorization.
class ApiKlien {
  ApiKlien({required this.alamat, this.token, this.saatSesiBerakhir});

  String alamat;
  String? token;
  void Function()? saatSesiBerakhir;

  Uri _uri(String jalur, [Map<String, String>? query]) {
    final dasar = alamat.endsWith('/') ? alamat.substring(0, alamat.length - 1) : alamat;
    return Uri.parse('$dasar/api$jalur').replace(queryParameters: query);
  }

  /// Alamat foto akun beserta header token untuk dimuat oleh widget gambar. `versi` (nama berkas foto) ikut di
  /// alamat, sehingga foto baru tidak tertutup foto lama dari cache gambar.
  String urlFoto(int idPengguna, [String? versi]) =>
      _uri('/pengguna/$idPengguna/foto', versi == null ? null : {'v': versi}).toString();
  Map<String, String> get kepalaToken => {if (token != null) 'Authorization': 'Bearer $token'};

  Map<String, String> get _kepala => {
    'Content-Type': 'application/json',
    if (token != null) 'Authorization': 'Bearer $token',
  };

  Future<dynamic> _kirim(
    Future<http.Response> Function() permintaan, {
    Duration batas = const Duration(seconds: 20),
  }) async {
    final http.Response r;
    try {
      r = await permintaan().timeout(batas);
    } on TimeoutException {
      throw ApiGalat('Server tidak menjawab dalam ${batas.inSeconds} detik. Periksa jaringan lalu coba lagi.');
    } on SocketException {
      throw ApiGalat(
        'Tidak dapat terhubung ke server $alamat. Pastikan ponsel dan server berada pada jaringan yang sama.',
      );
    } on http.ClientException {
      throw ApiGalat('Tidak dapat terhubung ke server $alamat.');
    }
    dynamic isi;
    try {
      isi = r.body.isEmpty ? null : jsonDecode(utf8.decode(r.bodyBytes));
    } on FormatException {
      throw ApiGalat('Jawaban server tidak dapat dibaca (kode ${r.statusCode}).', kode: r.statusCode);
    }
    if (r.statusCode >= 400) {
      final pesan = isi is Map && isi['galat'] != null
          ? isi['galat'] as String
          : 'Permintaan gagal (kode ${r.statusCode}).';
      if (r.statusCode == 401 && token != null) saatSesiBerakhir?.call();
      throw ApiGalat(pesan, kode: r.statusCode, data: isi is Map ? Map<String, dynamic>.from(isi) : const {});
    }
    return isi;
  }

  Future<dynamic> get(String jalur, [Map<String, String>? query]) =>
      _kirim(() => http.get(_uri(jalur, query), headers: _kepala));

  Future<dynamic> post(String jalur, [Object? data, Duration batas = const Duration(seconds: 20)]) => _kirim(
    () => http.post(_uri(jalur), headers: _kepala, body: jsonEncode(data ?? {})),
    batas: batas,
  );

  Future<dynamic> put(String jalur, Object data) =>
      _kirim(() => http.put(_uri(jalur), headers: _kepala, body: jsonEncode(data)));

  Future<dynamic> hapus(String jalur) => _kirim(() => http.delete(_uri(jalur), headers: _kepala));

  // Petugas dan umum
  Future<Json> masuk(String username, String kataSandi) async =>
      await post('/auth/masuk', {'username': username, 'kata_sandi': kataSandi}) as Json;
  Future<Json> saya() async => await get('/auth/saya') as Json;

  // Lupa kata sandi dengan kode OTP email. Waktu berlaku dan jeda kirim ulang dikirim server dalam detik.
  Future<Json> lupaSandi(String identitas) async => await post('/auth/lupa-sandi', {'identitas': identitas}) as Json;
  Future<Json> lupaSandiKirimUlang(String token) async =>
      await post('/auth/lupa-sandi/kirim-ulang', {'token_permintaan': token}) as Json;
  Future<Json> lupaSandiVerifikasi(String token, String kode) async =>
      await post('/auth/lupa-sandi/verifikasi', {'token_permintaan': token, 'kode': kode}) as Json;
  Future<Json> lupaSandiAtur(String tokenAtur, String baru, String konfirmasi) async => await post(
    '/auth/lupa-sandi/atur',
    {'token_atur': tokenAtur, 'kata_sandi_baru': baru, 'konfirmasi_kata_sandi': konfirmasi},
  ) as Json;
  Future<Json> statusOtp(String token) async => await post('/otp/status', {'token_permintaan': token}) as Json;

  // Akun sendiri: ubah kata sandi dengan kode OTP email, dan foto akun.
  Future<Json> ubahSandi(String saatIni, String baru, String konfirmasi) async => await post('/akun/ubah-sandi', {
    'kata_sandi_saat_ini': saatIni,
    'kata_sandi_baru': baru,
    'konfirmasi_kata_sandi': konfirmasi,
  }) as Json;
  Future<Json> ubahSandiKirimUlang(String token) async =>
      await post('/akun/ubah-sandi/kirim-ulang', {'token_permintaan': token}) as Json;
  Future<Json> ubahSandiKonfirmasi(String token, String kode) async =>
      await post('/akun/ubah-sandi/konfirmasi', {'token_permintaan': token, 'kode': kode}) as Json;
  Future<Json> unggahFoto(List<int> isi, String namaBerkas) async {
    final permintaan = http.MultipartRequest('POST', _uri('/akun/foto'))
      ..headers.addAll(kepalaToken)
      ..files.add(http.MultipartFile.fromBytes('foto', isi, filename: namaBerkas));
    return await _kirim(
      () async => http.Response.fromStream(await permintaan.send()),
      batas: const Duration(seconds: 60),
    ) as Json;
  }

  Future<Json> hapusFoto() async => await hapus('/akun/foto') as Json;

  // Profil sendiri: nama langsung tersimpan; email baru tersimpan sesudah kode OTP yang dikirim ke email baru benar.
  Future<Json> ubahProfil(String nama) async => await put('/akun/profil', {'nama': nama}) as Json;
  Future<Json> ubahEmail(String email, String saatIni) async =>
      await post('/akun/email', {'email': email, 'kata_sandi_saat_ini': saatIni}) as Json;
  Future<Json> ubahEmailKirimUlang(String token) async =>
      await post('/akun/email/kirim-ulang', {'token_permintaan': token}) as Json;
  Future<Json> ubahEmailKonfirmasi(String token, String kode) async =>
      await post('/akun/email/konfirmasi', {'token_permintaan': token, 'kode': kode}) as Json;
  Future<Json> ringkasan() async => await get('/ringkasan') as Json;
  Future<Json> daftarDeteksi({String status = '', String cari = '', int halaman = 1}) async =>
      await get('/deteksi', {'status': status, 'cari': cari, 'halaman': '$halaman', 'per_halaman': '20'}) as Json;
  Future<Json> detailDeteksi(int id) async => await get('/deteksi/$id') as Json;
  Future<Json> catatTindakLanjut(int id, String keputusan, String catatan) async =>
      await post('/deteksi/$id/tindak-lanjut', {'keputusan': keputusan, 'catatan': catatan}) as Json;

  // Admin
  Future<Json> ringkasanAdmin() async => await get('/admin/ringkasan') as Json;

  /// Satu halaman daftar akun. `peran` kosong berarti semua peran; filter dan paginasi dilakukan di server.
  Future<Json> daftarPengguna({String peran = '', String cari = '', int halaman = 1, int perHalaman = 10}) async =>
      await get('/admin/pengguna', {'peran': peran, 'q': cari, 'halaman': '$halaman', 'per_halaman': '$perHalaman'})
          as Json;
  Future<Json> tambahPengguna(Json data) async => await post('/admin/pengguna', data) as Json;
  Future<Json> ubahPengguna(int id, Json data) async => await put('/admin/pengguna/$id', data) as Json;

  /// Email pegawai SiLAKES (baca saja) untuk mengisi otomatis isian Email pada form akun.
  Future<Json> pegawaiSilakes(String akun, {int? idPengguna}) async =>
      await get('/admin/pegawai-silakes', {'akun': akun, if (idPengguna != null) 'id_pengguna': '$idPengguna'}) as Json;
  Future<Json> kirimUlangUndangan(int id) async => await post('/admin/pengguna/$id/undangan') as Json;
  Future<Json> hapusPengguna(int id, String alasan) async => await _kirim(
    () => http.delete(_uri('/admin/pengguna/$id'), headers: _kepala, body: jsonEncode({'alasan': alasan})),
  ) as Json;
  Future<Json> unggahFotoPengguna(int id, List<int> isi, String namaBerkas) async {
    final permintaan = http.MultipartRequest('POST', _uri('/admin/pengguna/$id/foto'))
      ..headers.addAll(kepalaToken)
      ..files.add(http.MultipartFile.fromBytes('foto', isi, filename: namaBerkas));
    return await _kirim(
      () async => http.Response.fromStream(await permintaan.send()),
      batas: const Duration(seconds: 60),
    ) as Json;
  }

  Future<Json> hapusFotoPengguna(int id) async => await hapus('/admin/pengguna/$id/foto') as Json;

  /// Berkas daftar akun (`xlsx` atau `pdf`) sesuai filter. Nama berkas diambil dari header Content-Disposition.
  Future<({List<int> isi, String nama})> unduhPengguna(String format, {String peran = '', String cari = ''}) =>
      _unduh('/admin/pengguna/unduh', {'format': format, 'peran': peran, 'q': cari}, 'pengguna.$format');

  // Dashboard analitik (admin dan petugas). Filter: dari, sampai, pola, status, keputusan, petugas, satuan.
  Future<Json> dashboard(Map<String, String> filter, {int halaman = 1}) async =>
      await get('/dashboard', {...filter, 'halaman': '$halaman', 'per_halaman': '20'}) as Json;
  Future<({List<int> isi, String nama})> unduhLaporan(Map<String, String> filter) =>
      _unduh('/dashboard/unduh', filter, 'laporan_deteksi.pdf');

  /// Berkas unduhan (Excel atau PDF). Nama berkas diambil dari header Content-Disposition.
  Future<({List<int> isi, String nama})> _unduh(String jalur, Map<String, String> query, String cadangan) async {
    final http.Response r;
    try {
      r = await http.get(_uri(jalur, query), headers: kepalaToken).timeout(const Duration(seconds: 60));
    } on TimeoutException {
      throw ApiGalat('Server tidak menjawab dalam 60 detik. Periksa jaringan lalu coba lagi.');
    } on SocketException {
      throw ApiGalat('Tidak dapat terhubung ke server $alamat.');
    } on http.ClientException {
      throw ApiGalat('Tidak dapat terhubung ke server $alamat.');
    }
    if (r.statusCode >= 400) {
      String pesan = 'Unduhan gagal (kode ${r.statusCode}).';
      try {
        pesan = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['galat'] as String? ?? pesan;
      } on FormatException {
        // jawaban bukan JSON: pakai pesan umum
      }
      if (r.statusCode == 401) saatSesiBerakhir?.call();
      throw ApiGalat(pesan, kode: r.statusCode);
    }
    final cocok = RegExp(r'filename="([^"]+)"').firstMatch(r.headers['content-disposition'] ?? '');
    return (isi: r.bodyBytes, nama: cocok?.group(1) ?? cadangan);
  }

  // Layanan pelanggan: tiket dan obrolan dua arah (petugas membuat, admin membalas).
  Future<Json> daftarTiket({String status = '', int halaman = 1}) async =>
      await get('/tiket', {'status': status, 'halaman': '$halaman'}) as Json;
  Future<Json> buatTiket(String kategori, String judul, String isi) async =>
      await post('/tiket', {'kategori': kategori, 'judul': judul, 'isi': isi}) as Json;
  Future<Json> tiket(int id) async => await get('/tiket/$id') as Json;
  Future<Json> kirimPesan(int id, String isi) async => await post('/tiket/$id/pesan', {'isi': isi}) as Json;
  Future<Json> ubahPesan(int id, int idPesan, String isi) async =>
      await put('/tiket/$id/pesan/$idPesan', {'isi': isi}) as Json;
  Future<Json> tarikPesan(int id, int idPesan) async => await hapus('/tiket/$id/pesan/$idPesan') as Json;
  Future<Json> ubahStatusTiket(int id, String status) async =>
      await put('/tiket/$id/status', {'status': status}) as Json;

  // Issue pegawai: tiket yang tampil untuk seluruh pegawai, dengan komentar dan balasan.
  Future<Json> daftarIssue({String cari = '', String kategori = '', int halaman = 1}) async =>
      await get('/issue', {'cari': cari, 'kategori': kategori, 'halaman': '$halaman'}) as Json;
  Future<Json> issue(int id) async => await get('/issue/$id') as Json;
  Future<Json> kirimKomentar(int id, String isi, {int? idInduk}) async =>
      await post('/issue/$id/komentar', {'isi': isi, 'id_induk': ?idInduk}) as Json;
  Future<Json> hapusKomentar(int id, int idKomentar) async => await hapus('/issue/$id/komentar/$idKomentar') as Json;

  // Pemberitahuan dan pesan admin.
  Future<Json> daftarPesanAdmin() async => await get('/pesan-admin') as Json;
  Future<Json> pesanAdmin(int id, {int? petugas}) async =>
      await get('/pesan-admin/$id', {if (petugas != null) 'petugas': '$petugas'}) as Json;
  Future<Json> kirimPesanAdmin(String jenis, String judul, String isi, {int? idPenerima}) async =>
      await post('/pesan-admin', {'jenis': jenis, 'judul': judul, 'isi': isi, 'id_penerima': ?idPenerima}) as Json;
  Future<Json> ubahBalasanPesanAdmin(int id, int idBalasan, String isi) async =>
      await put('/pesan-admin/$id/balasan/$idBalasan', {'isi': isi}) as Json;
  Future<Json> hapusBalasanPesanAdmin(int id, int idBalasan) async =>
      await hapus('/pesan-admin/$id/balasan/$idBalasan') as Json;
  Future<Json> balasPesanAdmin(int id, String isi, {int? idPetugas}) async =>
      await post('/pesan-admin/$id/balasan', {'isi': isi, 'id_petugas': ?idPetugas}) as Json;

  // Lonceng notifikasi dan token perangkat FCM.
  Future<Json> notifikasi({String kelompok = ''}) async => await get('/notifikasi', {'kelompok': kelompok}) as Json;
  Future<Json> jumlahNotifikasi() async => await get('/notifikasi/jumlah') as Json;
  Future<Json> bacaNotifikasi(int id) async => await post('/notifikasi/$id/baca') as Json;
  Future<Json> bacaSemuaNotifikasi({String kelompok = ''}) async =>
      await post('/notifikasi/baca-semua', {'kelompok': kelompok}) as Json;
  Future<void> daftarPerangkat(String tokenFcm) async => await post('/perangkat', {'token': tokenFcm});
  Future<void> hapusPerangkat(String tokenFcm) async => await _kirim(
    () => http.delete(_uri('/perangkat'), headers: _kepala, body: jsonEncode({'token': tokenFcm})),
    batas: const Duration(seconds: 5),
  );

  /// Alamat WebSocket layanan: https menjadi wss, http menjadi ws.
  Uri get uriRealtime {
    final u = _uri('/ws');
    return u.replace(scheme: u.scheme == 'https' ? 'wss' : 'ws');
  }

  // Aktivasi akun undangan (tanpa masuk): username dan kode dari email undangan, lalu kata sandi baru.
  Future<Json> aktivasiVerifikasi(String username, String kode) async =>
      await post('/auth/aktivasi/verifikasi', {'username': username, 'kode': kode}) as Json;
  Future<Json> aktivasiAtur(String tokenAtur, String baru, String konfirmasi) async => await post(
    '/auth/aktivasi/atur',
    {'token_atur': tokenAtur, 'kata_sandi_baru': baru, 'konfirmasi_kata_sandi': konfirmasi},
  ) as Json;
  Future<Json> ambang() async => await get('/admin/ambang') as Json;
  Future<Json> ubahAmbang(double nilai) async => await put('/admin/ambang', {'ambang': nilai}) as Json;
  // Sinkronisasi membaca SiLAKES dan menjalankan model, sehingga batas waktunya lebih panjang.
  Future<Json> sinkronisasi() async => await post('/admin/sinkronisasi', null, const Duration(minutes: 10)) as Json;
}

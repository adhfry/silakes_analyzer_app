// Uji widget tahap T8 revisi sidang: tab Akun (foto akun, ubah kata sandi dengan OTP, lupa kata sandi dari Akun).
// Layanan diganti klien tiruan; tests/test_foto.py dan tests/test_otp.py menguji layanannya.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:silakes_analyzer/api.dart';
import 'package:silakes_analyzer/halaman/akun.dart';
import 'package:silakes_analyzer/halaman/ubah_profil.dart';
import 'package:silakes_analyzer/halaman/ubah_sandi.dart';
import 'package:silakes_analyzer/main.dart';
import 'package:silakes_analyzer/sesi.dart';
import 'package:silakes_analyzer/tema.dart';

const sandiLama = 'rahasia123';
const sandiBaru = 'sandibaru2026';

Json akun({bool foto = false, String? email = 'petugas@uji.test'}) => {
      'id_pengguna': 2, 'nama': 'Petugas Uji', 'username': 'petugas', 'peran': 'petugas', 'email': email,
      'ada_foto': foto, 'foto_versi': foto ? 'petugas-ab12cd34.jpg' : null,
    };

class ApiAkunTiruan extends ApiKlien {
  ApiAkunTiruan() : super(alamat: 'http://uji.invalid', token: 'jwt-lama');
  List<int>? fotoDiunggah;
  String? profilDiubah, emailDiminta;
  Json _akun = akun();
  int nHapusFoto = 0, nUbah = 0, nStatus = 0, salah = 0;

  Json info(String token, {int berlaku = 600, int jeda = 60, String status = 'aktif'}) => {
        'token_permintaan': token, 'status': status, 'berlaku_dalam': berlaku, 'kirim_ulang_dalam': jeda,
        'sisa_percobaan': 5,
      };

  @override
  Future<Json> unggahFoto(List<int> isi, String namaBerkas) async {
    fotoDiunggah = isi;
    return _akun = {..._akun, 'ada_foto': true, 'foto_versi': 'petugas-ab12cd34.jpg'};
  }

  @override
  Future<Json> hapusFoto() async {
    nHapusFoto++;
    return _akun = {..._akun, 'ada_foto': false, 'foto_versi': null};
  }

  @override
  Future<Json> ubahProfil(String nama) async {
    profilDiubah = nama;
    return {'pesan': 'Profil disimpan.', 'pengguna': _akun = {..._akun, 'nama': nama}};
  }

  @override
  Future<Json> ubahEmail(String email, String saatIni) async {
    if (saatIni != sandiLama) throw ApiGalat('Kata sandi saat ini salah. Sisa percobaan 4.', kode: 400);
    emailDiminta = email;
    return {'pesan': 'Kode OTP dikirim ke email baru b***@uji.test.', 'email_tersamar': 'b***@uji.test',
            ...info('token-email-xxxxxxxxxxxxxxxxxxxxxxx')};
  }

  @override
  Future<Json> ubahEmailKonfirmasi(String token, String kode) async {
    if (kode != '123456') throw ApiGalat('Kode salah. Sisa percobaan 4.', kode: 400, data: {'sisa_percobaan': 4});
    return {'pesan': 'Email akun berhasil diubah.', 'pengguna': _akun = {..._akun, 'email': emailDiminta}};
  }

  @override
  Future<Json> ubahSandi(String saatIni, String baru, String konfirmasi) async {
    nUbah++;
    if (saatIni != sandiLama) {
      salah++;
      throw ApiGalat('Kata sandi saat ini salah. Sisa percobaan ${5 - salah}.', kode: 400, data: {'sisa_percobaan': 5 - salah});
    }
    return {'pesan': 'Kode OTP dikirim ke p***@uji.test.', 'email_tersamar': 'p***@uji.test',
            ...info('token-ubah-1-xxxxxxxxxxxxxxxxxxxxxx')};
  }

  @override
  Future<Json> statusOtp(String token) async {
    nStatus++;
    return info(token, berlaku: 540, jeda: 0);
  }

  @override
  Future<Json> ubahSandiKonfirmasi(String token, String kode) async {
    if (kode != '123456') throw ApiGalat('Kode salah. Sisa percobaan 4.', kode: 400, data: {'sisa_percobaan': 4});
    return {'pesan': 'Kata sandi berhasil diubah.', 'token': 'jwt-baru', 'pengguna': akun()};
  }

  // lupa kata sandi dari tab Akun
  @override
  Future<Json> lupaSandi(String identitas) async => {'pesan': 'Kode dikirim.', ...info('token-lupa-xxxxxxxxxxxxxxxxxxxxxxx')};
  @override
  Future<Json> lupaSandiVerifikasi(String token, String kode) async =>
      {'token_atur': 'token-atur-xxxxxxxxxxxxxxxxxxxxx', 'berlaku_dalam': 600};
  @override
  Future<Json> lupaSandiAtur(String tokenAtur, String baru, String konfirmasi) async =>
      {'pesan': 'Kata sandi baru tersimpan. Silakan masuk dengan kata sandi baru.'};
}

class AplikasiUji extends StatelessWidget {
  const AplikasiUji(this.sesi, this.halaman, {super.key});
  final Sesi sesi;
  final Widget halaman;

  @override
  Widget build(BuildContext context) => SesiScope(
        sesi: sesi,
        child: MaterialApp(
          theme: buatTema(),
          home: ListenableBuilder(
            listenable: sesi,
            builder: (_, _) => Scaffold(body: sesi.masuk ? halaman : const Text('HALAMAN MASUK')),
          ),
        ),
      );
}

void ukuranPonsel(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.625;
  addTearDown(t.view.reset);
}

Future<void> ketuk(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Sesi sesiMasuk(ApiAkunTiruan api, {Json? pengguna, bool ingat = true}) => Sesi(api: api)
  ..pengguna = pengguna ?? akun()
  ..ingatSaya = ingat;

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('tab Akun menampilkan email dan menu keamanan; akun tanpa email diberi petunjuk', (t) async {
    ukuranPonsel(t);
    await t.pumpWidget(AplikasiUji(sesiMasuk(ApiAkunTiruan()), const HalamanAkun()));
    expect(find.text('petugas@uji.test'), findsOneWidget);
    expect(find.text('Ubah kata sandi'), findsOneWidget);
    expect(find.text('Lupa kata sandi'), findsOneWidget);
    expect(find.text('Ubah Profil'), findsOneWidget);

    await t.pumpWidget(AplikasiUji(sesiMasuk(ApiAkunTiruan(), pengguna: akun(email: null)), const HalamanAkun()));
    await t.pumpAndSettle();
    expect(find.text('Belum ada email'), findsOneWidget);
    expect(find.textContaining('Minta admin menambahkan email'), findsOneWidget);
  });

  testWidgets('foto dari galeri dipilih di form Ubah Profil lalu diunggah saat disimpan', (t) async {
    ukuranPonsel(t);
    final api = ApiAkunTiruan();
    final sesi = sesiMasuk(api);
    ImageSource? sumberDipakai;
    final isi = Uint8List.fromList(List.filled(1000, 7));
    await t.pumpWidget(AplikasiUji(sesi, HalamanAkun(pemilihFoto: (s) async {
      sumberDipakai = s;
      return XFile.fromData(isi, name: 'foto.png');
    })));
    await ketuk(t, find.text('Ubah Profil'));
    expect(find.widgetWithText(FilledButton, 'Simpan Profil'), findsOneWidget);
    await ketuk(t, find.text('Tambah foto'));
    expect(find.text('Hapus foto'), findsNothing);              // belum ada foto yang dapat dihapus
    await ketuk(t, find.text('Pilih dari galeri'));
    expect(sumberDipakai, ImageSource.gallery);
    expect(api.fotoDiunggah, isNull);                           // baru diunggah saat disimpan
    expect(find.text('Foto baru diunggah saat profil disimpan.'), findsOneWidget);
    await ketuk(t, find.widgetWithText(FilledButton, 'Simpan Profil'));
    expect(api.fotoDiunggah, isi);
    expect(api.profilDiubah, isNull);                           // nama tidak berubah, tidak dikirim
    expect(find.text('Profil disimpan.'), findsOneWidget);
    expect(sesi.pengguna!['ada_foto'], isTrue);
  });

  testWidgets('foto lebih dari 2 MB ditolak sebelum diunggah', (t) async {
    ukuranPonsel(t);
    final api = ApiAkunTiruan();
    await t.pumpWidget(AplikasiUji(sesiMasuk(api), HalamanAkun(
        pemilihFoto: (_) async => XFile.fromData(Uint8List(2 * 1024 * 1024 + 1), name: 'besar.jpg'))));
    await ketuk(t, find.text('Ubah Profil'));
    await ketuk(t, find.text('Tambah foto'));
    await ketuk(t, find.text('Ambil foto dengan kamera'));
    expect(find.text('Ukuran foto paling besar 2 MB. Pilih foto lain.'), findsOneWidget);
    expect(find.text('Foto baru diunggah saat profil disimpan.'), findsNothing);
    expect(api.fotoDiunggah, isNull);
  });

  testWidgets('hapus foto dan ubah nama disimpan bersama; Reset mengembalikan isian', (t) async {
    ukuranPonsel(t);
    final api = ApiAkunTiruan();
    final sesi = sesiMasuk(api, pengguna: akun(foto: true));
    await t.pumpWidget(AplikasiUji(sesi, const HalamanAkun()));
    await ketuk(t, find.text('Ubah Profil'));
    expect(find.widgetWithText(FilledButton, 'Simpan Profil'), findsOneWidget);
    expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Simpan Profil')).onPressed, isNull);
    await t.enterText(find.byType(TextFormField).at(0), 'Petugas Uji Baru');
    await ketuk(t, find.text('Reset'));
    expect(find.text('Petugas Uji'), findsWidgets);
    await ketuk(t, find.text('Ubah foto'));
    await ketuk(t, find.text('Hapus foto'));
    await t.enterText(find.byType(TextFormField).at(0), 'Petugas Uji Baru');
    await ketuk(t, find.widgetWithText(FilledButton, 'Simpan Profil'));
    expect(api.nHapusFoto, 1);
    expect(api.profilDiubah, 'Petugas Uji Baru');
    expect(sesi.pengguna!['nama'], 'Petugas Uji Baru');
    expect(sesi.pengguna!['ada_foto'], isFalse);
    expect(find.text('Profil disimpan.'), findsOneWidget);
  });

  testWidgets('ubah email meminta kata sandi saat ini, lalu kode OTP dari email baru', (t) async {
    ukuranPonsel(t);
    final api = ApiAkunTiruan();
    final sesi = sesiMasuk(api);
    await t.pumpWidget(AplikasiUji(sesi, const HalamanAkun()));
    await ketuk(t, find.text('Ubah Profil'));
    expect(find.text('Kata sandi saat ini'), findsNothing);    // hanya muncul bila email diubah
    await t.enterText(find.byType(TextFormField).at(1), 'baru@uji.test');
    await t.pumpAndSettle();
    expect(find.text('Kata sandi saat ini'), findsOneWidget);
    await ketuk(t, find.widgetWithText(FilledButton, 'Simpan dan Kirim Kode'));
    expect(find.text('Kata sandi saat ini wajib diisi untuk mengganti email.'), findsOneWidget);
    expect(api.emailDiminta, isNull);
    await t.enterText(find.byType(TextFormField).at(2), sandiLama);
    await ketuk(t, find.widgetWithText(FilledButton, 'Simpan dan Kirim Kode'));
    expect(api.emailDiminta, 'baru@uji.test');
    expect(find.text('Masukkan Kode OTP'), findsOneWidget);
    expect(find.textContaining('Kode OTP dikirim ke email baru b***@uji.test.'), findsOneWidget);
    expect(await t.runAsync(() => sesi.bacaAman(kunciUbahEmail)),
        {'id_pengguna': 2, 'token_permintaan': 'token-email-xxxxxxxxxxxxxxxxxxxxxxx'});
    await t.enterText(find.byType(TextFormField), '000000');
    await ketuk(t, find.text('Verifikasi Kode'));
    expect(find.text('Kode salah. Sisa percobaan 4.'), findsOneWidget);
    await t.enterText(find.byType(TextFormField), '123456');
    await ketuk(t, find.text('Verifikasi Kode'));
    expect(find.text('Email akun berhasil diubah.'), findsOneWidget);
    expect(sesi.pengguna!['email'], 'baru@uji.test');
    expect(find.text('baru@uji.test'), findsOneWidget);         // tab Akun langsung menampilkan email baru
    expect(await t.runAsync(() => sesi.bacaAman(kunciUbahEmail)), isNull);
  });

  testWidgets('ubah kata sandi: kata sandi saat ini, aturan, kode OTP, lalu token baru', (t) async {
    ukuranPonsel(t);
    final api = ApiAkunTiruan();
    final sesi = sesiMasuk(api);
    await t.pumpWidget(AplikasiUji(sesi, const HalamanAkun()));
    await ketuk(t, find.text('Ubah kata sandi'));
    final isian = find.byType(TextFormField);
    // setiap kolom kata sandi memiliki ikon mata (DESIGN.md)
    expect(find.byTooltip('Tampilkan kata sandi'), findsNWidgets(3));

    await t.enterText(isian.at(0), 'salah123');
    await t.enterText(isian.at(1), sandiBaru);
    await t.enterText(isian.at(2), sandiBaru);
    await ketuk(t, find.text('Kirim Kode ke Email'));
    expect(find.text('Kata sandi saat ini salah. Sisa percobaan 4.'), findsOneWidget);

    await t.enterText(isian.at(0), sandiLama);
    await t.enterText(isian.at(1), sandiLama);
    await t.enterText(isian.at(2), sandiLama);
    await ketuk(t, find.text('Kirim Kode ke Email'));
    expect(find.text('Kata sandi baru tidak boleh sama dengan kata sandi saat ini.'), findsOneWidget);
    expect(api.nUbah, 1);

    await t.enterText(isian.at(1), sandiBaru);
    await t.enterText(isian.at(2), sandiBaru);
    await ketuk(t, find.text('Kirim Kode ke Email'));
    expect(find.text('Masukkan Kode OTP'), findsOneWidget);
    expect(find.text('Kode OTP dikirim ke p***@uji.test.'), findsOneWidget);
    // hanya token permintaan yang disimpan; kata sandi tidak pernah ditulis ke penyimpanan
    final simpan = await t.runAsync(() => sesi.bacaAman(kunciUbahSandi));
    expect(simpan, {'id_pengguna': 2, 'token_permintaan': 'token-ubah-1-xxxxxxxxxxxxxxxxxxxxxx'});

    await t.enterText(find.byType(TextFormField), '000000');
    await ketuk(t, find.text('Verifikasi Kode'));
    expect(find.text('Kode salah. Sisa percobaan 4.'), findsOneWidget);
    await t.enterText(find.byType(TextFormField), '123456');
    await ketuk(t, find.text('Verifikasi Kode'));

    expect(find.text('Kata sandi berhasil diubah.'), findsOneWidget);
    expect(sesi.api.token, 'jwt-baru');
    expect(await t.runAsync(() => const FlutterSecureStorage().read(key: 'token')), 'jwt-baru');
    expect(await t.runAsync(() => sesi.bacaAman(kunciUbahSandi)), isNull);
  });

  testWidgets('ubah kata sandi yang dibuka ulang melanjutkan langkah kode tanpa meminta kode baru', (t) async {
    ukuranPonsel(t);
    FlutterSecureStorage.setMockInitialValues(
        {kunciUbahSandi: '{"id_pengguna":2,"token_permintaan":"token-ubah-1-xxxxxxxxxxxxxxxxxxxxxx"}'});
    final api = ApiAkunTiruan();
    await t.pumpWidget(AplikasiUji(sesiMasuk(api), const HalamanUbahSandi()));
    await t.pumpAndSettle();
    expect(find.text('Masukkan Kode OTP'), findsOneWidget);
    expect(api.nUbah, 0);
    expect(api.nStatus, 1);
    expect(find.textContaining('Kode berlaku 9:00 lagi'), findsOneWidget);
  });

  testWidgets('permintaan ubah kata sandi milik akun lain tidak dilanjutkan', (t) async {
    ukuranPonsel(t);
    FlutterSecureStorage.setMockInitialValues(
        {kunciUbahSandi: '{"id_pengguna":9,"token_permintaan":"token-akun-lain-xxxxxxxxxxxxxxxxxx"}'});
    final api = ApiAkunTiruan();
    final sesi = sesiMasuk(api);
    await t.pumpWidget(AplikasiUji(sesi, const HalamanUbahSandi()));
    await t.pumpAndSettle();
    expect(find.text('Kirim Kode ke Email'), findsOneWidget);
    expect(api.nStatus, 0);
    expect(await t.runAsync(() => sesi.bacaAman(kunciUbahSandi)), isNull);
  });

  testWidgets('lupa kata sandi dari tab Akun mengakhiri sesi dengan pesan yang jelas', (t) async {
    ukuranPonsel(t);
    final sesi = sesiMasuk(ApiAkunTiruan());
    await t.pumpWidget(AplikasiUji(sesi, const HalamanAkun()));
    await ketuk(t, find.text('Lupa kata sandi'));
    expect(find.text('petugas'), findsOneWidget);               // username akun sudah terisi
    await ketuk(t, find.text('Kirim Kode'));
    await t.enterText(find.byType(TextFormField).last, '123456');
    await ketuk(t, find.text('Verifikasi Kode'));
    await t.enterText(find.byType(TextFormField).at(0), sandiBaru);
    await t.enterText(find.byType(TextFormField).at(1), sandiBaru);
    await ketuk(t, find.text('Simpan Kata Sandi'));
    expect(sesi.masuk, isFalse);
    expect(sesi.infoSesi, 'Kata sandi sudah diatur ulang. Silakan masuk dengan kata sandi baru.');
    expect(find.text('HALAMAN MASUK'), findsOneWidget);
  });

  testWidgets('form ubah kata sandi: kata sandi saat ini wajib, dan tautan lupa kata sandi mengakhiri sesi', (t) async {
    ukuranPonsel(t);
    final sesi = sesiMasuk(ApiAkunTiruan());
    await t.pumpWidget(AplikasiUji(sesi, const HalamanAkun()));
    await ketuk(t, find.text('Ubah kata sandi'));
    expect(find.text('Kata sandi saat ini'), findsOneWidget);
    // aturan kata sandi berada di bawah isian konfirmasi, bukan di antara dua isian kata sandi baru
    expect(t.getTopLeft(find.text('Paling sedikit 8 karakter')).dy,
        greaterThan(t.getTopLeft(find.text('Konfirmasi kata sandi baru')).dy));
    await ketuk(t, find.text('Lupa kata sandi saat ini?'));
    expect(find.text('petugas'), findsOneWidget);               // username akun sudah terisi
    await ketuk(t, find.text('Kirim Kode'));
    await t.enterText(find.byType(TextFormField).last, '123456');
    await ketuk(t, find.text('Verifikasi Kode'));
    await t.enterText(find.byType(TextFormField).at(0), sandiBaru);
    await t.enterText(find.byType(TextFormField).at(1), sandiBaru);
    await ketuk(t, find.text('Simpan Kata Sandi'));
    expect(sesi.masuk, isFalse);
    expect(sesi.infoSesi, 'Kata sandi sudah diatur ulang. Silakan masuk dengan kata sandi baru.');
    expect(find.text('HALAMAN MASUK'), findsOneWidget);
  });
}

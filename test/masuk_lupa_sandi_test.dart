// Uji widget tahap T7 revisi sidang: "Ingat saya" dan lupa kata sandi dengan kode OTP email.
// Layanan diganti klien tiruan yang meniru jawaban endpoint OTP (tests/test_otp.py menguji layanannya sendiri).
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:silakes_analyzer/api.dart';
import 'package:silakes_analyzer/halaman/lupa_sandi.dart';
import 'package:silakes_analyzer/halaman/masuk.dart';
import 'package:silakes_analyzer/main.dart';
import 'package:silakes_analyzer/sesi.dart';
import 'package:silakes_analyzer/tema.dart';

const pesanSeragam = 'Bila username atau email tersebut terdaftar dan memiliki email, kode OTP sudah dikirim ke '
    'email akun. Periksa kotak masuk dan folder spam.';

class ApiOtpTiruan extends ApiKlien {
  ApiOtpTiruan() : super(alamat: 'http://uji.invalid');
  int nMinta = 0, nStatus = 0, nKirimUlang = 0, salah = 0;
  Json? statusBerikut;
  ApiGalat? galatKirimUlang;
  String? sandiDiatur;
  String? identitasDiminta;

  Json info(String token, {int berlaku = 600, int jeda = 60, String status = 'aktif', int sisa = 5}) => {
        'token_permintaan': token, 'status': status, 'berlaku_dalam': berlaku, 'kirim_ulang_dalam': jeda,
        'sisa_percobaan': sisa,
      };

  @override
  Future<Json> masuk(String username, String kataSandi) async => {
        'token': 'jwt-uji',
        'pengguna': {'id_pengguna': 2, 'nama': 'Petugas Uji', 'username': username, 'peran': 'petugas', 'ada_foto': false},
      };

  @override
  Future<Json> saya() async => {'id_pengguna': 2, 'nama': 'Petugas Uji', 'username': 'petugas', 'peran': 'petugas'};

  @override
  Future<Json> lupaSandi(String identitas) async {
    nMinta++;
    identitasDiminta = identitas;
    return {'pesan': pesanSeragam, ...info('token-permintaan-$nMinta-xxxxxxxxxxxxxxxx')};
  }

  @override
  Future<Json> statusOtp(String token) async {
    nStatus++;
    return statusBerikut ?? info(token, berlaku: 575, jeda: 35);
  }

  @override
  Future<Json> lupaSandiKirimUlang(String token) async {
    nKirimUlang++;
    if (galatKirimUlang != null) throw galatKirimUlang!;
    return info('token-ulang-$nKirimUlang-xxxxxxxxxxxxxxxxxx', jeda: 120);
  }

  @override
  Future<Json> lupaSandiVerifikasi(String token, String kode) async {
    if (kode != '123456') {
      salah++;
      final sisa = 5 - salah;
      throw ApiGalat('Kode salah. Sisa percobaan $sisa.', kode: 400, data: {'sisa_percobaan': sisa});
    }
    return {'token_atur': 'token-atur-xxxxxxxxxxxxxxxxxxxx', 'berlaku_dalam': 600};
  }

  @override
  Future<Json> lupaSandiAtur(String tokenAtur, String baru, String konfirmasi) async {
    sandiDiatur = baru;
    return {'pesan': 'Kata sandi baru tersimpan. Silakan masuk dengan kata sandi baru.'};
  }
}

void ukuranPonsel(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.625;
  addTearDown(t.view.reset);
}

Future<void> pasang(WidgetTester t, Sesi sesi, Widget halaman) async {
  await t.pumpWidget(
      SesiScope(key: UniqueKey(), sesi: sesi, child: MaterialApp(theme: buatTema(), home: halaman)));
  await t.pumpAndSettle();
}

Future<void> ketuk(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<String?> baca(String kunci) => const FlutterSecureStorage().read(key: kunci);

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  // ---------- Ingat saya ----------

  test('Ingat saya dicentang: token dan username disimpan, sesi pulih saat aplikasi dibuka lagi', () async {
    final sesi = Sesi(api: ApiOtpTiruan());
    await sesi.muat();
    await sesi.masukDengan('petugas', 'rahasia123', ingat: true);
    expect(await baca('token'), 'jwt-uji');
    expect(await baca('username_ingat'), 'petugas');

    final dibukaLagi = Sesi(api: ApiOtpTiruan());
    await dibukaLagi.muat();
    expect(dibukaLagi.masuk, isTrue);
    expect(dibukaLagi.usernameIngat, 'petugas');

    // keluar tetap mengingat username, tetapi token dihapus
    await dibukaLagi.keluar();
    expect(await baca('token'), isNull);
    expect(await baca('username_ingat'), 'petugas');
  });

  test('Ingat saya tidak dicentang: token hanya di memori, sesi berakhir saat aplikasi ditutup', () async {
    final sesi = Sesi(api: ApiOtpTiruan());
    await sesi.muat();
    await sesi.masukDengan('petugas', 'rahasia123', ingat: false);
    expect(sesi.masuk, isTrue);
    expect(sesi.api.token, 'jwt-uji');
    expect(await baca('token'), isNull);
    expect(await baca('username_ingat'), isNull);

    final dibukaLagi = Sesi(api: ApiOtpTiruan());
    await dibukaLagi.muat();
    expect(dibukaLagi.masuk, isFalse);
  });

  test('token lama tanpa pilihan Ingat saya tidak dipakai lagi', () async {
    FlutterSecureStorage.setMockInitialValues({'token': 'jwt-versi-lama'});
    final sesi = Sesi(api: ApiOtpTiruan());
    await sesi.muat();
    expect(sesi.masuk, isFalse);
    expect(await baca('token'), isNull);
  });

  testWidgets('halaman masuk mengisi username yang diingat dan mencentang Ingat saya', (t) async {
    ukuranPonsel(t);
    FlutterSecureStorage.setMockInitialValues({'ingat_saya': '1', 'username_ingat': 'jazilah'});
    final sesi = Sesi(api: ApiOtpTiruan());
    await t.runAsync(sesi.muat);
    sesi.pengguna = null;   // sudah keluar, token tidak ada
    await pasang(t, sesi, const HalamanMasuk());
    expect(find.text('jazilah'), findsOneWidget);
    expect(t.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value, isTrue);
  });

  for (final centang in [false, true]) {
    testWidgets('halaman masuk meneruskan centang Ingat saya = $centang ke sesi', (t) async {
      ukuranPonsel(t);
      final sesi = Sesi(api: ApiOtpTiruan());
      await pasang(t, sesi, const HalamanMasuk());
      expect(t.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value, isFalse);   // bawaan tidak dicentang
      if (centang) await ketuk(t, find.text('Ingat saya'));
      await t.enterText(find.byType(TextFormField).at(0), 'petugas');
      await t.enterText(find.byType(TextFormField).at(1), 'rahasia123');
      await ketuk(t, find.text('Masuk'));
      expect(sesi.masuk, isTrue);
      expect(sesi.ingatSaya, centang);
      expect(await t.runAsync(() => baca('token')), centang ? 'jwt-uji' : isNull);
    });
  }

  // ---------- Lupa kata sandi ----------

  testWidgets('lupa kata sandi dari halaman masuk sampai kata sandi baru tersimpan', (t) async {
    ukuranPonsel(t);
    final api = ApiOtpTiruan();
    final sesi = Sesi(api: api);
    await pasang(t, sesi, const HalamanMasuk());
    await t.enterText(find.byType(TextFormField).first, 'petugas');
    await ketuk(t, find.text('Lupa kata sandi?'));

    // Langkah 1: username dari halaman masuk sudah terisi
    expect(find.text('Lupa Kata Sandi'), findsWidgets);
    expect(find.text('petugas'), findsOneWidget);
    await ketuk(t, find.text('Kirim Kode'));
    expect(api.nMinta, 1);
    expect(api.identitasDiminta, 'petugas');
    expect(find.text(pesanSeragam), findsOneWidget);
    expect(find.text('Kirim ulang kode dalam 1:00'), findsOneWidget);
    expect(await t.runAsync(() => sesi.bacaAman(kunciLupaSandi)),
        containsPair('token_permintaan', 'token-permintaan-1-xxxxxxxxxxxxxxxx'));

    // Langkah 2: kode salah lalu benar
    await t.enterText(find.byType(TextFormField), '000000');
    await ketuk(t, find.text('Verifikasi Kode'));
    expect(find.text('Kode salah. Sisa percobaan 4.'), findsOneWidget);
    expect(find.text('Kode OTP berupa 6 angka.'), findsNothing);   // hanya pesan server, tanpa pesan validasi ganda
    expect(find.textContaining('Sisa percobaan 4.'), findsNWidgets(2));
    await t.enterText(find.byType(TextFormField), '12ab34');   // huruf disaring, hanya angka masuk
    expect(find.text('1234'), findsOneWidget);
    await t.enterText(find.byType(TextFormField), '123456');
    await ketuk(t, find.text('Verifikasi Kode'));

    // Langkah 3: aturan kata sandi diperiksa sebelum dikirim
    expect(find.text('Buat Kata Sandi Baru'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).at(0), 'tanpaangka');
    await t.enterText(find.byType(TextFormField).at(1), 'tanpaangka');
    await ketuk(t, find.text('Simpan Kata Sandi'));
    expect(find.text('Kata sandi baru harus memuat huruf dan angka.'), findsOneWidget);
    expect(api.sandiDiatur, isNull);
    await t.enterText(find.byType(TextFormField).at(0), 'sandibaru2026');
    await t.enterText(find.byType(TextFormField).at(1), 'sandibaru2027');
    await t.pumpAndSettle();
    expect(find.text('Konfirmasi tidak sama dengan kata sandi baru.'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).at(1), 'sandibaru2026');
    await ketuk(t, find.text('Simpan Kata Sandi'));

    // Kembali ke halaman masuk dengan pesan berhasil; permintaan tersimpan sudah dihapus
    expect(api.sandiDiatur, 'sandibaru2026');
    expect(find.text('Kata sandi baru tersimpan. Silakan masuk dengan kata sandi baru.'), findsOneWidget);
    expect(find.text('petugas'), findsOneWidget);
    expect(await t.runAsync(() => sesi.bacaAman(kunciLupaSandi)), isNull);
  });

  testWidgets('halaman OTP yang dibuka ulang melanjutkan hitung mundur dari server tanpa kirim kode baru', (t) async {
    ukuranPonsel(t);
    final api = ApiOtpTiruan();
    final sesi = Sesi(api: api);
    await pasang(t, sesi, const HalamanLupaSandi(identitasAwal: 'petugas'));
    await ketuk(t, find.text('Kirim Kode'));
    expect(api.nMinta, 1);

    // halaman ditinggalkan, lalu dibuka lagi (state baru)
    await pasang(t, sesi, const HalamanLupaSandi());
    expect(find.text('Masukkan Kode OTP'), findsOneWidget);
    expect(api.nMinta, 1);                      // tidak ada pengiriman baru
    expect(api.nStatus, 1);                     // sisa waktu diambil dari server
    expect(find.text('Kirim ulang kode dalam 0:35'), findsOneWidget);
    expect(find.textContaining('Kode berlaku 9:35 lagi'), findsOneWidget);
  });

  testWidgets('kirim ulang yang ditolak server memakai sisa jeda dari server', (t) async {
    ukuranPonsel(t);
    final api = ApiOtpTiruan()
      ..galatKirimUlang = ApiGalat('Tunggu 42 detik sebelum meminta kode baru.', kode: 429, data: {'kirim_ulang_dalam': 42});
    final sesi = Sesi(api: api);
    FlutterSecureStorage.setMockInitialValues(
        {kunciLupaSandi: '{"identitas":"petugas","token_permintaan":"token-lama-xxxxxxxxxxxxxxxxxxxx"}'});
    api.statusBerikut = api.info('token-lama-xxxxxxxxxxxxxxxxxxxx', berlaku: 300, jeda: 0);
    await pasang(t, sesi, const HalamanLupaSandi());
    await ketuk(t, find.text('Kirim ulang kode'));
    expect(api.nKirimUlang, 1);
    expect(find.text('Tunggu 42 detik sebelum meminta kode baru.'), findsOneWidget);
    expect(find.text('Kirim ulang kode dalam 0:42'), findsOneWidget);
  });

  testWidgets('kode yang kedaluwarsa atau hangus tidak dapat diverifikasi', (t) async {
    ukuranPonsel(t);
    final api = ApiOtpTiruan();
    FlutterSecureStorage.setMockInitialValues(
        {kunciLupaSandi: '{"identitas":"petugas","token_permintaan":"token-lama-xxxxxxxxxxxxxxxxxxxx"}'});
    api.statusBerikut = api.info('token-lama-xxxxxxxxxxxxxxxxxxxx', berlaku: 0, jeda: 0, status: 'hangus', sisa: 0);
    await pasang(t, Sesi(api: api), const HalamanLupaSandi());
    expect(find.text('Kode sudah tidak berlaku karena salah 5 kali. Minta kode baru.'), findsOneWidget);
    final verifikasi = find.ancestor(of: find.text('Verifikasi Kode'), matching: find.byWidgetPredicate((w) => w is FilledButton));
    expect(t.widget<FilledButton>(verifikasi).onPressed, isNull);
    expect(t.widget<TextField>(find.byType(TextField)).enabled, isFalse);
  });

  testWidgets('permintaan yang sudah dipakai di tempat lain dimulai ulang dari langkah 1', (t) async {
    ukuranPonsel(t);
    final api = ApiOtpTiruan();
    FlutterSecureStorage.setMockInitialValues(
        {kunciLupaSandi: '{"identitas":"petugas","token_permintaan":"token-lama-xxxxxxxxxxxxxxxxxxxx"}'});
    api.statusBerikut = api.info('token-lama-xxxxxxxxxxxxxxxxxxxx', status: 'dipakai');
    final sesi = Sesi(api: api);
    await pasang(t, sesi, const HalamanLupaSandi());
    expect(find.text('Kirim Kode'), findsOneWidget);
    expect(find.textContaining('sudah selesai atau diganti'), findsOneWidget);
    expect(await t.runAsync(() => sesi.bacaAman(kunciLupaSandi)), isNull);
  });

  test('aturan kata sandi aplikasi sama dengan layanan', () {
    expect(periksaSandiBaru('pendek1'), 'Kata sandi baru paling sedikit 8 karakter.');
    expect(periksaSandiBaru('12345678'), 'Kata sandi baru harus memuat huruf dan angka.');
    expect(periksaSandiBaru('abcdefgh'), 'Kata sandi baru harus memuat huruf dan angka.');
    expect(periksaSandiBaru('a1' * 65), 'Kata sandi baru paling banyak 128 karakter.');
    expect(periksaSandiBaru('sandibaru2026'), isNull);
  });
}

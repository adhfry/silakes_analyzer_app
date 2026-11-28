// Uji tahap T9 revisi sidang: PIN dan sidik jari (P2.1.4, P2.8).
// Biometrik diganti tiruan, sehingga uji tidak memerlukan sensor sidik jari.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:silakes_analyzer/api.dart';
import 'package:silakes_analyzer/halaman/akun.dart';
import 'package:silakes_analyzer/keamanan.dart';
import 'package:silakes_analyzer/main.dart';
import 'package:silakes_analyzer/sesi.dart';
import 'package:silakes_analyzer/tema.dart';

const pinUji = '258036';

class BiometrikTiruan implements Biometrik {
  BiometrikTiruan({this.ada = true, this.berhasil = true});
  bool ada;
  bool berhasil;
  int dipanggil = 0;

  @override
  Future<bool> tersedia() async => ada;

  @override
  Future<bool> autentikasi(String alasan) async {
    dipanggil++;
    return berhasil;
  }
}

Json akun([int id = 2]) =>
    {'id_pengguna': id, 'nama': 'Petugas Uji', 'username': 'petugas', 'peran': 'petugas', 'email': 'p@uji.test'};

class ApiTiruan extends ApiKlien {
  ApiTiruan() : super(alamat: 'http://uji.invalid');
  int idMasuk = 2;

  @override
  Future<Json> saya() async => akun(idMasuk);

  @override
  Future<Json> masuk(String username, String kataSandi) async => {'token': 'jwt-uji', 'pengguna': akun(idMasuk)};

  // Beranda di balik layar kunci tidak diuji di sini.
  @override
  Future<Json> ringkasan() async => throw ApiGalat('tidak diuji');
}

Future<String?> baca(String k) => const FlutterSecureStorage().read(key: k);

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

Future<void> ketikPin(WidgetTester t, String pin) async {
  for (final d in pin.split('')) {
    await t.tap(find.text(d).last);
    await t.pump();
  }
  await t.pumpAndSettle();
}

/// Sesi tersimpan dengan Ingat saya, seperti ponsel yang aplikasinya ditutup lalu dibuka lagi.
Future<Sesi> sesiTersimpan({Biometrik? bio, String? pin = pinUji}) async {
  FlutterSecureStorage.setMockInitialValues({'token': 'jwt-uji', 'ingat_saya': '1', 'username_ingat': 'petugas'});
  final kunci = KunciAplikasi(biometrik: bio ?? BiometrikTiruan(ada: false));
  if (pin != null) await kunci.aturPin(2, pin);
  return Sesi(api: ApiTiruan(), kunci: kunci);
}

Future<void> bukaAplikasi(WidgetTester t, Sesi sesi) async {
  await t.pumpWidget(Aplikasi(sesi: sesi));
  await t.pump(const Duration(milliseconds: 1300));
  await t.pumpAndSettle();
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  // ---------- KunciAplikasi ----------

  test('PIN disimpan sebagai hash bergaram, bukan angka aslinya', () async {
    final k = KunciAplikasi(biometrik: BiometrikTiruan());
    await k.aturPin(2, pinUji);
    final hash1 = await baca('pin_hash');
    expect(hash1, isNot(contains(pinUji)));
    expect(hash1, hasLength(64));
    expect((await k.periksa(2, pinUji)).benar, isTrue);
    // PIN yang sama dibuat ulang memakai garam acak baru, sehingga hash-nya berbeda
    await k.aturPin(2, pinUji);
    expect(await baca('pin_hash'), isNot(hash1));
    // PIN milik akun lain tidak berlaku
    expect((await k.periksa(3, pinUji)).benar, isFalse);
  });

  test('PIN salah dihitung walaupun aplikasi dibuka ulang; salah ke-5 menghapus PIN dan sidik jari', () async {
    final k = KunciAplikasi(biometrik: BiometrikTiruan());
    await k.aturPin(2, pinUji);
    await k.aturBiometrik(true);
    expect((await k.periksa(2, '111111')).sisa, 4);
    expect((await k.periksa(2, '111112')).sisa, 3);
    final dibukaUlang = KunciAplikasi(biometrik: BiometrikTiruan());   // hitungan tidak kembali ke nol
    expect(await dibukaUlang.sisaPercobaan(), 3);
    expect((await dibukaUlang.periksa(2, '111113')).sisa, 2);
    expect((await dibukaUlang.periksa(2, '111114')).sisa, 1);
    final terakhir = await dibukaUlang.periksa(2, '111115');
    expect((terakhir.benar, terakhir.sisa), (false, 0));
    expect(await dibukaUlang.pinAktif(), isFalse);
    expect(await dibukaUlang.biometrikAktif(), isFalse);
  });

  test('PIN benar mengembalikan hitungan salah ke nol', () async {
    final k = KunciAplikasi(biometrik: BiometrikTiruan());
    await k.aturPin(2, pinUji);
    await k.periksa(2, '000001');
    await k.periksa(2, '000002');
    expect((await k.periksa(2, pinUji)).benar, isTrue);
    expect(await k.sisaPercobaan(), KunciAplikasi.maksSalah);
  });

  test('aturan PIN baru dan sidik jari hanya setelah PIN aktif', () async {
    expect(KunciAplikasi.periksaPinBaru('12345'), 'PIN berupa 6 angka.');
    expect(KunciAplikasi.periksaPinBaru('111111'), 'PIN tidak boleh 6 angka yang sama.');
    expect(KunciAplikasi.periksaPinBaru('123456'), 'PIN tidak boleh angka berurutan.');
    expect(KunciAplikasi.periksaPinBaru('987654'), 'PIN tidak boleh angka berurutan.');
    expect(KunciAplikasi.periksaPinBaru(pinUji), isNull);
    final k = KunciAplikasi(biometrik: BiometrikTiruan());
    expect(() => k.aturBiometrik(true), throwsStateError);
  });

  test('PIN akun sebelumnya dihapus saat akun lain masuk di ponsel yang sama', () async {
    final api = ApiTiruan();
    final sesi = Sesi(api: api, kunci: KunciAplikasi(biometrik: BiometrikTiruan()));
    await sesi.kunci.aturPin(2, pinUji);
    api.idMasuk = 7;
    await sesi.masukDengan('lain', 'rahasia123', ingat: true);
    expect(await sesi.kunci.pinAktif(), isFalse);
    expect(sesi.kunciAktif, isFalse);
  });

  test('aplikasi dikunci lagi hanya setelah ditinggal lebih dari satu menit', () async {
    final sesi = await sesiTersimpan();
    await sesi.muat();
    sesi.bukaKunci();
    sesi.kunciBila(const Duration(seconds: 30));
    expect(sesi.terkunci, isFalse);
    sesi.kunciBila(const Duration(minutes: 2));
    expect(sesi.terkunci, isTrue);
  });

  // ---------- layar kunci ----------

  testWidgets('aplikasi dengan PIN terkunci saat dibuka; PIN benar membuka aplikasi', (t) async {
    ukuranPonsel(t);
    final sesi = await t.runAsync(() => sesiTersimpan());
    await bukaAplikasi(t, sesi!);
    expect(find.text('Halo, Petugas Uji'), findsOneWidget);
    expect(find.byType(NavigationBar, skipOffstage: false), findsOneWidget);   // isi aplikasi tetap hidup
    expect(find.byType(NavigationBar), findsNothing);                          // tetapi tidak tampil
    expect(find.bySemanticsLabel('0 dari 6 angka PIN terisi'), findsOneWidget);
    await ketikPin(t, pinUji);
    expect(sesi.terkunci, isFalse);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('papan PIN: penanda terisi, Hapus satu angka, dan Reset mengosongkan PIN', (t) async {
    ukuranPonsel(t);
    final sesi = await t.runAsync(() => sesiTersimpan());
    await bukaAplikasi(t, sesi!);
    Finder tombol(String label) => find.ancestor(of: find.text(label), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton));
    bool aktif(String label) => t.widget<ButtonStyleButton>(tombol(label)).onPressed != null;
    expect(aktif('Hapus'), isFalse);
    expect(aktif('Reset'), isFalse);
    await ketikPin(t, '258');
    expect(find.bySemanticsLabel('3 dari 6 angka PIN terisi'), findsOneWidget);
    await t.tap(find.text('Hapus'));
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('2 dari 6 angka PIN terisi'), findsOneWidget);
    await t.tap(find.text('Reset'));
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('0 dari 6 angka PIN terisi'), findsOneWidget);
    expect(aktif('Reset'), isFalse);
    await ketikPin(t, pinUji);
    expect(sesi.terkunci, isFalse);
  });

  testWidgets('PIN salah 5 kali: sesi berakhir dan wajib masuk dengan kata sandi', (t) async {
    ukuranPonsel(t);
    final sesi = await t.runAsync(() => sesiTersimpan());
    await bukaAplikasi(t, sesi!);
    for (var i = 0; i < 4; i++) {
      await ketikPin(t, '111111');
    }
    expect(find.textContaining('PIN salah. Sisa 1 percobaan.'), findsOneWidget);
    await ketikPin(t, '111111');
    expect(sesi.masuk, isFalse);
    expect(find.text('Lupa kata sandi?'), findsOneWidget);
    expect(find.textContaining('PIN salah 5 kali'), findsOneWidget);
    expect(sesi.pesanSesi, startsWith('PIN salah 5 kali'));   // peringatan merah, bukan pesan informasi hijau
    expect(sesi.infoSesi, isNull);
    expect(await t.runAsync(() => baca('token')), isNull);
    expect(await t.runAsync(() => baca('pin_hash')), isNull);
  });

  testWidgets('sidik jari aktif: dialog sidik jari muncul otomatis dan membuka aplikasi', (t) async {
    ukuranPonsel(t);
    final bio = BiometrikTiruan();
    final sesi = await t.runAsync(() async {
      final s = await sesiTersimpan(bio: bio);
      await s.kunci.aturBiometrik(true);
      return s;
    });
    await bukaAplikasi(t, sesi!);
    expect(bio.dipanggil, 1);
    expect(sesi.terkunci, isFalse);
  });

  testWidgets('sidik jari gagal: PIN tetap dapat dipakai, tombol sidik jari dapat dicoba lagi', (t) async {
    ukuranPonsel(t);
    final bio = BiometrikTiruan(berhasil: false);
    final sesi = await t.runAsync(() async {
      final s = await sesiTersimpan(bio: bio);
      await s.kunci.aturBiometrik(true);
      return s;
    });
    await bukaAplikasi(t, sesi!);
    expect(sesi.terkunci, isTrue);
    await ketuk(t, find.text('Gunakan sidik jari'));
    expect(bio.dipanggil, 2);
    await ketikPin(t, pinUji);
    expect(sesi.terkunci, isFalse);
  });

  testWidgets('lupa PIN: PIN dimatikan dan pengguna masuk dengan kata sandi', (t) async {
    ukuranPonsel(t);
    final sesi = await t.runAsync(() => sesiTersimpan());
    await bukaAplikasi(t, sesi!);
    await ketuk(t, find.text('Lupa PIN? Masuk dengan kata sandi'));
    await ketuk(t, find.text('Masuk dengan kata sandi'));
    expect(sesi.masuk, isFalse);
    expect(find.textContaining('PIN dan sidik jari dinonaktifkan'), findsOneWidget);
    expect(await t.runAsync(() => baca('pin_hash')), isNull);
  });

  testWidgets('tanpa PIN, aplikasi langsung terbuka tanpa layar kunci', (t) async {
    ukuranPonsel(t);
    final sesi = await t.runAsync(() => sesiTersimpan(pin: null));
    await bukaAplikasi(t, sesi!);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.textContaining('Halo,'), findsNothing);
  });

  // ---------- tab Akun ----------

  Future<Sesi> sesiAkun(Biometrik bio) async {
    final s = Sesi(api: ApiTiruan(), kunci: KunciAplikasi(biometrik: bio))
      ..pengguna = akun()
      ..ingatSaya = true;
    return s;
  }

  Widget halamanAkun(Sesi sesi) =>
      SesiScope(sesi: sesi, child: MaterialApp(theme: buatTema(), home: const Scaffold(body: HalamanAkun())));

  testWidgets('aktifkan PIN dari tab Akun, lalu dialog menyarankan dan mengaktifkan sidik jari', (t) async {
    ukuranPonsel(t);
    final bio = BiometrikTiruan();
    final sesi = await sesiAkun(bio);
    await t.pumpWidget(halamanAkun(sesi));
    await t.pumpAndSettle();
    final sakelarBio = find.widgetWithText(SwitchListTile, 'Buka dengan sidik jari');
    expect(t.widget<SwitchListTile>(sakelarBio).onChanged, isNull);   // sebelum PIN aktif
    expect(find.textContaining('Aktifkan PIN terlebih dahulu'), findsOneWidget);

    await ketuk(t, find.text('Kunci aplikasi dengan PIN'));
    await ketikPin(t, '111111');
    expect(find.text('PIN tidak boleh 6 angka yang sama.'), findsOneWidget);
    await ketikPin(t, pinUji);
    expect(find.text('Ulangi PIN'), findsOneWidget);
    await ketikPin(t, '258037');
    expect(find.text('PIN ulangan tidak sama. Buat PIN baru dari awal.'), findsOneWidget);
    await ketikPin(t, pinUji);
    await ketikPin(t, pinUji);

    expect(find.text('Aktifkan sidik jari juga?'), findsOneWidget);
    await ketuk(t, find.text('Aktifkan'));
    expect(bio.dipanggil, 1);
    expect(await t.runAsync(() => sesi.kunci.biometrikAktif()), isTrue);
    expect(sesi.kunciAktif, isTrue);
    expect(t.widget<SwitchListTile>(sakelarBio).value, isTrue);
    expect(find.text('Ubah PIN'), findsOneWidget);
  });

  testWidgets('ponsel tanpa sidik jari: sakelar sidik jari nonaktif dengan alasan', (t) async {
    ukuranPonsel(t);
    final sesi = await sesiAkun(BiometrikTiruan(ada: false));
    await t.runAsync(() => sesi.kunci.aturPin(2, pinUji));
    await t.pumpWidget(halamanAkun(sesi));
    await t.pumpAndSettle();
    final sakelarBio = find.widgetWithText(SwitchListTile, 'Buka dengan sidik jari');
    expect(t.widget<SwitchListTile>(sakelarBio).onChanged, isNull);
    expect(find.textContaining('tidak mendukung sidik jari'), findsOneWidget);
  });

  testWidgets('matikan PIN memerlukan PIN saat ini dan ikut mematikan sidik jari', (t) async {
    ukuranPonsel(t);
    final sesi = await sesiAkun(BiometrikTiruan());
    await t.runAsync(() async {
      await sesi.kunci.aturPin(2, pinUji);
      await sesi.kunci.aturBiometrik(true);
    });
    await t.pumpWidget(halamanAkun(sesi));
    await t.pumpAndSettle();
    await ketuk(t, find.text('Kunci aplikasi dengan PIN'));
    expect(find.text('Masukkan PIN saat ini'), findsOneWidget);
    await ketikPin(t, '000001');
    expect(find.text('PIN saat ini salah. Sisa 4 percobaan.'), findsOneWidget);
    await ketikPin(t, pinUji);
    expect(await t.runAsync(() => sesi.kunci.pinAktif()), isFalse);
    expect(await t.runAsync(() => sesi.kunci.biometrikAktif()), isFalse);
    expect(find.text('PIN dan sidik jari dinonaktifkan.'), findsOneWidget);
  });
}

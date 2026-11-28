// Uji ujung ke ujung tahap T8 revisi sidang di emulator: tab Akun terhadap layanan Flask lokal
// (EMAIL_MODE=berkas) dengan alat baca kode test_driver/kotak_surat.py.
//
//   flutter drive --driver=test_driver/integration_test.dart --target=integration_test/akun_test.dart \
//     -d emulator-5554 --dart-define=API_URL=http://10.0.2.2:5000 \
//     --dart-define=USER_UJI=... --dart-define=SANDI_UJI=... --dart-define=SANDI_UJI_BARU=...
//
// Foto diunggah lewat klien API aplikasi dari perangkat (multipart sungguhan); pemilih foto sistem Android tidak
// dapat dikendalikan uji ini dan diperiksa terpisah dengan adb.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:silakes_analyzer/halaman/lupa_sandi.dart';
import 'package:silakes_analyzer/halaman/ubah_sandi.dart';
import 'package:silakes_analyzer/main.dart';
import 'package:silakes_analyzer/sesi.dart';

const userUji = String.fromEnvironment('USER_UJI');
const sandiUji = String.fromEnvironment('SANDI_UJI');
const sandiBaru = String.fromEnvironment('SANDI_UJI_BARU');
const kotakSurat = 'http://10.0.2.2:5098';

/// Gambar PNG 600 x 400 berwarna, dibuat di perangkat.
Future<List<int>> gambarPng() async {
  final perekam = ui.PictureRecorder();
  final kanvas = Canvas(perekam);
  kanvas.drawRect(const Rect.fromLTWH(0, 0, 600, 400), Paint()..color = const Color(0xFF224097));
  kanvas.drawCircle(const Offset(300, 200), 120, Paint()..color = const Color(0xFFFEF3C7));
  final gambar = await perekam.endRecording().toImage(600, 400);
  return (await gambar.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var permukaan = false;
  late Sesi sesi;

  Future<void> foto(WidgetTester t, String nama) async {
    if (!permukaan) {
      await binding.convertFlutterSurfaceToImage();
      permukaan = true;
    }
    await t.pump(const Duration(milliseconds: 300));
    await binding.takeScreenshot('t8_$nama');
  }

  Future<void> tunggu(WidgetTester t, Finder f, {int detik = 20}) async {
    for (var i = 0; i < detik * 4; i++) {
      await t.pump(const Duration(milliseconds: 250));
      if (f.evaluate().isNotEmpty) return;
    }
    throw TestFailure('Tidak muncul dalam $detik detik: $f');
  }

  Future<void> ketuk(WidgetTester t, Finder f) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pump(const Duration(milliseconds: 300));
  }

  /// Mengisi lewat controller, setara hasil mengetik (lihat alasan di integration_test/masuk_lupa_sandi_test.dart).
  Future<void> ketik(WidgetTester t, Finder f, String teks) async {
    t.widget<TextFormField>(f).controller!.text = teks;
    await t.pumpAndSettle();
  }

  Finder isianDi(Type halaman) => find.descendant(of: find.byType(halaman), matching: find.byType(TextFormField));

  Future<String> baca(String jalur) async => (await http.get(Uri.parse('$kotakSurat$jalur'))).body;

  Future<void> bukaAplikasi(WidgetTester t) async {
    sesi = Sesi();
    await t.pumpWidget(Aplikasi(key: UniqueKey(), sesi: sesi));
    await t.pump(const Duration(milliseconds: 1500));
    await t.pumpAndSettle();
    // Gerbang izin pada aplikasi yang baru dipasang: izin notifikasi diberikan dari laptop (adb pm grant).
    if (find.text('Izinkan Notifikasi').evaluate().isNotEmpty) {
      expect(await baca('/izinkan-notifikasi'), 'ok');
      await t.tap(find.text('Izinkan Notifikasi'));
      await t.pumpAndSettle();
    }
  }

  testWidgets('tab Akun: foto, ubah kata sandi dengan OTP, dan lupa kata sandi', (t) async {
    expect(userUji.isNotEmpty && sandiUji.isNotEmpty && sandiBaru.isNotEmpty, isTrue,
        reason: 'USER_UJI, SANDI_UJI, dan SANDI_UJI_BARU wajib diisi lewat --dart-define');
    await initializeDateFormatting('id_ID');
    await const FlutterSecureStorage().deleteAll();
    await bukaAplikasi(t);

    // Masuk dengan Ingat saya, lalu buka tab Akun
    final kolom = find.byType(TextFormField);
    await ketik(t, kolom.at(0), userUji);
    await ketik(t, kolom.at(1), sandiUji);
    await ketuk(t, find.text('Ingat saya'));
    await ketuk(t, find.widgetWithText(FilledButton, 'Masuk'));
    await tunggu(t, find.byType(NavigationBar));
    await ketuk(t, find.text('Akun').last);
    await tunggu(t, find.text('Keamanan Akun'));
    expect(find.text('uji.t7@contoh.test'), findsOneWidget);
    await foto(t, '01_akun');

    // 1. Foto akun diunggah dari perangkat lalu tampil di avatar
    sesi.perbaruiPengguna(await sesi.api.unggahFoto(await gambarPng(), 'uji.png'));
    await t.pumpAndSettle();
    await tunggu(t, find.text('Ubah Profil'));
    expect(sesi.pengguna!['ada_foto'], isTrue);
    await t.pump(const Duration(seconds: 2));
    await foto(t, '02_foto_terunggah');

    // 2. Ubah kata sandi dengan OTP
    await ketuk(t, find.text('Ubah kata sandi'));
    await tunggu(t, find.text('Kirim Kode ke Email'));
    final isianUbah = isianDi(HalamanUbahSandi);
    await ketik(t, isianUbah.at(0), sandiUji);
    await ketik(t, isianUbah.at(1), sandiBaru);
    await ketik(t, isianUbah.at(2), sandiBaru);
    await foto(t, '03_ubah_sandi_isian');
    final sebelum = int.parse(await baca('/jumlah'));
    await ketuk(t, find.text('Kirim Kode ke Email'));
    await tunggu(t, find.text('Masukkan Kode OTP'));
    expect(int.parse(await baca('/jumlah')), sebelum + 1);
    expect(find.textContaining('Kode OTP dikirim ke u***@contoh.test'), findsOneWidget);
    await foto(t, '04_ubah_sandi_kode');
    await ketik(t, isianDi(HalamanUbahSandi), await baca('/kode'));
    await ketuk(t, find.text('Verifikasi Kode'));
    await tunggu(t, find.text('Kata sandi berhasil diubah.'));
    await foto(t, '05_ubah_sandi_berhasil');

    // Token baru dipakai: permintaan berikutnya tetap diterima, dan sesi bertahan setelah aplikasi dibuka ulang
    await ketuk(t, find.text('Beranda').last);
    await t.pump(const Duration(seconds: 2));
    expect(find.byType(NavigationBar), findsOneWidget);
    await bukaAplikasi(t);
    expect(find.byType(NavigationBar), findsOneWidget);

    // 3. Hapus foto lewat form Ubah Profil
    await ketuk(t, find.text('Akun').last);
    await tunggu(t, find.text('Ubah Profil'));
    await ketuk(t, find.text('Ubah Profil'));
    await tunggu(t, find.text('Ubah foto'));
    await ketuk(t, find.text('Ubah foto'));
    await ketuk(t, find.text('Hapus foto'));
    await ketuk(t, find.widgetWithText(FilledButton, 'Simpan Profil'));
    await tunggu(t, find.text('Profil disimpan.'));
    expect(sesi.pengguna!['ada_foto'], isFalse);
    await foto(t, '06_foto_dihapus');

    // 4. Lupa kata sandi dari tab Akun: sesi berakhir dan halaman masuk memberi pesan
    await ketuk(t, find.text('Lupa kata sandi'));
    await tunggu(t, find.text('Kirim Kode'));
    expect(find.text(userUji), findsWidgets);
    await ketuk(t, find.text('Kirim Kode'));
    await tunggu(t, find.text('Masukkan Kode OTP'));
    await ketik(t, isianDi(HalamanLupaSandi), await baca('/kode'));
    await ketuk(t, find.text('Verifikasi Kode'));
    await tunggu(t, find.text('Buat Kata Sandi Baru'));
    await ketik(t, isianDi(HalamanLupaSandi).at(0), sandiUji);
    await ketik(t, isianDi(HalamanLupaSandi).at(1), sandiUji);
    await ketuk(t, find.text('Simpan Kata Sandi'));
    await tunggu(t, find.text('Kata sandi sudah diatur ulang. Silakan masuk dengan kata sandi baru.'));
    expect(find.byType(NavigationBar), findsNothing);
    await foto(t, '07_lupa_sandi_dari_akun');

    // Kata sandi hasil atur ulang dapat dipakai masuk
    await ketik(t, find.byType(TextFormField).at(1), sandiUji);
    await ketuk(t, find.widgetWithText(FilledButton, 'Masuk'));
    await tunggu(t, find.byType(NavigationBar));
  });
}

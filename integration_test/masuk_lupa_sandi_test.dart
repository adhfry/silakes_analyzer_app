// Uji ujung ke ujung tahap T7 revisi sidang di emulator: lupa kata sandi dengan kode OTP email dan "Ingat saya",
// terhadap layanan Flask lokal yang menulis email ke kotak surat berkas (EMAIL_MODE=berkas).
//
// Kode OTP dibaca dari alat uji test_driver/kotak_surat.py di laptop (http://10.0.2.2:5098/kode), sehingga uji ini tidak
// memerlukan akun email. Akun uji dan kata sandinya dibuat khusus untuk uji ini:
//   flutter drive --driver=test_driver/integration_test.dart --target=integration_test/masuk_lupa_sandi_test.dart \
//     -d emulator-5554 --dart-define=API_URL=http://10.0.2.2:5000 \
//     --dart-define=USER_UJI=... --dart-define=SANDI_UJI=... --dart-define=SANDI_UJI_BARU=...
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:silakes_analyzer/halaman/lupa_sandi.dart';
import 'package:silakes_analyzer/main.dart';
import 'package:silakes_analyzer/sesi.dart';

const userUji = String.fromEnvironment('USER_UJI');
const sandiUji = String.fromEnvironment('SANDI_UJI');
const sandiBaru = String.fromEnvironment('SANDI_UJI_BARU');
const kotakSurat = 'http://10.0.2.2:5098';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var permukaan = false;

  Future<void> foto(WidgetTester t, String nama) async {
    if (!permukaan) {
      await binding.convertFlutterSurfaceToImage();
      permukaan = true;
    }
    await t.pump(const Duration(milliseconds: 300));
    await binding.takeScreenshot('t7_$nama');
  }

  Future<void> tunggu(WidgetTester t, Finder f, {int detik = 20}) async {
    for (var i = 0; i < detik * 4; i++) {
      await t.pump(const Duration(milliseconds: 250));
      if (f.evaluate().isNotEmpty) return;
    }
    throw TestFailure('Tidak muncul dalam $detik detik: $f');
  }

  /// Papan ketik ditutup dulu, seperti pengguna yang selesai mengetik, agar tata letak tidak bergeser saat diketuk.
  Future<void> ketuk(WidgetTester t, Finder f) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pump(const Duration(milliseconds: 300));
  }

  // Halaman masuk tetap ada di bawah halaman lupa kata sandi, sehingga isian dicari di halaman yang tampil saja.
  Finder isianLupa() => find.descendant(of: find.byType(HalamanLupaSandi), matching: find.byType(TextFormField));

  /// Mengisi isian lewat controller-nya, setara dengan hasil mengetik. enterText tidak dipakai pada form dua isian
  /// karena di emulator, saat fokus pindah, layanan isi otomatis Android mengirim balik nilai grup isian dari sisi
  /// Android, yang tidak pernah menerima teks enterText, sehingga isian sebelumnya menjadi kosong. Pengetikan lewat
  /// papan ketik sungguhan diperiksa terpisah dengan adb (lihat log T7 di rencana revisi).
  Future<void> ketik(WidgetTester t, Finder f, String teks) async {
    t.widget<TextFormField>(f).controller!.text = teks;
    await t.pumpAndSettle();
  }

  String isiKolom(WidgetTester t, Finder f) => t.widget<TextFormField>(f).controller!.text;

  Future<String> baca(String jalur) async => (await http.get(Uri.parse('$kotakSurat$jalur'))).body;

  /// Aplikasi dibuka seperti baru dijalankan: Sesi baru membaca penyimpanan aman dari awal.
  Future<void> bukaAplikasi(WidgetTester t) async {
    await t.pumpWidget(Aplikasi(key: UniqueKey(), sesi: Sesi()));
    await t.pump(const Duration(milliseconds: 1500));
    await t.pumpAndSettle();
    // Gerbang izin pada aplikasi yang baru dipasang: izin notifikasi diberikan dari laptop (adb pm grant).
    if (find.text('Izinkan Notifikasi').evaluate().isNotEmpty) {
      expect(await baca('/izinkan-notifikasi'), 'ok');
      await t.tap(find.text('Izinkan Notifikasi'));
      await t.pumpAndSettle();
    }
  }

  Future<void> isiMasuk(WidgetTester t, String user, String sandi) async {
    final kolom = find.byType(TextFormField);
    await ketik(t, kolom.at(0), user);
    await ketik(t, kolom.at(1), sandi);
    expect([isiKolom(t, kolom.at(0)), isiKolom(t, kolom.at(1))], [user, sandi]);
    await ketuk(t, find.widgetWithText(FilledButton, 'Masuk'));
  }

  testWidgets('lupa kata sandi dengan OTP email dan Ingat saya', (t) async {
    expect(userUji.isNotEmpty && sandiUji.isNotEmpty && sandiBaru.isNotEmpty, isTrue,
        reason: 'USER_UJI, SANDI_UJI, dan SANDI_UJI_BARU wajib diisi lewat --dart-define');
    await initializeDateFormatting('id_ID');
    await const FlutterSecureStorage().deleteAll();
    await bukaAplikasi(t);
    expect(await baca('/jumlah'), '0');

    // 1. Minta kode
    await ketuk(t, find.text('Lupa kata sandi?'));
    await t.enterText(isianLupa(), userUji);
    await ketuk(t, find.text('Kirim Kode'));
    await tunggu(t, find.text('Masukkan Kode OTP'));
    expect(await baca('/jumlah'), '1');
    await foto(t, '01_kode_terkirim');

    // 2. Kode salah
    final kode = await baca('/kode');
    expect(kode, matches(RegExp(r'^\d{6}$')));
    final salah = ((int.parse(kode) + 1) % 1000000).toString().padLeft(6, '0');
    await t.enterText(isianLupa(), salah);
    await ketuk(t, find.text('Verifikasi Kode'));
    await tunggu(t, find.text('Kode salah. Sisa percobaan 4.'));
    await foto(t, '02_kode_salah');

    // 3. Halaman ditutup lalu dibuka lagi: langkah dan hitung mundur berlanjut, tidak ada email baru
    await ketuk(t, find.byTooltip('Kembali'));
    await tunggu(t, find.text('Lupa kata sandi?'));
    await ketuk(t, find.text('Lupa kata sandi?'));
    await tunggu(t, find.text('Masukkan Kode OTP'));
    expect(find.textContaining('Kirim ulang kode dalam 0:'), findsOneWidget);
    expect(find.textContaining('Sisa percobaan 4.'), findsOneWidget);
    expect(await baca('/jumlah'), '1');
    await foto(t, '03_dibuka_ulang');

    // 4. Kode benar dan kata sandi baru
    await t.enterText(isianLupa(), kode);
    await ketuk(t, find.text('Verifikasi Kode'));
    await tunggu(t, find.text('Buat Kata Sandi Baru'));
    await ketik(t, isianLupa().at(0), sandiBaru);
    await ketik(t, isianLupa().at(1), sandiBaru);
    expect([isiKolom(t, isianLupa().at(0)), isiKolom(t, isianLupa().at(1))], [sandiBaru, sandiBaru]);
    expect(find.byIcon(Icons.check_circle), findsNWidgets(3));   // ketiga aturan tercentang
    await foto(t, '04_sandi_baru');
    await ketuk(t, find.text('Simpan Kata Sandi'));
    await tunggu(t, find.text('Kata sandi baru tersimpan. Silakan masuk dengan kata sandi baru.'));
    await foto(t, '05_kembali_ke_masuk');

    // 5. Kata sandi lama ditolak; kata sandi baru dengan Ingat saya membuat sesi bertahan
    await isiMasuk(t, userUji, sandiUji);
    await tunggu(t, find.text('Username atau kata sandi salah.'));
    await ketuk(t, find.text('Ingat saya'));
    await isiMasuk(t, userUji, sandiBaru);
    await tunggu(t, find.byType(NavigationBar));
    await bukaAplikasi(t);
    expect(find.byType(NavigationBar), findsOneWidget);
    await foto(t, '06_ingat_saya_tetap_masuk');

    // 6. Keluar: username tetap diisi otomatis
    await ketuk(t, find.text('Akun').last);
    await ketuk(t, find.widgetWithText(OutlinedButton, 'Keluar'));
    await ketuk(t, find.widgetWithText(TextButton, 'Keluar'));
    await tunggu(t, find.text('Lupa kata sandi?'));
    expect(find.text(userUji), findsOneWidget);
    await foto(t, '07_keluar_username_diingat');

    // 7. Tanpa Ingat saya: sesi berakhir saat aplikasi dibuka ulang
    await ketuk(t, find.text('Ingat saya'));
    await isiMasuk(t, userUji, sandiBaru);
    await tunggu(t, find.byType(NavigationBar));
    await bukaAplikasi(t);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Lupa kata sandi?'), findsOneWidget);
    expect(find.text(userUji), findsNothing);
    await foto(t, '08_tanpa_ingat_saya');
  });
}

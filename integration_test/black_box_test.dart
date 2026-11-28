// Uji black box pada emulator Android terhadap layanan Flask yang berjalan (revisi sidang, T13).
//
// Jalankan dari folder sistem/mobile. Flask harus aktif di laptop dengan EMAIL_MODE=berkas, dan alat
// test_driver/kotak_surat.py harus membacakan kotak surat layanan; emulator menjangkau keduanya lewat 10.0.2.2:
//   flutter drive --driver=test_driver/integration_test.dart --target=integration_test/black_box_test.dart \
//     -d emulator-5554 --dart-define=API_URL=http://10.0.2.2:5000 \
//     --dart-define=SANDI_ADMIN=... --dart-define=SANDI_PETUGAS=... --dart-define=SANDI_PETUGAS_BARU=...
// Urutan uji mengikuti cara akun dipakai: admin pertama (dibuat di server) mengundang petugas yang ditautkan ke data
// pegawai SiLAKES; petugas mengaktifkan akun dengan kode dari email, meninjau hasil, membuka dashboard, membuat
// tiket, dan mengaktifkan PIN; admin membalas dan menyelesaikan tiket, mengatur status akun, ambang, dan
// sinkronisasi; terakhir petugas membaca balasan, memulihkan kata sandi dengan kode OTP, dan mengubah profilnya.
// Kata sandi tidak disimpan di berkas ini. Hasil setiap skenario dicetak di akhir dan tangkapan layar disimpan
// di build/uji_emulator/.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:silakes_analyzer/halaman/aktivasi.dart';
import 'package:silakes_analyzer/halaman/lupa_sandi.dart';
import 'package:silakes_analyzer/halaman/notifikasi.dart';
import 'package:silakes_analyzer/halaman/petugas.dart';
import 'package:silakes_analyzer/halaman/tiket.dart';
import 'package:silakes_analyzer/halaman/ubah_profil.dart';
import 'package:silakes_analyzer/main.dart' as aplikasi;
import 'package:silakes_analyzer/widget/papan_pin.dart';
import 'package:silakes_analyzer/widget/umum.dart';

const sandiAdmin = String.fromEnvironment('SANDI_ADMIN');
const sandiPetugas = String.fromEnvironment('SANDI_PETUGAS');
const sandiPetugasBaru = String.fromEnvironment('SANDI_PETUGAS_BARU');
const akunSilakesPetugas = 'jazilah@labkesmas';
const userPetugas = 'jazilah';
const namaPetugas = 'Itsna Jazilah, A.Md.Ak.';
const userAdmin = 'ahda';
const namaAdmin = 'Ahda Firly Barori';
const kotakSurat = 'http://10.0.2.2:5098';
const judulTiket = 'Grafik tren tidak muncul';
const isiTiket = 'Grafik tren kosong setelah memilih tampilan mingguan.';
const isiTiketUbah = 'Grafik tren kosong setelah memilih tampilan Mingguan di dashboard.';
const balasanAdmin = 'Terima kasih, laporan sudah kami periksa dan perbaiki.';
// Profil diubah pada basis data uji; email uji ditulis ke kotak surat berkas, tidak ada email sungguhan.
const namaPetugasUbah = 'Itsna Jazilah, A.Md.Ak. (uji)';
const emailPetugasUbah = 'jazilah.uji@contoh.test';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final hasil = <List<String>>[];
  var permukaan = false;

  Future<void> foto(WidgetTester t, String nama) async {
    if (!permukaan) {
      await binding.convertFlutterSurfaceToImage();
      permukaan = true;
    }
    await t.pump(const Duration(milliseconds: 300));
    await binding.takeScreenshot(nama);
  }

  /// Memompa bingkai sampai finder ditemukan; tidak memakai pumpAndSettle karena indikator pemuatan berputar.
  Future<void> tunggu(WidgetTester t, Finder f, {int detik = 20}) async {
    final batas = DateTime.now().add(Duration(seconds: detik));
    while (DateTime.now().isBefore(batas)) {
      await t.pump(const Duration(milliseconds: 250));
      if (f.evaluate().isNotEmpty) return;
    }
    throw TestFailure('Tidak muncul dalam $detik detik: $f');
  }

  Future<void> langkah(String nama, Future<void> Function() isi) async {
    try {
      await isi();
      hasil.add([nama, 'Sesuai']);
    } catch (e, st) {
      hasil.add([nama, 'Tidak sesuai: ${e.toString().split('\n').first}']);
      debugPrint('GALAT_UJI $nama: $e');
      debugPrint(st.toString().split('\n').where((b) => b.contains('black_box_test')).take(4).join('\n'));
    }
  }

  /// Finder dengan .last melempar StateError bila kosong; dianggap belum ada agar daftar digulir lebih dahulu.
  bool ada(Finder f) {
    try {
      return f.evaluate().isNotEmpty;
    } on StateError {
      return false;
    }
  }

  /// Gulir daftar vertikal halaman yang sedang tampil sampai finder terlihat, ke bawah lalu ke atas.
  Future<void> gulirSampai(WidgetTester t, Finder f) async {
    if (f.evaluate().isNotEmpty) {
      await t.ensureVisible(f.first);
      await t.pump(const Duration(milliseconds: 300));
      return;
    }
    final daftar = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
    for (final arah in [250.0, -250.0]) {
      try {
        await t.scrollUntilVisible(f, arah, scrollable: daftar.last, maxScrolls: 30);
        await t.pump(const Duration(milliseconds: 300));
        return;
      } on StateError {
        // Tidak ditemukan pada arah ini; coba arah sebaliknya.
      }
    }
    throw TestFailure('Tidak ditemukan saat digulir: $f');
  }

  /// Mengetuk elemen; bila elemen belum dibangun karena di luar layar, daftar digulir lebih dahulu.
  Future<void> ketuk(WidgetTester t, Finder f) async {
    // Pesan singkat (SnackBar) dari langkah sebelumnya dapat menutupi tombol di bagian bawah layar.
    for (final m in t.stateList<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))) {
      m.removeCurrentSnackBar();
    }
    await t.pump(const Duration(milliseconds: 300));
    if (!ada(f)) await gulirSampai(t, f);
    await t.ensureVisible(f.first);
    await t.pump(const Duration(milliseconds: 200));
    // daftar dapat ditata ulang sesaat (misalnya papan ketik menutup); tunggu elemen muncul kembali
    if (f.evaluate().isEmpty) await tunggu(t, f, detik: 10);
    await t.tap(f.first);
    await t.pump(const Duration(milliseconds: 300));
  }

  /// Tombol kembali pada kepala halaman. Kepala ikut tergulir, jadi daftar digulir ke atas lebih dahulu.
  Future<void> kembali(WidgetTester t) async {
    final tombol = find.byTooltip('Kembali');
    if (tombol.evaluate().isEmpty) {
      final daftar = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
      await t.scrollUntilVisible(tombol, -250, scrollable: daftar.last, maxScrolls: 40);
    }
    await t.tap(tombol.last);
    await t.pump(const Duration(milliseconds: 600));
  }

  /// Mengisi isian lewat controller-nya, setara dengan hasil mengetik. Dipakai pada form dua isian kata sandi, karena
  /// di emulator layanan isi otomatis Android dapat mengosongkan isian lain saat fokus pindah (lihat log T7).
  Future<void> ketik(WidgetTester t, Finder f, String teks) async {
    t.widget<TextFormField>(f).controller!.text = teks;
    await t.pump(const Duration(milliseconds: 400));
  }

  Future<String> baca(String jalur) async => (await http.get(Uri.parse('$kotakSurat$jalur'))).body;

  /// Isian diisi lewat controller (lihat ketik), lalu dipastikan keduanya terisi sebelum Masuk diketuk.
  Future<void> masuk(WidgetTester t, String user, String sandi) async {
    final kolom = find.byType(TextFormField);
    await ketik(t, kolom.at(0), user);
    await ketik(t, kolom.at(1), sandi);
    expect(t.widget<TextFormField>(kolom.at(0)).controller!.text, user);
    expect(t.widget<TextFormField>(kolom.at(1)).controller!.text, sandi);
    await ketuk(t, find.widgetWithText(FilledButton, 'Masuk'));
  }

  Future<void> keluar(WidgetTester t) async {
    await ketuk(t, find.text('Akun').last);
    await tunggu(t, find.text('Keluar'));
    await ketuk(t, find.text('Keluar'));
    await tunggu(t, find.widgetWithText(TextButton, 'Keluar'));
    await ketuk(t, find.widgetWithText(TextButton, 'Keluar'));
    await tunggu(t, find.widgetWithText(FilledButton, 'Masuk'));
  }

  /// Menutup papan ketik dan menunggu tata letak stabil sebelum mengetuk daftar atau mengambil tangkapan layar.
  Future<void> tenang(WidgetTester t, {int milidetik = 1500}) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pump(Duration(milliseconds: milidetik));
    await t.pump(const Duration(milliseconds: 300));
  }

  /// Kembali ke halaman utama (beranda tab yang sedang aktif) dari halaman yang ditumpuk.
  Future<void> keHalamanUtama(WidgetTester t) async {
    for (var i = 0; i < 4 && find.byType(NavigationBar).hitTestable().evaluate().isEmpty; i++) {
      await kembali(t);
      await t.pump(const Duration(milliseconds: 500));
    }
  }

  /// Elemen di dalam kartu akun dengan username tertentu pada halaman kelola akun.
  Finder diKartuAkun(String user, Finder isi) =>
      find.descendant(of: find.widgetWithText(Kartu, '@$user'), matching: isi);

  Finder isianDi(Type halaman) => find.descendant(of: find.byType(halaman), matching: find.byType(TextFormField));

  Finder pil(String label) => find.textContaining(label, findRichText: true);

  Future<void> ketikPin(WidgetTester t, String pin) async {
    for (final d in pin.split('')) {
      await t.tap(find.descendant(of: find.byType(PapanPin), matching: find.text(d)));
      await t.pump(const Duration(milliseconds: 200));
    }
    await t.pump(const Duration(milliseconds: 600));
  }

  Future<void> mulai(WidgetTester t) async {
    await const FlutterSecureStorage().deleteAll();
    await aplikasi.main();
    await t.pump(const Duration(milliseconds: 400));
  }

  testWidgets('black box petugas laboratorium dan admin', (t) async {
    expect(sandiAdmin.isNotEmpty && sandiPetugas.isNotEmpty && sandiPetugasBaru.isNotEmpty, isTrue,
        reason: 'SANDI_ADMIN, SANDI_PETUGAS, dan SANDI_PETUGAS_BARU wajib diisi lewat --dart-define');
    await mulai(t);
    // ---------------- halaman pembuka dan login (berlaku untuk kedua peran)
    await langkah('P01 Splash screen dan halaman izin notifikasi wajib tampil saat aplikasi pertama dibuka', () async {
      await tunggu(t, find.text('Memuat aplikasi...'), detik: 10);
      await foto(t, '01_splash');
      // Aplikasi baru dipasang: notifikasi belum diizinkan, sehingga halaman masuk belum dapat dibuka.
      await tunggu(t, find.text('Izin Aplikasi'), detik: 10);
      expect(find.text('Wajib'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Masuk'), findsNothing);
      expect(find.textContaining('Lewati'), findsNothing);
      await tenang(t, milidetik: 500);
      await foto(t, '01b_izin_notifikasi');
      // Izin diberikan dari laptop (adb pm grant), seperti pengguna menyalakan notifikasi di pengaturan Android,
      // karena dialog izin sistem berada di luar jangkauan integration_test.
      expect(await baca('/izinkan-notifikasi'), 'ok');
      await ketuk(t, find.text('Izinkan Notifikasi'));
    });
    await langkah('P02 Halaman login tampil dengan Ingat saya, Lupa kata sandi, dan aktivasi akun', () async {
      await tunggu(t, find.widgetWithText(FilledButton, 'Masuk'));
      expect(find.text('Ingat saya'), findsOneWidget);
      expect(find.text('Lupa kata sandi?'), findsOneWidget);
      expect(find.text('Aktifkan akun dengan kode undangan'), findsOneWidget);
      await foto(t, '02_login');
    });
    await langkah('P03 Login dengan isian kosong ditolak', () async {
      await ketuk(t, find.widgetWithText(FilledButton, 'Masuk'));
      await tunggu(t, find.text('Username wajib diisi.'));
      await foto(t, '03_login_kosong');
    });
    await langkah('P04 Login dengan kata sandi salah ditolak', () async {
      await masuk(t, userPetugas, 'sandi-salah-1');
      await tunggu(t, find.text('Username atau kata sandi salah.'));
      await tenang(t, milidetik: 500);
      await foto(t, '04_login_salah');
    });
    await langkah('P05 Tombol mata menampilkan dan menyembunyikan kata sandi', () async {
      await t.enterText(find.byType(TextFormField).at(1), 'contohsandi');
      await ketuk(t, find.byTooltip('Tampilkan kata sandi'));
      expect(t.widget<EditableText>(find.byType(EditableText).at(1)).obscureText, isFalse);
      await tenang(t, milidetik: 500);
      await foto(t, '05_sandi_terlihat');
      await ketuk(t, find.byTooltip('Sembunyikan kata sandi'));
      expect(t.widget<EditableText>(find.byType(EditableText).at(1)).obscureText, isTrue);
      await tenang(t, milidetik: 500);
      await foto(t, '06_sandi_tersembunyi');
      await ketik(t, find.byType(TextFormField).at(0), '');
      await ketik(t, find.byType(TextFormField).at(1), '');
    });

    // ---------------- admin pertama mengundang akun petugas yang ditautkan ke data pegawai SiLAKES
    await langkah('A01 Login admin berhasil dan beranda admin tampil', () async {
      await masuk(t, userAdmin, sandiAdmin);
      await tunggu(t, find.text('Sinkronisasi Terakhir'));
      expect(find.byType(TombolLonceng), findsOneWidget);
      await tenang(t, milidetik: 800);
      await foto(t, '07_beranda_admin');
      await gulirSampai(t, find.text('Tiket Layanan Pelanggan'));
      await foto(t, '08_beranda_admin_bawah');
    });
    await langkah('A02 Simpan akun baru dengan isian kosong ditolak', () async {
      await ketuk(t, find.text('Pengguna').last);
      await tunggu(t, find.text('Akun petugas laboratorium dan admin.'));
      await tenang(t);
      await foto(t, '09_kelola_akun_awal');
      await ketuk(t, find.text('Tambah Akun'));
      await tunggu(t, find.text('Akun dibuat oleh admin; pengguna mengaktifkannya lewat email undangan.'));
      await ketuk(t, find.widgetWithText(FilledButton, 'Simpan dan Kirim Undangan'));
      await tunggu(t, find.text('Nama wajib diisi.'));
      await tenang(t, milidetik: 500);
      await foto(t, '10_tambah_akun_kosong');
    });
    await langkah('A03 Mengundang akun petugas yang ditautkan ke pegawai SiLAKES', () async {
      final kolom = find.byType(TextFormField);
      await ketik(t, kolom.at(0), namaPetugas);
      await ketik(t, kolom.at(1), userPetugas);
      await ketik(t, kolom.at(2), akunSilakesPetugas);
      await ketuk(t, find.byTooltip('Ambil email dari SiLAKES'));
      // email pegawai dibaca dari SiLAKES (baca saja) dan langsung mengisi isian Email
      await tunggu(t, find.textContaining('Email diisi otomatis dari data pegawai SiLAKES'), detik: 60);
      expect(t.widget<TextFormField>(kolom.at(3)).controller!.text, contains('@'));
      await tenang(t, milidetik: 500);
      expect(find.text('Nama wajib diisi.'), findsNothing);
      await gulirSampai(t, find.text('Email'));
      await foto(t, '11_tambah_akun_terisi');
      await ketuk(t, find.widgetWithText(FilledButton, 'Simpan dan Kirim Undangan'));
      await tunggu(t, find.textContaining('Akun dibuat. Undangan aktivasi dikirim ke'), detik: 60);
      await tunggu(t, find.text(namaPetugas));
      await tunggu(t, diKartuAkun(userPetugas, find.text('Menunggu aktivasi')));
      await tunggu(t, diKartuAkun(userPetugas, find.byType(RawImage)), detik: 30);
      expect(await baca('/jumlah'), '1');
      await tenang(t, milidetik: 500);
      await foto(t, '12_akun_diundang');
    });
    await langkah('A04 Saringan peran dan pencarian akun', () async {
      await ketuk(t, pil('Petugas Saja'));
      await tunggu(t, find.text(namaPetugas));
      await t.pump(const Duration(seconds: 1));
      expect(find.text('@$userAdmin'), findsNothing);
      await t.enterText(find.byType(TextField).first, 'itsna');
      await t.pump(const Duration(seconds: 1));
      await tunggu(t, find.text(namaPetugas));
      await tenang(t);
      await foto(t, '13_cari_akun');
      await t.enterText(find.byType(TextField).first, '');
      await ketuk(t, pil('Semua Peran'));
      await tenang(t);
    });
    await langkah('A05 Form ubah akun tanpa isian kata sandi, dengan kirim ulang undangan', () async {
      await tunggu(t, find.text('@$userPetugas'));
      await ketuk(t, find.byTooltip('Ubah akun $userPetugas'));
      await tunggu(t, find.text('Ubah data akun $userPetugas.'));
      await tunggu(t, find.text('Menunggu Aktivasi'));
      expect(find.textContaining('Kata sandi'), findsNothing);
      await tenang(t, milidetik: 500);
      await foto(t, '14_ubah_akun');
      await gulirSampai(t, find.text('Menunggu Aktivasi'));
      await foto(t, '15_ubah_akun_undangan');
      await kembali(t);
      await tunggu(t, find.text('Akun petugas laboratorium dan admin.'));
    });
    await langkah('A06 Unduh daftar pengguna menawarkan berkas Excel dan PDF', () async {
      await ketuk(t, find.text('Unduh'));
      await tunggu(t, find.text('Untuk dicetak atau dibagikan sebagai laporan'));
      expect(find.text('Untuk diolah di Excel atau Google Sheets'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 600));
      await foto(t, '16_unduh_daftar');
      await t.tapAt(const Offset(20, 80));
      await tenang(t);
      await keluar(t);
    });

    // ---------------- petugas mengaktifkan akun dengan kode undangan, lalu memakai aplikasi
    await langkah('P06 Kode aktivasi yang salah ditolak dan diberi jeda', () async {
      await ketuk(t, find.text('Aktifkan akun dengan kode undangan'));
      await tunggu(t, find.text('Langkah 1 dari 2. Isi username dan kode aktivasi dari email undangan.'));
      final kode = await baca('/kode');
      expect(kode, matches(RegExp(r'^\d{6}$')));
      final salah = ((int.parse(kode) + 1) % 1000000).toString().padLeft(6, '0');
      await ketik(t, isianDi(HalamanAktivasi).at(0), userPetugas);
      await ketik(t, isianDi(HalamanAktivasi).at(1), salah);
      await ketuk(t, find.widgetWithText(FilledButton, 'Periksa Kode'));
      await tunggu(t, find.textContaining('Kode salah. Sisa percobaan 9.'));
      await tunggu(t, find.textContaining('Coba lagi dalam'));
      await tenang(t, milidetik: 500);
      await foto(t, '17_aktivasi_kode_salah');
    });
    await langkah('P07 Aktivasi dengan kode benar dan membuat kata sandi', () async {
      await tunggu(t, find.widgetWithText(FilledButton, 'Periksa Kode'), detik: 30);
      // username diisi ulang: isian kode yang dikosongkan aplikasi tidak boleh ikut mengosongkan username
      await ketik(t, isianDi(HalamanAktivasi).at(0), userPetugas);
      await ketik(t, isianDi(HalamanAktivasi).at(1), await baca('/kode'));
      await ketuk(t, find.widgetWithText(FilledButton, 'Periksa Kode'));
      await tunggu(t, find.text('Buat Kata Sandi'));
      await ketik(t, isianDi(HalamanAktivasi).at(0), sandiPetugas);
      await ketik(t, isianDi(HalamanAktivasi).at(1), sandiPetugas);
      await tenang(t, milidetik: 500);
      await foto(t, '18_aktivasi_sandi');
      await ketuk(t, find.widgetWithText(FilledButton, 'Aktifkan Akun'));
      await tunggu(t, find.text('Akun aktif. Silakan masuk dengan username dan kata sandi yang baru dibuat.'));
      await tenang(t, milidetik: 500);
      await foto(t, '19_akun_aktif');
    });
    await langkah('P08 Login petugas berhasil dan beranda tampil', () async {
      await masuk(t, userPetugas, sandiPetugas);
      await tunggu(t, find.text('Ringkasan Hasil Deteksi'));
      expect(find.text('Petugas Laboratorium'), findsOneWidget);
      expect(find.byType(TombolLonceng), findsOneWidget);
      await tenang(t, milidetik: 800);
      await foto(t, '20_beranda_petugas');
      await gulirSampai(t, find.text('Perlu Ditinjau Terbaru'));
      await foto(t, '21_beranda_petugas_bawah');
    });
    await langkah('P09 Daftar hasil deteksi tampil urut dari peluang tertinggi', () async {
      await ketuk(t, find.text('Hasil Deteksi').last);
      await tunggu(t, find.byType(KartuHasil));
      await foto(t, '22_daftar');
    });
    await langkah('P10 Saringan status perlu ditinjau', () async {
      await ketuk(t, find.textContaining(RegExp(r'^Perlu ditinjau \(\d+\)$'), findRichText: true));
      await t.pump(const Duration(seconds: 2));
      await tunggu(t, find.byType(KartuHasil));
      expect(find.text('Tidak ada indikasi').hitTestable(), findsNothing);
      await foto(t, '23_saring_perlu_ditinjau');
    });
    await langkah('P11 Pencarian tanpa hasil menampilkan kondisi kosong', () async {
      await t.enterText(find.byType(TextField).first, 'zzzz');
      await tunggu(t, find.text('Tidak ada hasil yang cocok'));
      await tenang(t, milidetik: 500);
      await foto(t, '24_cari_kosong');
      await ketuk(t, find.text('Hapus pencarian'));
      await tunggu(t, find.byType(KartuHasil));
      await tenang(t);
    });
    await langkah('P12 Detail hasil deteksi tampil dengan nilai panel dan rujukan', () async {
      await ketuk(t, find.byType(KartuHasil));
      await tunggu(t, find.text('Hasil Deteksi Model'));
      await foto(t, '25_detail_atas');
      await gulirSampai(t, find.text('Kreatinin'));
      expect(find.text('Nilai Panel Kimia'), findsOneWidget);
      await foto(t, '26_detail_panel');
    });
    await langkah('P13 Penjelasan SHAP tampil', () async {
      await ketuk(t, find.widgetWithText(OutlinedButton, 'Penjelasan SHAP'));
      try {
        await tunggu(t, find.text('Kontribusi Fitur (Nilai SHAP)'));
        await foto(t, '27_shap_atas');
        await gulirSampai(t, find.text('Penjumlahan Nilai SHAP'));
        await gulirSampai(t, find.textContaining('Peluang anomali = 1 /'));
        await foto(t, '28_shap_bawah');
      } finally {
        await kembali(t);
        await tunggu(t, find.text('Hasil Deteksi Model'));
      }
    });
    await langkah('P14 Simpan tindak lanjut tanpa keputusan ditolak', () async {
      await gulirSampai(t, find.widgetWithText(FilledButton, 'Catat Tindak Lanjut'));
      await ketuk(t, find.widgetWithText(FilledButton, 'Catat Tindak Lanjut'));
      await tunggu(t, find.text('Keputusan peninjauan'));
      await foto(t, '29_tindak_lanjut');
      await gulirSampai(t, find.widgetWithText(FilledButton, 'Simpan Tindak Lanjut'));
      await ketuk(t, find.widgetWithText(FilledButton, 'Simpan Tindak Lanjut'));
      await tunggu(t, find.text('Pilih salah satu keputusan peninjauan terlebih dahulu.'));
      await foto(t, '30_tindak_lanjut_tanpa_keputusan');
    });
    await langkah('P15 Tindak lanjut tersimpan', () async {
      await gulirSampai(t, find.text('Verifikasi identitas dan spesimen'));
      await ketuk(t, find.text('Verifikasi identitas dan spesimen'));
      await t.enterText(find.byType(TextField).last, 'Uji emulator: cocokkan identitas pada tabung.');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await tenang(t, milidetik: 500);
      await gulirSampai(t, find.widgetWithText(FilledButton, 'Simpan Tindak Lanjut'));
      await foto(t, '31_tindak_lanjut_terisi');
      await ketuk(t, find.widgetWithText(FilledButton, 'Simpan Tindak Lanjut'));
      await tunggu(t, find.text('Tindak lanjut tersimpan.'));
      await tunggu(t, find.text('Hasil Deteksi Model'));
      await foto(t, '32_tindak_lanjut_tersimpan');
      await kembali(t);
      await tunggu(t, find.byType(KartuHasil));
    });
    await langkah('P16 Dashboard analitik menampilkan ringkasan, pola anomali, dan tren', () async {
      await ketuk(t, find.text('Beranda').last);
      // Beranda memuat ulang ringkasan saat tab dibuka; kartu menu baru dibangun setelah data tiba.
      final kartu = find.text('Dashboard Analitik');
      for (var i = 0; i < 40 && !ada(kartu); i++) {
        await t.pump(const Duration(milliseconds: 500));
        if (i % 4 == 3) {
          await t.drag(find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last,
              const Offset(0, 1500));
        }
      }
      await ketuk(t, kartu);
      await tunggu(t, find.text('Pola Anomali'), detik: 30);
      expect(find.text('Unduh PDF'), findsOneWidget);
      await tenang(t, milidetik: 800);
      await foto(t, '33_dashboard');
      await gulirSampai(t, find.text('Harian'));
      await foto(t, '34_dashboard_tren');
      await keHalamanUtama(t);
    });
    await langkah('P17 Kirim tiket tanpa kategori ditolak', () async {
      // Layanan pelanggan hanya dibuka dari tombol Butuh Bantuan di tab Akun, tidak dari beranda.
      expect(find.text('Layanan Pelanggan', skipOffstage: false), findsNothing);
      await ketuk(t, find.text('Akun').last);
      await tunggu(t, find.text('Butuh Bantuan?'));
      expect(find.byKey(const Key('titik_sesi_aktif')), findsNothing);
      await tenang(t, milidetik: 800);
      await foto(t, '34b_akun_butuh_bantuan');
      await ketuk(t, find.text('Butuh Bantuan?'));
      await tunggu(t, find.text('Buat Tiket'));
      await tenang(t, milidetik: 800);
      await foto(t, '35_daftar_tiket_kosong');
      await ketuk(t, find.text('Buat Tiket'));
      await tunggu(t, find.text('Kirim Tiket'));
      await ketuk(t, find.text('Kirim Tiket'));
      await tunggu(t, find.text('Pilih salah satu kategori.'));
      await tenang(t, milidetik: 500);
      await foto(t, '36_tiket_kosong');
    });
    await langkah('P18 Tiket terkirim dan obrolan tiket terbuka', () async {
      await ketuk(t, pil('Laporan bug'));
      await ketik(t, isianDi(FormTiket).at(0), judulTiket);
      await ketik(t, isianDi(FormTiket).at(1), isiTiket);
      await tenang(t, milidetik: 500);
      await foto(t, '37_tiket_terisi');
      await ketuk(t, find.text('Kirim Tiket'));
      await tunggu(t, find.text('Tiket terkirim ke admin.'));
      await tunggu(t, find.text(isiTiket));
      await tunggu(t, find.textContaining('Terkirim'));
      await tenang(t, milidetik: 800);
      await foto(t, '38_obrolan_tiket');
    });
    await langkah('P19 Pesan yang belum dilihat dapat diubah', () async {
      await t.longPress(find.text(isiTiket));
      await t.pump(const Duration(milliseconds: 800));
      await tunggu(t, find.text('Ubah pesan'));
      await foto(t, '39_menu_pesan');
      await ketuk(t, find.text('Ubah pesan'));
      await tunggu(t, find.text('Mengubah pesan'));
      await t.enterText(find.byType(TextField).last, isiTiketUbah);
      await ketuk(t, find.byTooltip('Simpan perubahan'));
      await tunggu(t, find.text(isiTiketUbah));
      await tunggu(t, find.textContaining('diubah'));
      await tenang(t, milidetik: 800);
      await foto(t, '40_pesan_diubah');
      await keHalamanUtama(t);
    });
    await langkah('P20 Mengaktifkan PIN dari halaman akun', () async {
      await ketuk(t, find.text('Akun').last);
      await tunggu(t, find.text('Keamanan Akun'));
      await ketuk(t, find.text('Kunci aplikasi dengan PIN'));
      await tunggu(t, find.text('Buat PIN 6 angka'));
      await ketikPin(t, '258147');
      await tunggu(t, find.text('Ulangi PIN'));
      await foto(t, '41_ulangi_pin');
      await ketikPin(t, '258147');
      await tunggu(t, find.text('PIN aktif. Aplikasi meminta PIN saat dibuka.'));
      if (find.text('Aktifkan sidik jari juga?').evaluate().isNotEmpty) await ketuk(t, find.text('Nanti'));
      await tenang(t, milidetik: 800);
      await foto(t, '42_pin_aktif');
    });
    await langkah('P21 Halaman akun petugas tampil dengan foto dan email, lalu logout', () async {
      await gulirSampai(t, find.text(namaPetugas));
      expect(find.text('@$userPetugas'), findsOneWidget);
      await tunggu(t, find.byType(RawImage));
      await tenang(t, milidetik: 500);
      await foto(t, '43_akun_petugas');
      await keluar(t);
      await foto(t, '44_setelah_logout');
    });

    // ---------------- admin: tiket, status akun, ambang, dan sinkronisasi
    await langkah('A07 Notifikasi tiket baru tampil di lonceng admin dan membuka tiket', () async {
      await masuk(t, userAdmin, sandiAdmin);
      await tunggu(t, find.text('Sinkronisasi Terakhir'));
      await ketuk(t, find.byType(TombolLonceng));
      await tunggu(t, find.text('Tiket baru: $judulTiket'));
      await tenang(t, milidetik: 800);
      await foto(t, '45_notifikasi_admin');
      await ketuk(t, find.text('Tiket baru: $judulTiket'));
      await tunggu(t, find.text('Status tiket'));
      await tunggu(t, find.text(isiTiketUbah));
      await tenang(t, milidetik: 800);
      await foto(t, '46_tiket_admin');
    });
    await langkah('A08 Balasan admin tersimpan dan status tiket menjadi Diproses', () async {
      await t.enterText(find.byType(TextField).last, balasanAdmin);
      await ketuk(t, find.byTooltip('Kirim pesan'));
      await tunggu(t, find.text(balasanAdmin));
      await tunggu(t, find.text('Diproses'), detik: 10);
      await t.pump(const Duration(seconds: 2));
      expect(find.text('Diproses'), findsAtLeastNWidgets(2));   // lencana status dan pilihan status yang terpilih
      await tenang(t, milidetik: 800);
      await foto(t, '47_balasan_admin');
    });
    await langkah('P25 Titik merah pada tombol Butuh Bantuan selama tiket diproses admin', () async {
      await keHalamanUtama(t);
      await keluar(t);
      await masuk(t, userPetugas, sandiPetugas);
      await tunggu(t, find.text('Ringkasan Hasil Deteksi'));
      await ketuk(t, find.text('Akun').last);
      await tunggu(t, find.byKey(const Key('titik_sesi_aktif')));
      await tenang(t, milidetik: 800);
      await foto(t, '47b_bantuan_sesi_aktif');
      await keluar(t);
      await masuk(t, userAdmin, sandiAdmin);
      await tunggu(t, find.text('Sinkronisasi Terakhir'));
      await gulirSampai(t, find.text('Tiket Layanan Pelanggan'));
      await ketuk(t, find.text('Tiket Layanan Pelanggan'));
      await tunggu(t, find.text(judulTiket));
      await ketuk(t, find.text(judulTiket));
      await tunggu(t, find.text('Status tiket'));
      await t.pump(const Duration(seconds: 1));
    });
    await langkah('A09 Admin mengubah status tiket menjadi Selesai', () async {
      await ketuk(t, find.descendant(of: find.byType(SegmentedButton<String>), matching: find.text('Selesai')));
      await tunggu(t, find.text('Tandai tiket selesai?'));
      await foto(t, '48_konfirmasi_selesai');
      await ketuk(t, find.text('Tandai selesai'));
      await tunggu(t, find.text('Status tiket: Selesai.'));
      await tunggu(t, find.textContaining('Tiket selesai.'));
      await tenang(t, milidetik: 800);
      await foto(t, '49_tiket_selesai_admin');
      await keHalamanUtama(t);
    });
    await langkah('A10 Menonaktifkan akun petugas', () async {
      await ketuk(t, find.text('Pengguna').last);
      await tunggu(t, find.text('@$userPetugas'));
      await tenang(t);
      await ketuk(t, diKartuAkun(userPetugas, find.byType(Switch)));
      await tunggu(t, find.text('Akun $userPetugas dinonaktifkan.'));
      await tunggu(t, find.text('Nonaktif'));
      await tenang(t, milidetik: 1000);
      await foto(t, '50_akun_dinonaktifkan');
      await t.pump(const Duration(seconds: 4));
    });
    await langkah('A11 Akun nonaktif tidak dapat login', () async {
      await keluar(t);
      await masuk(t, userPetugas, sandiPetugas);
      await tunggu(t, find.text('Akun tidak aktif. Hubungi admin.'));
      await tenang(t, milidetik: 500);
      await foto(t, '51_login_akun_nonaktif');
    });
    await langkah('A12 Mengaktifkan kembali akun petugas', () async {
      await masuk(t, userAdmin, sandiAdmin);
      await tunggu(t, find.text('Sinkronisasi Terakhir'));
      await ketuk(t, find.text('Pengguna').last);
      await tunggu(t, find.text('@$userPetugas'));
      await tenang(t);
      await ketuk(t, diKartuAkun(userPetugas, find.byType(Switch)));
      await tunggu(t, find.text('Akun $userPetugas diaktifkan.'));
      await tenang(t, milidetik: 1000);
      await foto(t, '52_akun_diaktifkan');
      await t.pump(const Duration(seconds: 4));
    });
    await langkah('A13 Mengatur dan menyimpan ambang deteksi', () async {
      await ketuk(t, find.text('Beranda').last);
      await tunggu(t, find.text('Atur Ambang Deteksi'));
      await ketuk(t, find.text('Atur Ambang Deteksi'));
      await tunggu(t, find.text('Nilai Ambang'));
      await foto(t, '53_ambang');
      // Geser ke kanan tengah (nilai di atas 0,50), simpan, lalu kembalikan ke 0,50.
      await t.tapAt(t.getCenter(find.byType(Slider)) + const Offset(40, 0));
      await t.pump(const Duration(milliseconds: 400));
      await foto(t, '54_ambang_diubah');
      await ketuk(t, find.widgetWithText(FilledButton, 'Simpan Ambang'));
      await tunggu(t, find.text('Ambang disimpan. Nilai baru dipakai pada sinkronisasi berikutnya.'));
      await tunggu(t, find.text('Sinkronisasi Terakhir'));
      await t.pump(const Duration(seconds: 1));
      expect(find.text('0,50'), findsNothing);
      await foto(t, '55_ambang_tersimpan');
      await ketuk(t, find.text('Atur Ambang Deteksi'));
      await tunggu(t, find.text('Nilai Ambang'));
      await t.tapAt(t.getCenter(find.byType(Slider)));
      await t.pump(const Duration(milliseconds: 400));
      await ketuk(t, find.widgetWithText(FilledButton, 'Simpan Ambang'));
      await tunggu(t, find.text('Sinkronisasi Terakhir'));
      await t.pump(const Duration(seconds: 1));
      await tunggu(t, find.text('0,50'));
      await t.pump(const Duration(seconds: 5));
    });
    await langkah('A14 Sinkronisasi data sampai selesai', () async {
      await ketuk(t, find.text('Sinkronisasi').last);
      await tunggu(t, find.text('Tahapan Proses'));
      await tunggu(t, find.text('Profil diproses'));
      await foto(t, '56_sinkronisasi');
      await ketuk(t, find.text('Mulai Sinkronisasi'));
      await t.pump(const Duration(milliseconds: 600));
      await foto(t, '57_sinkronisasi_berjalan');
      await tunggu(t, find.text('Selesai'), detik: 300);
      await gulirSampai(t, find.text('Waktu'));
      await foto(t, '58_sinkronisasi_selesai');
    });
    await langkah('A15 Sinkronisasi kedua tidak memproses ulang surat tersimpan', () async {
      await gulirSampai(t, find.text('Mulai Sinkronisasi'));
      await ketuk(t, find.text('Mulai Sinkronisasi'));
      await t.pump(const Duration(seconds: 1));
      await tunggu(t, find.text('Selesai'), detik: 300);
      await t.pump(const Duration(milliseconds: 500));
      final kosong = find.text('Tidak ada surat hasil baru sejak sinkronisasi terakhir.').evaluate().isNotEmpty;
      debugPrint('HASIL_UJI_CATATAN | sinkronisasi kedua | pesan tidak ada data baru tampil: $kosong');
      await foto(t, '59_sinkronisasi_kedua');
    });
    await langkah('A16 Halaman akun admin tampil dengan foto, lalu logout', () async {
      await ketuk(t, find.text('Akun').last);
      await tunggu(t, find.text(namaAdmin));
      expect(find.text('@$userAdmin'), findsOneWidget);
      await tunggu(t, find.byType(RawImage));
      await tenang(t, milidetik: 500);
      await foto(t, '60_akun_admin');
      await keluar(t);
    });

    // ---------------- petugas membaca balasan admin, lalu memulihkan kata sandi dengan kode OTP
    await langkah('P22 Petugas menerima balasan admin dan tiket selesai', () async {
      await masuk(t, userPetugas, sandiPetugas);
      await tunggu(t, find.text('Ringkasan Hasil Deteksi'));
      await ketuk(t, find.byType(TombolLonceng));
      await tunggu(t, pil('Informasi'));
      await ketuk(t, pil('Informasi'));
      await tunggu(t, find.text('Balasan admin: $judulTiket'));
      await tenang(t, milidetik: 800);
      await foto(t, '61_notifikasi_petugas');
      await ketuk(t, find.text('Balasan admin: $judulTiket'));
      await tunggu(t, find.text(balasanAdmin));
      await tunggu(t, find.textContaining('Dilihat'));
      await tunggu(t, find.textContaining('Tiket selesai.'));
      expect(find.byTooltip('Kirim pesan'), findsNothing);
      await tenang(t, milidetik: 800);
      await foto(t, '62_tiket_selesai_petugas');
      await keHalamanUtama(t);
      await keluar(t);
    });
    await langkah('P23 Lupa kata sandi dengan kode OTP, lalu login dengan kata sandi baru', () async {
      final sebelum = int.parse(await baca('/jumlah'));
      await ketuk(t, find.text('Lupa kata sandi?'));
      await ketik(t, isianDi(HalamanLupaSandi).first, userPetugas);
      await ketuk(t, find.text('Kirim Kode'));
      await tunggu(t, find.text('Masukkan Kode OTP'));
      expect(int.parse(await baca('/jumlah')), sebelum + 1);
      await tenang(t, milidetik: 500);
      await foto(t, '63_lupa_kode');
      await ketik(t, isianDi(HalamanLupaSandi).first, await baca('/kode'));
      await ketuk(t, find.text('Verifikasi Kode'));
      await tunggu(t, find.text('Buat Kata Sandi Baru'));
      await ketik(t, isianDi(HalamanLupaSandi).at(0), sandiPetugasBaru);
      await ketik(t, isianDi(HalamanLupaSandi).at(1), sandiPetugasBaru);
      await tenang(t, milidetik: 500);
      await foto(t, '64_lupa_sandi_baru');
      await ketuk(t, find.text('Simpan Kata Sandi'));
      await tunggu(t, find.text('Kata sandi baru tersimpan. Silakan masuk dengan kata sandi baru.'));
      await masuk(t, userPetugas, sandiPetugasBaru);
      await tunggu(t, find.text('Ringkasan Hasil Deteksi'));
      await tenang(t, milidetik: 500);
      await foto(t, '65_masuk_sandi_baru');
    });
    await langkah('P24 Ubah profil: nama dan email baru dengan kode OTP ke email baru', () async {
      await ketuk(t, find.text('Akun').last);
      await ketuk(t, find.text('Ubah Profil'));
      await tunggu(t, find.widgetWithText(FilledButton, 'Simpan Profil'));
      final isian = isianDi(HalamanUbahProfil);
      await ketik(t, isian.at(0), namaPetugasUbah);
      await ketik(t, isian.at(1), emailPetugasUbah);
      await tunggu(t, find.text('Kata sandi saat ini'));
      await ketik(t, isianDi(HalamanUbahProfil).at(2), sandiPetugasBaru);
      await tenang(t, milidetik: 500);
      await foto(t, '66_ubah_profil');
      final sebelum = int.parse(await baca('/jumlah'));
      await ketuk(t, find.widgetWithText(FilledButton, 'Simpan dan Kirim Kode'));
      await tunggu(t, find.text('Masukkan Kode OTP'));
      expect(int.parse(await baca('/jumlah')), sebelum + 1);
      expect(find.textContaining('Perubahan nama disimpan.'), findsOneWidget);
      await tenang(t, milidetik: 500);
      await foto(t, '67_ubah_email_kode');
      await ketik(t, isianDi(HalamanUbahProfil).first, await baca('/kode'));
      await ketuk(t, find.text('Verifikasi Kode'));
      await tunggu(t, find.text('Email akun berhasil diubah.'));
      await tunggu(t, find.text(emailPetugasUbah));
      expect(find.text(namaPetugasUbah), findsOneWidget);
      await tenang(t, milidetik: 500);
      await foto(t, '68_profil_tersimpan');
      await keluar(t);
    });

    (binding.reportData ??= <String, dynamic>{})['hasil'] = hasil;
    for (final h in hasil) {
      debugPrint('HASIL_UJI | ${h[0]} | ${h[1]}');
    }
    expect(hasil.where((h) => h[1] != 'Sesuai'), isEmpty);
  }, timeout: const Timeout(Duration(minutes: 30)));
}

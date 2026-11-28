// Pemeriksaan tampilan tahap T6 revisi sidang di emulator: bintang isian wajib, tooltip "Wajib diisi",
// keterangan "* wajib diisi", dan tombol Reset pada form Masuk, Tambah dan Ubah Akun, Atur Ambang, serta
// Catat Tindak Lanjut. Form dipasang dengan klien API tiruan, sehingga uji ini tidak memerlukan server
// maupun kata sandi.
//
//   flutter drive --driver=test_driver/integration_test.dart --target=integration_test/tampilan_isian_test.dart \
//     -d emulator-5554
//
// Tangkapan layar disimpan di build/uji_emulator/t6_*.png.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:silakes_analyzer/api.dart';
import 'package:silakes_analyzer/halaman/admin.dart';
import 'package:silakes_analyzer/halaman/masuk.dart';
import 'package:silakes_analyzer/halaman/petugas.dart';
import 'package:silakes_analyzer/main.dart';
import 'package:silakes_analyzer/sesi.dart';
import 'package:silakes_analyzer/tema.dart';

class ApiTiruan extends ApiKlien {
  ApiTiruan() : super(alamat: 'http://uji.invalid');

  @override
  Future<Json> ambang() async => {'versi': 'S2-2026-11-06', 'ambang': 0.5};
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var permukaan = false;

  Future<void> foto(WidgetTester t, String nama) async {
    if (!permukaan) {
      await binding.convertFlutterSurfaceToImage();
      permukaan = true;
    }
    await t.pumpAndSettle();
    await binding.takeScreenshot('t6_$nama');
  }

  Future<void> pasang(WidgetTester t, Widget halaman) async {
    // Kunci unik: setiap form memulai state baru, sama seperti saat dibuka sebagai halaman baru di aplikasi.
    await t.pumpWidget(SesiScope(
        key: UniqueKey(), sesi: Sesi(api: ApiTiruan()), child: MaterialApp(theme: buatTema(), home: halaman)));
    await t.pumpAndSettle();
  }

  Finder reset() => find.ancestor(of: find.text('Reset'), matching: find.byWidgetPredicate((w) => w is TextButton));

  Future<void> keBawah(WidgetTester t) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    await t.ensureVisible(reset());
    await t.pumpAndSettle();
  }

  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets('tampilan isian wajib dan tombol Reset', (t) async {
    // Masuk
    await pasang(t, const HalamanMasuk());
    await foto(t, '01_masuk_awal');
    await t.tap(find.text('Masuk'));
    await t.pumpAndSettle();
    await t.tap(find.text('*').first);
    await t.pump(const Duration(milliseconds: 400));
    await foto(t, '02_masuk_galat_dan_tooltip');
    await t.pumpAndSettle(const Duration(seconds: 3));
    await t.enterText(find.byType(TextFormField).first, 'ahda');
    await keBawah(t);
    await foto(t, '03_masuk_reset_aktif');
    await t.tap(reset());
    await t.pumpAndSettle();
    await foto(t, '04_masuk_sesudah_reset');

    // Tambah akun
    await pasang(t, const FormPengguna());
    await foto(t, '05_tambah_akun');
    await keBawah(t);
    await foto(t, '06_tambah_akun_bawah');

    // Ubah akun yang isiannya sudah diubah
    await pasang(t, const FormPengguna(pengguna: {
      'id_pengguna': 5, 'nama': 'Itsna Jazilah, A.Md.Ak.', 'username': 'jazilah', 'peran': 'petugas',
      'akun_silakes': 'jazilah@labkesmas', 'ada_foto': false,
    }));
    await t.enterText(find.byType(TextFormField).at(0), 'Itsna Jazilah');
    await t.tap(find.text('Admin'));
    await keBawah(t);
    await foto(t, '07_ubah_akun_berubah');
    await t.tap(reset());
    await t.pumpAndSettle();
    await foto(t, '08_ubah_akun_sesudah_reset');

    // Atur ambang
    await pasang(t, const HalamanAmbang());
    t.widget<Slider>(find.byType(Slider)).onChanged!(0.62);
    await keBawah(t);
    await foto(t, '09_ambang_digeser');
    await t.tap(reset());
    await t.pumpAndSettle();
    await foto(t, '10_ambang_sesudah_reset');

    // Catat tindak lanjut
    await pasang(t, const HalamanTindakLanjut(detail: {
      'id_deteksi': 1, 'status_deteksi': 'perlu_ditinjau', 'peluang_anomali': 0.6978,
      'profil': {'kode_pasien': '98fe909937f86ee5', 'jenis_kelamin': 'P', 'umur': 78,
                 'id_surat_silakes': 23889, 'tanggal_periksa': '2026-10-09'},
    }));
    await foto(t, '11_tindak_lanjut');
    await t.tap(find.text('Verifikasi identitas dan spesimen'));
    await t.enterText(find.byType(TextField), 'Cocokkan label tabung dengan identitas pasien.');
    await keBawah(t);
    await foto(t, '12_tindak_lanjut_terisi');
  });
}

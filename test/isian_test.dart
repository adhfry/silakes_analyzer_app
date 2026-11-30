// Uji widget tahap T6 revisi sidang: bintang isian wajib, keterangan "* wajib diisi", dan tombol Reset
// pada setiap form yang memiliki tombol kirim (Masuk, Tambah/Ubah Akun, Atur Ambang, Catat Tindak Lanjut).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:silakes_analyzer/api.dart';
import 'package:silakes_analyzer/halaman/admin.dart';
import 'package:silakes_analyzer/halaman/masuk.dart';
import 'package:silakes_analyzer/halaman/petugas.dart';
import 'package:silakes_analyzer/main.dart';
import 'package:silakes_analyzer/sesi.dart';
import 'package:silakes_analyzer/tema.dart';
import 'package:silakes_analyzer/widget/isian.dart';

/// Klien API tiruan: ambang tersimpan 0,50 tanpa server.
class ApiTiruan extends ApiKlien {
  ApiTiruan() : super(alamat: 'http://uji.invalid');
  final dikirim = <double>[];

  @override
  Future<Json> ambang() async => {'versi': 'S2-uji', 'ambang': 0.5};

  @override
  Future<Json> ubahAmbang(double nilai) async {
    dikirim.add(nilai);
    return {'versi': 'S2-uji', 'ambang': nilai};
  }
}

Widget bungkus(Widget halaman, {Sesi? sesi}) =>
    SesiScope(sesi: sesi ?? Sesi(api: ApiTiruan()), child: MaterialApp(theme: buatTema(), home: halaman));

Finder tombolReset() => find.ancestor(of: find.text('Reset'), matching: find.byWidgetPredicate((w) => w is TextButton));

bool resetAktif(WidgetTester t) => t.widget<TextButton>(tombolReset()).onPressed != null;

Future<void> ketukReset(WidgetTester t) async {
  await t.ensureVisible(tombolReset());
  await t.pumpAndSettle();
  await t.tap(tombolReset());
  await t.pump();
}

Finder keteranganWajib() => find.text('* wajib diisi', findRichText: true);

/// Setiap isian teks pada form memiliki placeholder yang tidak kosong.
void semuaBerPlaceholder(WidgetTester t, int jumlah) {
  final isian = t.widgetList<TextField>(find.byType(TextField)).toList();
  expect(isian, hasLength(jumlah));
  for (final f in isian) {
    expect(f.decoration?.hintText?.trim(), isNotEmpty, reason: 'isian tanpa placeholder');
  }
}

void ukuranPonsel(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.625;
  addTearDown(t.view.reset);
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets('bintang wajib menampilkan tooltip saat diketuk dan dibacakan pembaca layar', (t) async {
    final semantik = t.ensureSemantics();
    await t.pumpWidget(MaterialApp(
      theme: buatTema(),
      home: const Scaffold(
        body: Padding(
          padding: EdgeInsets.all(24),
          child: Column(children: [
            IsianBerlabel('Nama', wajib: true, child: TextField()),
            IsianBerlabel('Catatan', child: TextField()),
          ]),
        ),
      ),
    ));
    expect(find.text('*'), findsOneWidget);                  // isian opsional tidak berbintang
    expect(find.bySemanticsLabel('Nama, wajib diisi'), findsOneWidget);
    // bintang dapat diketuk (tidak tertutup area ketik), begitu pula teks labelnya
    await t.tap(find.text('*'));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('Wajib diisi'), findsOneWidget);
    await t.pumpAndSettle(const Duration(seconds: 3));
    expect(find.text('Wajib diisi'), findsNothing);
    await t.tap(find.text('Nama'));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('Wajib diisi'), findsOneWidget);
    // sasaran ketuk baris label paling sedikit 32 dp, tidak hanya setinggi bintang
    expect(t.getSize(find.byType(Tooltip)).height, greaterThanOrEqualTo(32));
    semantik.dispose();
  });

  testWidgets('bintang merah dan keterangan memakai token galat', (t) async {
    await t.pumpWidget(MaterialApp(home: Scaffold(body: BarisReset(onReset: null, keteranganReset: 'uji'))));
    final rich = t.widget<RichText>(find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText() == '* wajib diisi'));
    TextSpan? bintang;
    rich.text.visitChildren((s) {
      if (s is TextSpan && s.text == '*') bintang = s;
      return bintang == null;
    });
    expect(bintang!.style!.color, Warna.galatTeks);
    expect(LabelIsian('x', wajib: true).gaya.color, Warna.body);
  });

  testWidgets('Masuk: Reset mengosongkan isian dan pesan galat validasi', (t) async {
    ukuranPonsel(t);
    await t.pumpWidget(bungkus(const HalamanMasuk()));
    semuaBerPlaceholder(t, 2);
    // Semua isian Masuk wajib, sehingga tanpa bintang dan tanpa keterangan wajib (aturan penulis 30 Nov 2026).
    expect(keteranganWajib(), findsNothing);
    expect(find.text('*'), findsNothing);
    expect(resetAktif(t), isFalse);

    await t.tap(find.text('Masuk'));
    await t.pump();
    expect(find.text('Username wajib diisi.'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).first, 'ahda');
    await t.pump();
    expect(find.text('Kata sandi wajib diisi.'), findsOneWidget);
    expect(resetAktif(t), isTrue);

    await ketukReset(t);
    expect(find.text('ahda'), findsNothing);
    expect(find.text('Kata sandi wajib diisi.'), findsNothing);
    expect(resetAktif(t), isFalse);
  });

  testWidgets('Tambah Akun: bintang hanya pada isian wajib, Reset mengosongkan', (t) async {
    ukuranPonsel(t);
    await t.pumpWidget(bungkus(const FormPengguna()));
    semuaBerPlaceholder(t, 4);
    // Nama, Username, Email, dan Peran wajib; username pegawai SiLAKES opsional. Admin tidak mengisi kata sandi.
    expect(find.text('*'), findsNWidgets(4));
    expect(find.textContaining('Kata sandi'), findsNothing);
    expect(keteranganWajib(), findsOneWidget);
    await t.enterText(find.byType(TextFormField).at(0), 'Siti');
    await t.pump();
    await ketukReset(t);
    expect(find.text('Siti'), findsNothing);
    expect(resetAktif(t), isFalse);
  });

  testWidgets('Ubah Akun: Reset mengembalikan isian dan peran ke data tersimpan', (t) async {
    ukuranPonsel(t);
    final akun = {
      'id_pengguna': 5, 'nama': 'Siti Aminah', 'username': 'siti', 'peran': 'petugas',
      'akun_silakes': null, 'ada_foto': false,
    };
    await t.pumpWidget(bungkus(FormPengguna(pengguna: akun)));
    semuaBerPlaceholder(t, 4);
    expect(resetAktif(t), isFalse);
    // tidak ada isian kata sandi; email tetap wajib
    expect(find.text('*'), findsNWidgets(4));
    expect(find.textContaining('Kata sandi'), findsNothing);
    await t.enterText(find.byType(TextFormField).at(0), 'Siti Baru');
    await t.tap(find.text('Admin'));
    await t.pump();
    expect(resetAktif(t), isTrue);

    await ketukReset(t);
    expect(find.text('Siti Aminah'), findsOneWidget);
    expect(find.text('Siti Baru'), findsNothing);
    expect(t.widget<SegmentedButton<String>>(find.byType(SegmentedButton<String>)).selected, {'petugas'});
    expect(resetAktif(t), isFalse);
  });

  testWidgets('Atur Ambang: Reset mengembalikan slider ke ambang tersimpan', (t) async {
    ukuranPonsel(t);
    final api = ApiTiruan();
    await t.pumpWidget(bungkus(const HalamanAmbang(), sesi: Sesi(api: api)));
    await t.pumpAndSettle();
    Slider slider() => t.widget<Slider>(find.byType(Slider));
    FilledButton simpan() => t.widget<FilledButton>(find.ancestor(
        of: find.text('Simpan Ambang'), matching: find.byWidgetPredicate((w) => w is FilledButton)));
    expect(slider().value, 0.5);
    expect(resetAktif(t), isFalse);
    expect(simpan().onPressed, isNull);

    slider().onChanged!(0.73);
    await t.pump();
    expect(slider().value, 0.73);
    expect(resetAktif(t), isTrue);
    expect(simpan().onPressed, isNotNull);

    await ketukReset(t);
    expect(slider().value, 0.5);
    expect(resetAktif(t), isFalse);

    // geseran yang tetap 0,50 pada dua desimal tidak dihitung sebagai perubahan
    slider().onChanged!(0.504);
    await t.pump();
    expect(resetAktif(t), isFalse);
    expect(simpan().onPressed, isNull);
    expect(api.dikirim, isEmpty);
  });

  testWidgets('Catat Tindak Lanjut: keputusan wajib, Reset mengosongkan keputusan dan catatan', (t) async {
    ukuranPonsel(t);
    final detail = {
      'id_deteksi': 1, 'status_deteksi': 'perlu_ditinjau', 'peluang_anomali': 0.7,
      'profil': {'kode_pasien': '98fe909937f86ee5', 'jenis_kelamin': 'P', 'umur': 78,
                 'id_surat_silakes': 23889, 'tanggal_periksa': '2026-10-09'},
    };
    await t.pumpWidget(bungkus(HalamanTindakLanjut(detail: detail)));
    semuaBerPlaceholder(t, 1);
    expect(find.text('*'), findsOneWidget);
    expect(keteranganWajib(), findsOneWidget);
    expect(resetAktif(t), isFalse);
    await t.tap(find.text('Hasil sesuai'));
    await t.enterText(find.byType(TextField), 'Sudah dicek ulang.');
    await t.pump();
    expect(resetAktif(t), isTrue);

    await ketukReset(t);
    expect(find.text('Sudah dicek ulang.'), findsNothing);
    final radio = t.widget<RadioGroup<String>>(find.byType(RadioGroup<String>));
    expect(radio.groupValue, isNull);
    expect(resetAktif(t), isFalse);
  });
  testWidgets('isian bertingkat: label, kotak, dan penghitung karakter digulir utuh ke atas papan ketik', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: buatTema(),
      home: Scaffold(
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const SizedBox(height: 560),
          IsianBerlabel('Pesan',
              wajib: true,
              child: TextFormField(minLines: 4, maxLines: 8, maxLength: 2000)),
          const SizedBox(height: 300),
        ]),
      ),
    ));
    await t.tap(find.byType(TextFormField));
    await t.pump();
    // papan ketik 336 dp muncul (883 px pada emulator Pixel)
    t.view.viewInsets = const FakeViewPadding(bottom: 883);
    await t.pumpAndSettle();
    final batas = t.view.physicalSize.height / t.view.devicePixelRatio - 883 / t.view.devicePixelRatio;
    expect(t.getBottomLeft(find.text('0/2000')).dy, lessThanOrEqualTo(batas));
    expect(t.getTopLeft(find.text('Pesan')).dy, greaterThanOrEqualTo(0));
  });
}

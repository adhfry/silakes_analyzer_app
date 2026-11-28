// Uji widget tahap T11 revisi sidang: dashboard analitik (filter periode, filter lanjutan, meteran pola dan tindak
// lanjut yang dapat diketuk, tren, riwayat berhalaman, dan unduh laporan PDF). Layanan diganti klien tiruan;
// tests/test_dashboard.py menguji angka layanannya terhadap kueri SQL langsung.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:silakes_analyzer/api.dart';
import 'package:silakes_analyzer/halaman/dashboard.dart';
import 'package:silakes_analyzer/main.dart';
import 'package:silakes_analyzer/sesi.dart';
import 'package:silakes_analyzer/tema.dart';

Json kejadian(int i, {String? nama, String? keputusan}) => {
      'id_deteksi': i, 'tanggal_periksa': '2026-11-0${(i % 9) + 1}', 'waktu_deteksi': '2026-11-10T08:00:00',
      'id_surat_silakes': 5000 + i, 'nama_pasien': nama, 'kode_pasien': 'abcdef0123456789', 'jenis_kelamin': 'P',
      'umur': 40, 'status_deteksi': 'perlu_ditinjau', 'pola': i.isEven ? 'pengenceran' : 'tertukar', 'peluang': 0.71,
      'keputusan': keputusan, 'dicatat_pada': keputusan == null ? null : '2026-11-10T09:30:00',
      'petugas': keputusan == null ? null : {'id_pengguna': 2, 'nama': 'Petugas Uji'},
    };

class ApiDasborTiruan extends ApiKlien {
  ApiDasborTiruan({this.diperiksa = 120, this.total = 25})
      : super(alamat: 'http://uji.invalid', token: 'jwt');
  final int diperiksa;
  final int total;
  final permintaan = <Map<String, String>>[];
  final halamanDiminta = <int>[];
  final unduhan = <Map<String, String>>[];

  @override
  Future<Json> dashboard(Map<String, String> filter, {int halaman = 1}) async {
    permintaan.add(filter);
    halamanDiminta.add(halaman);
    final satuan = filter['satuan'] ?? 'hari';
    final mulai = halaman == 1 ? 0 : 20;
    final jumlah = (total - mulai).clamp(0, 20);
    return {
      'filter': {'dari': filter['dari'] ?? '2026-10-11', 'sampai': filter['sampai'] ?? '2026-11-09', 'satuan': satuan},
      'rentang_data': ['2026-10-02', '2026-11-09'],
      'ringkasan': {
        'diperiksa': diperiksa, 'kejadian': total, 'perlu_ditinjau': total, 'tidak_ada_indikasi': 0,
        'per_pola': {'tertukar': 9, 'pengenceran': 16}, 'sudah_ditindaklanjuti': 5, 'belum_ditindaklanjuti': 20,
        'per_keputusan': {'hasil_sesuai': 2, 'verifikasi_identitas_spesimen': 2, 'pemeriksaan_ulang': 1, 'belum': 20},
      },
      'tren': [
        for (var i = 1; i <= 5; i++)
          {'mulai': '2026-11-0$i', 'selesai': '2026-11-0$i', 'label': '$i Nov', 'diperiksa': 10 + i, 'kejadian': i,
           'tertukar': 0, 'pengenceran': i},
      ],
      'riwayat': {
        'data': [
          for (var i = mulai; i < mulai + jumlah; i++)
            kejadian(i, nama: i == 1 ? null : 'Pasien $i', keputusan: i == 0 ? 'pemeriksaan_ulang' : null),
        ],
        'halaman': halaman, 'per_halaman': 20, 'total': total, 'total_halaman': (total / 20).ceil().clamp(1, 99),
      },
      'pilihan': {
        'petugas': [{'id_pengguna': 2, 'nama': 'Petugas Uji'}, {'id_pengguna': 7, 'nama': 'Petugas Kedua'}],
      },
    };
  }

  @override
  Future<({List<int> isi, String nama})> unduhLaporan(Map<String, String> filter) async {
    unduhan.add(filter);
    return (isi: <int>[37, 80, 68, 70], nama: 'laporan_deteksi_20261011_20261109.pdf');
  }
}

void ukuranPonsel(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.625;
  addTearDown(t.view.reset);
}

Future<void> pasang(WidgetTester t, ApiDasborTiruan api, {Future<void> Function(List<int>, String)? bagikan}) async {
  final sesi = Sesi(api: api)..pengguna = {'id_pengguna': 2, 'nama': 'Petugas Uji', 'username': 'petugas', 'peran': 'petugas'};
  await t.pumpWidget(SesiScope(
      key: UniqueKey(),
      sesi: sesi,
      child: MaterialApp(theme: buatTema(), home: HalamanDashboard(bagikan: bagikan ?? (isi, nama) async {}))));
  await t.pumpAndSettle();
}

Future<void> ketuk(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('menampilkan angka utama, pola, tindak lanjut, tren, dan riwayat dari layanan', (t) async {
    ukuranPonsel(t);
    final api = ApiDasborTiruan();
    await pasang(t, api);
    // filter bawaan: 30 hari (tanggal ditentukan layanan) dan status perlu ditinjau
    expect(api.permintaan.single, {'status': 'perlu_ditinjau'});
    expect(find.text('25'), findsWidgets);
    expect(find.text('dari 120 profil diperiksa (20,8%)'), findsOneWidget);
    expect(find.text('Status: Perlu ditinjau'), findsOneWidget);
    // meteran pola ada di atas; lencana pola juga muncul di riwayat
    expect(find.text('Indikasi WBIT'), findsWidgets);
    expect(find.text('Indikasi pengenceran'), findsWidgets);
    expect(find.text('Belum ditindaklanjuti'), findsWidgets);
    expect(find.text('Profil perlu ditinjau per hari'), findsOneWidget);
    await t.ensureVisible(find.text('Pasien 0'));
    expect(find.text('Pemeriksaan ulang · Petugas Uji · 10 Nov 2026, 09.30'), findsOneWidget);
    expect(find.text('Pasien ABCD-EF'), findsOneWidget);              // nama kosong tidak dikarang: kode pasien
    expect(find.textContaining('belum dibaca dari SiLAKES'), findsOneWidget);
    expect(find.text('Menampilkan 20 dari 25 kejadian'), findsOneWidget);
  });

  testWidgets('mengetuk meteran pola atau keputusan menyaring dashboard, ketuk lagi untuk melepas', (t) async {
    ukuranPonsel(t);
    final api = ApiDasborTiruan();
    await pasang(t, api);
    await ketuk(t, find.text('Indikasi WBIT').first);
    expect(api.permintaan.last['pola'], 'tertukar');
    expect(find.byTooltip('Hapus filter pola'), findsOneWidget);
    // ketuk meteran yang sama (cip filter di atas juga berlabel Indikasi WBIT)
    await ketuk(t, find.text('Pola menyerupai sampel tertukar (wrong blood in tube)'));
    expect(api.permintaan.last.containsKey('pola'), isFalse);
    await ketuk(t, find.text('Belum ditindaklanjuti').first);
    expect(api.permintaan.last['keputusan'], 'belum');
    await ketuk(t, find.byTooltip('Hapus filter keputusan'));
    expect(api.permintaan.last.containsKey('keputusan'), isFalse);
  });

  testWidgets('periode 7 dan 90 hari dihitung mundur dari tanggal pemeriksaan terbaru; Semua data memakai seluruh rentang',
      (t) async {
    ukuranPonsel(t);
    final api = ApiDasborTiruan();
    await pasang(t, api);
    await ketuk(t, find.text('7 hari'));
    expect(api.permintaan.last['dari'], '2026-11-03');
    expect(api.permintaan.last['sampai'], '2026-11-09');
    await ketuk(t, find.text('90 hari'));
    expect(api.permintaan.last['dari'], '2026-08-12');
    await ketuk(t, find.text('Semua data'));
    expect((api.permintaan.last['dari'], api.permintaan.last['sampai']), ('2026-10-02', '2026-11-09'));
  });

  testWidgets('filter lanjutan diterapkan sekaligus dan dapat direset', (t) async {
    ukuranPonsel(t);
    final api = ApiDasborTiruan();
    await pasang(t, api);
    await ketuk(t, find.text('Filter'));
    expect(find.text('Filter dashboard'), findsOneWidget);
    final sebelum = api.permintaan.length;
    await ketuk(t, find.text('Petugas Kedua'));
    await ketuk(t, find.text('Semua status'));
    expect(api.permintaan.length, sebelum);                    // belum dimuat sebelum Terapkan
    await ketuk(t, find.text('Terapkan'));
    expect(api.permintaan.last, {'petugas': '7'});
    expect(find.text('Filter (2)'), findsOneWidget);           // petugas dan status bukan bawaan
    await ketuk(t, find.text('Filter (2)'));
    await ketuk(t, find.text('Reset filter'));
    await ketuk(t, find.text('Terapkan'));
    expect(api.permintaan.last, {'status': 'perlu_ditinjau'});
  });

  testWidgets('satuan tren, tabel tren, dan riwayat berikutnya', (t) async {
    ukuranPonsel(t);
    final api = ApiDasborTiruan();
    await pasang(t, api);
    await ketuk(t, find.text('Mingguan'));
    expect(api.permintaan.last['satuan'], 'minggu');
    await ketuk(t, find.text('Lihat sebagai tabel'));
    expect(find.text('Periode'), findsOneWidget);
    expect(find.text('3 Nov'), findsWidgets);
    await ketuk(t, find.text('Muat 5 berikutnya'));
    expect(api.halamanDiminta.last, 2);
    expect(find.text('Menampilkan 25 dari 25 kejadian'), findsOneWidget);
    expect(find.textContaining('berikutnya'), findsNothing);
  });

  testWidgets('unduh PDF memakai filter yang sama lalu membuka dialog bagikan', (t) async {
    ukuranPonsel(t);
    final api = ApiDasborTiruan();
    final dibagikan = <String>[];
    await pasang(t, api, bagikan: (isi, nama) async => dibagikan.add(nama));
    await ketuk(t, find.text('Indikasi pengenceran').first);
    await ketuk(t, find.text('Unduh PDF'));
    expect(api.unduhan.single, {'status': 'perlu_ditinjau', 'pola': 'pengenceran'});
    expect(dibagikan.single, 'laporan_deteksi_20261011_20261109.pdf');
    expect(find.text('Laporan laporan_deteksi_20261011_20261109.pdf siap dibagikan atau disimpan.'), findsOneWidget);
  });

  testWidgets('periode tanpa profil menjelaskan penyebab dan menawarkan semua data; unduh nonaktif bila kosong',
      (t) async {
    ukuranPonsel(t);
    final api = ApiDasborTiruan(diperiksa: 0, total: 0);
    await pasang(t, api);
    expect(find.text('Belum ada profil pada periode ini'), findsOneWidget);
    expect(t.widget<FilledButton>(find.ancestor(of: find.text('Unduh PDF'), matching: find.byWidgetPredicate((w) => w is FilledButton))).onPressed,
        isNull);
    await ketuk(t, find.text('Tampilkan semua data'));
    expect((api.permintaan.last['dari'], api.permintaan.last['sampai']), ('2026-10-02', '2026-11-09'));
  });
}

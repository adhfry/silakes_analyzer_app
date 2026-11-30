// Uji widget fitur 30 Nov 2026: issue pegawai di halaman Layanan Pelanggan (cari, reset, kategori, komentar,
// balasan, hapus) serta pemberitahuan dan pesan admin beserta balasan petugas.
// Layanan diganti klien tiruan; tests/test_komunikasi.py menguji layanannya.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:silakes_analyzer/api.dart';
import 'package:silakes_analyzer/halaman/issue.dart';
import 'package:silakes_analyzer/halaman/pesan_admin.dart';
import 'package:silakes_analyzer/halaman/tiket.dart';
import 'package:silakes_analyzer/main.dart';
import 'package:silakes_analyzer/push.dart';
import 'package:silakes_analyzer/realtime.dart';
import 'package:silakes_analyzer/sesi.dart';
import 'package:silakes_analyzer/tema.dart';

final petugas = {'id_pengguna': 2, 'nama': 'Petugas Uji', 'username': 'petugas', 'peran': 'petugas'};
final admin = {'id_pengguna': 1, 'nama': 'Admin Uji', 'username': 'admin', 'peran': 'admin'};
final rina = {'id_pengguna': 5, 'nama': 'Rina Pegawai', 'peran': 'petugas'};

Json issueUji(int id, String judul, String kategori, {bool saya = false}) => {
      'id_tiket': id, 'judul': judul, 'kategori': kategori, 'status': 'diproses',
      'dibuat_pada': '2026-11-28T08:00:00', 'pembuat': saya ? petugas : rina, 'milik_saya': saya,
      'isi': 'Isi issue $judul.', 'jumlah_komentar': 0,
    };

class ApiKomunikasiTiruan extends ApiKlien {
  ApiKomunikasiTiruan() : super(alamat: 'http://uji.invalid', token: 'jwt');
  final dicari = <(String, String)>[];
  final komentarTerkirim = <(String, int?)>[];
  final komentarDihapus = <int>[];
  final balasanTerkirim = <(int, String, int?)>[];
  final pesanTerkirim = <(String, String, String, int?)>[];
  final balasanDiubah = <(int, String)>[];
  final balasanDihapus = <int>[];
  final semua = [
    issueUji(1, 'Grafik tren lambat dimuat', 'kritik'),
    issueUji(2, 'Saringan tanggal pemeriksaan', 'saran'),
  ];
  List<Json> komentar = [
    {
      'id_komentar': 10, 'id_induk': null, 'isi': 'Saya juga mengalaminya.', 'dihapus': false,
      'dibuat_pada': '2026-11-28T09:00:00', 'pengirim': rina, 'milik_saya': false, 'dapat_dihapus': false,
      'balasan': [
        {
          'id_komentar': 11, 'id_induk': 10, 'isi': 'Di ponsel apa?', 'dihapus': false,
          'dibuat_pada': '2026-11-28T09:05:00', 'pengirim': petugas, 'milik_saya': true, 'dapat_dihapus': true,
        },
      ],
    },
  ];
  List<Json> balasan = [];
  bool dibaca = false;

  @override
  Future<Json> daftarIssue({String cari = '', String kategori = '', int halaman = 1}) async {
    dicari.add((cari, kategori));
    final data = semua
        .where((i) => kategori.isEmpty || i['kategori'] == kategori)
        .where((i) => cari.isEmpty || (i['judul'] as String).toLowerCase().contains(cari.toLowerCase()))
        .toList();
    return {
      'data': data, 'halaman': 1, 'total': data.length, 'total_halaman': 1,
      'jumlah_kategori': {'semua': 2, 'saran': 1, 'kritik': 1, 'bug': 0, 'lainnya': 0},
    };
  }

  @override
  Future<Json> issue(int id) async => {
        'issue': {...semua.firstWhere((i) => i['id_tiket'] == id), 'jumlah_komentar': 2},
        'komentar': komentar,
      };

  @override
  Future<Json> kirimKomentar(int id, String isi, {int? idInduk}) async {
    komentarTerkirim.add((isi, idInduk));
    return {'id_komentar': 20};
  }

  @override
  Future<Json> hapusKomentar(int id, int idKomentar) async {
    komentarDihapus.add(idKomentar);
    return {'pesan': 'Komentar dihapus.'};
  }

  @override
  Future<Json> daftarTiket({String status = '', int halaman = 1}) async => {
        'data': <Json>[], 'halaman': 1, 'total': 0, 'total_halaman': 1,
        'jumlah_status': {'semua': 0, 'baru': 0, 'diproses': 0, 'selesai': 0},
      };

  Json pesanUji() => {
        'id_pesan_admin': 3, 'jenis': 'pemberitahuan', 'judul': 'Hasil rapat pemeriksaan',
        'isi': 'Untuk pemeriksaan harap dilakukan secara teliti berdasarkan rapat.',
        'dibuat_pada': '2026-11-30T07:00:00', 'pengirim': admin, 'dibaca': dibaca,
        'jumlah_balasan': balasan.length, 'jumlah_penerima': 2,
      };

  @override
  Future<Json> daftarPesanAdmin() async => {'data': [pesanUji()], 'belum_dibaca': dibaca ? 0 : 1};

  @override
  Future<Json> pesanAdmin(int id, {int? petugas}) async {
    dibaca = true;
    return {'pesan': pesanUji(), 'balasan': balasan};
  }

  @override
  Future<Json> balasPesanAdmin(int id, String isi, {int? idPetugas}) async {
    balasanTerkirim.add((id, isi, idPetugas));
    balasan = [
      ...balasan,
      {'id_balasan': balasan.length + 1, 'isi': isi, 'dikirim_pada': '2026-11-30T08:00:00', 'milik_saya': true,
       'pengirim': petugas, 'diubah': false, 'dihapus': false, 'dapat_diubah': true},
    ];
    return {'id_balasan': balasan.length};
  }

  @override
  Future<Json> ubahBalasanPesanAdmin(int id, int idBalasan, String isi) async {
    balasanDiubah.add((idBalasan, isi));
    balasan = [for (final b in balasan) b['id_balasan'] == idBalasan ? {...b, 'isi': isi, 'diubah': true} : b];
    return {'id_balasan': idBalasan};
  }

  @override
  Future<Json> hapusBalasanPesanAdmin(int id, int idBalasan) async {
    balasanDihapus.add(idBalasan);
    balasan = [
      for (final b in balasan)
        b['id_balasan'] == idBalasan ? {...b, 'isi': '', 'dihapus': true, 'dapat_diubah': false} : b,
    ];
    return {'pesan': 'Balasan dihapus.'};
  }

  @override
  Future<Json> daftarPengguna({String peran = '', String cari = '', int halaman = 1, int perHalaman = 10}) async => {
        'data': [
          {'id_pengguna': 2, 'nama': 'Petugas Uji', 'username': 'petugas', 'peran': 'petugas', 'status_aktif': true,
           'menunggu_aktivasi': false},
          {'id_pengguna': 6, 'nama': 'Belum Aktif', 'username': 'baru', 'peran': 'petugas', 'status_aktif': true,
           'menunggu_aktivasi': true},
        ],
        'halaman': 1, 'total': 2, 'total_halaman': 1,
      };

  @override
  Future<Json> kirimPesanAdmin(String jenis, String judul, String isi, {int? idPenerima}) async {
    pesanTerkirim.add((jenis, judul, isi, idPenerima));
    return {'pesan': jenis == 'pemberitahuan' ? 'Pemberitahuan terkirim ke 2 petugas.' : 'Pesan terkirim.'};
  }
}

void ukuranPonsel(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.625;
  addTearDown(t.view.reset);
}

Future<void> pasang(WidgetTester t, ApiKomunikasiTiruan api, Widget halaman, {Json? pengguna}) async {
  final sesi = Sesi(api: api, realtime: Realtime.nonaktif(), push: PushNonaktif())..pengguna = pengguna ?? petugas;
  await t.pumpWidget(SesiScope(
      key: UniqueKey(), sesi: sesi, child: MaterialApp(theme: buatTema(), home: Scaffold(body: halaman))));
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

  testWidgets('petugas melihat issue pegawai lebih dulu; cari, kategori, dan Reset', (t) async {
    ukuranPonsel(t);
    final api = ApiKomunikasiTiruan();
    await pasang(t, api, const HalamanDaftarTiket());
    expect(find.text('Grafik tren lambat dimuat'), findsOneWidget);
    expect(find.text('Rina Pegawai · 28 Nov 2026, 08.00'), findsNWidgets(2));
    final reset = find.widgetWithText(TextButton, 'Reset');
    expect(t.widget<TextButton>(reset).onPressed, isNull);           // belum ada saringan
    await t.enterText(find.byType(TextField).first, 'grafik');
    await ketuk(t, find.widgetWithText(FilledButton, 'Cari'));
    expect(api.dicari.last, ('grafik', ''));
    expect(find.text('Saringan tanggal pemeriksaan'), findsNothing);
    expect(find.text('1 issue untuk "grafik"'), findsOneWidget);
    await ketuk(t, find.text('Saran (1)', findRichText: true));
    expect(find.text('Tidak ada issue yang cocok'), findsOneWidget);
    await ketuk(t, reset);
    expect(api.dicari.last, ('', ''));
    expect(find.text('Saringan tanggal pemeriksaan'), findsOneWidget);
    expect(t.widget<TextField>(find.byType(TextField).first).controller!.text, isEmpty);
    // tab Tiket Saya tetap berisi tombol Buat Tiket
    await ketuk(t, find.text('Tiket Saya'));
    expect(find.text('Buat Tiket'), findsOneWidget);
  });

  testWidgets('komentar issue: kirim, balas komentar orang lain dan sendiri, hapus komentar sendiri', (t) async {
    ukuranPonsel(t);
    final api = ApiKomunikasiTiruan();
    await pasang(t, api, const HalamanIssue(idTiket: 1));
    expect(find.text('Saya juga mengalaminya.'), findsOneWidget);
    expect(find.text('Di ponsel apa?'), findsOneWidget);
    // hanya komentar sendiri yang memiliki tombol Hapus
    expect(find.text('Hapus'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Terjadi juga di Puskesmas kami.');
    await t.pump();
    await ketuk(t, find.byTooltip('Kirim komentar'));
    expect(api.komentarTerkirim.last, ('Terjadi juga di Puskesmas kami.', null));
    // balas komentar Rina
    await ketuk(t, find.text('Balas').first);
    expect(find.text('Membalas Rina Pegawai'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Android 14.');
    await t.pump();
    await ketuk(t, find.byTooltip('Kirim balasan'));
    expect(api.komentarTerkirim.last, ('Android 14.', 10));
    expect(find.text('Membalas Rina Pegawai'), findsNothing);
    // balas komentar sendiri: tetap masuk ke komentar utama
    await ketuk(t, find.text('Balas').last);
    expect(find.text('Membalas komentar Anda'), findsOneWidget);
    await ketuk(t, find.byTooltip('Batal membalas'));
    expect(find.text('Membalas komentar Anda'), findsNothing);
    // hapus komentar sendiri lewat dialog konfirmasi
    await ketuk(t, find.text('Hapus'));
    expect(find.text('Hapus komentar ini?'), findsOneWidget);
    await ketuk(t, find.widgetWithText(TextButton, 'Hapus').last);
    expect(api.komentarDihapus, [11]);
  });

  testWidgets('petugas membaca pemberitahuan admin lalu membalasnya', (t) async {
    ukuranPonsel(t);
    final api = ApiKomunikasiTiruan();
    await pasang(t, api, const HalamanPesanAdmin());
    expect(find.text('Hasil rapat pemeriksaan'), findsOneWidget);
    expect(find.text('Baru'), findsOneWidget);
    expect(find.text('Kirim Pesan'), findsNothing);                    // petugas tidak mengirim pesan admin
    await ketuk(t, find.text('Hasil rapat pemeriksaan'));
    expect(find.text('Belum ada balasan. Tulis balasan untuk admin di bawah.'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Baik, dimengerti.');
    await t.pump();
    await ketuk(t, find.byTooltip('Kirim balasan'));
    expect(api.balasanTerkirim.single, (3, 'Baik, dimengerti.', null));
    expect(find.text('Baik, dimengerti.'), findsOneWidget);
    await ketuk(t, find.byTooltip('Kembali'));
    await t.pumpAndSettle();
    expect(find.text('Baru'), findsNothing);                            // sudah dibaca
    expect(find.text('1 balasan'), findsOneWidget);
  });

  testWidgets('admin mengirim pemberitahuan ke semua petugas dan pesan ke satu petugas', (t) async {
    ukuranPonsel(t);
    final api = ApiKomunikasiTiruan();
    await pasang(t, api, const FormPesanAdmin(), pengguna: admin);
    // semua isian wajib, sehingga tanpa bintang dan keterangan wajib
    expect(find.text('*'), findsNothing);
    await ketuk(t, find.text('Kirim ke Semua Petugas'));
    expect(find.text('Judul wajib diisi.'), findsOneWidget);
    expect(api.pesanTerkirim, isEmpty);
    await t.enterText(find.byType(TextFormField).at(0), 'Hasil rapat');
    await t.enterText(find.byType(TextFormField).at(1), 'Pemeriksaan harap dilakukan secara teliti.');
    await ketuk(t, find.text('Kirim ke Semua Petugas'));
    expect(api.pesanTerkirim.single, ('pemberitahuan', 'Hasil rapat', 'Pemeriksaan harap dilakukan secara teliti.', null));

    await pasang(t, api, const FormPesanAdmin(), pengguna: admin);
    await ketuk(t, find.text('Satu petugas'));
    await t.enterText(find.byType(TextFormField).at(0), 'Teguran');
    await t.enterText(find.byType(TextFormField).at(1), 'Mohon lengkapi catatan tindak lanjut.');
    await ketuk(t, find.widgetWithText(FilledButton, 'Kirim Pesan'));
    expect(find.text('Pilih petugas penerima pesan.'), findsOneWidget);
    await ketuk(t, find.byType(DropdownButtonFormField<int>));
    expect(find.text('Belum Aktif (@baru)'), findsNothing);             // akun belum aktivasi tidak dapat dipilih
    await ketuk(t, find.text('Petugas Uji (@petugas)').last);
    await ketuk(t, find.widgetWithText(FilledButton, 'Kirim Pesan'));
    expect(api.pesanTerkirim.last, ('pesan', 'Teguran', 'Mohon lengkapi catatan tindak lanjut.', 2));
  });
  testWidgets('admin menghubungi petugas dari Kelola Akun: penerima langsung terpilih', (t) async {
    ukuranPonsel(t);
    final api = ApiKomunikasiTiruan();
    // petugas di luar 50 akun pertama tetap tersedia sebagai pilihan
    final jauh = {'id_pengguna': 77, 'nama': 'Dewi Analis', 'username': 'dewi', 'peran': 'petugas',
                  'status_aktif': true, 'menunggu_aktivasi': false};
    await pasang(t, api, FormPesanAdmin(penerima: jauh), pengguna: admin);
    expect(find.text('Dewi Analis (@dewi)'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).at(0), 'Teguran');
    await t.enterText(find.byType(TextFormField).at(1), 'Mohon periksa ulang hasil yang ditinjau.');
    await ketuk(t, find.widgetWithText(FilledButton, 'Kirim Pesan'));
    expect(api.pesanTerkirim.single.$4, 77);
  });
  testWidgets('balasan sendiri dapat diubah dan dihapus dengan tekan lama', (t) async {
    ukuranPonsel(t);
    final api = ApiKomunikasiTiruan()
      ..balasan = [
        {'id_balasan': 1, 'isi': 'Baik.', 'dikirim_pada': '2026-11-30T08:00:00', 'milik_saya': true,
         'pengirim': petugas, 'diubah': false, 'dihapus': false, 'dapat_diubah': true},
        {'id_balasan': 2, 'isi': 'Terima kasih.', 'dikirim_pada': '2026-11-30T08:10:00', 'milik_saya': false,
         'pengirim': admin, 'diubah': false, 'dihapus': false, 'dapat_diubah': false},
      ];
    await pasang(t, api, const HalamanRincianPesanAdmin(idPesan: 3));
    expect(find.text('Tekan lama balasan Anda untuk mengubah atau menghapusnya.'), findsOneWidget);
    // balasan admin tidak dapat diubah petugas
    await t.longPress(find.text('Terima kasih.'));
    await t.pumpAndSettle();
    expect(find.text('Ubah balasan'), findsNothing);
    await t.longPress(find.text('Baik.'));
    await t.pumpAndSettle();
    await ketuk(t, find.text('Ubah balasan'));
    expect(find.text('Mengubah balasan'), findsOneWidget);
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, 'Baik.');
    await t.enterText(find.byType(TextField), 'Baik, segera kami laksanakan.');
    await t.pump();
    await ketuk(t, find.byTooltip('Simpan perubahan'));
    expect(api.balasanDiubah.single, (1, 'Baik, segera kami laksanakan.'));
    expect(find.text('Baik, segera kami laksanakan.'), findsOneWidget);
    expect(find.textContaining('diubah'), findsWidgets);
    expect(find.text('Mengubah balasan'), findsNothing);
    // hapus lewat dialog konfirmasi
    await t.longPress(find.text('Baik, segera kami laksanakan.'));
    await t.pumpAndSettle();
    await ketuk(t, find.text('Hapus balasan'));
    expect(find.text('Hapus balasan ini?'), findsOneWidget);
    await ketuk(t, find.widgetWithText(TextButton, 'Hapus'));
    expect(api.balasanDihapus.single, 1);
    expect(find.text('Balasan dihapus'), findsOneWidget);
    expect(find.text('Tekan lama balasan Anda untuk mengubah atau menghapusnya.'), findsNothing);
  });
}

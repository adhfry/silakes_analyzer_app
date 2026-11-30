// Uji widget tahap T12 revisi sidang: tiket layanan pelanggan (daftar, form, obrolan dua arah, ubah dan tarik pesan,
// status dilihat, status tiket), lonceng notifikasi, peristiwa realtime, dan token FCM saat keluar.
// Layanan diganti klien tiruan; tests/test_tiket.py menguji layanannya, termasuk WebSocket sungguhan.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:silakes_analyzer/api.dart';
import 'package:silakes_analyzer/halaman/notifikasi.dart';
import 'package:silakes_analyzer/halaman/tiket.dart';
import 'package:silakes_analyzer/main.dart';
import 'package:silakes_analyzer/push.dart';
import 'package:silakes_analyzer/realtime.dart';
import 'package:silakes_analyzer/sesi.dart';
import 'package:silakes_analyzer/tema.dart';

final petugas = {'id_pengguna': 2, 'nama': 'Petugas Uji', 'username': 'petugas', 'peran': 'petugas'};
final admin = {'id_pengguna': 1, 'nama': 'Admin Uji', 'username': 'admin', 'peran': 'admin'};

Json pesanUji(int id, String isi, {required bool saya, bool dilihat = false, bool ditarik = false, bool diubah = false,
        bool dapatDiubah = false}) =>
    {
      'id_pesan': id, 'isi': ditarik ? '' : isi, 'ditarik': ditarik, 'diubah': diubah,
      'dikirim_pada': '2026-11-27T09:0$id:00', 'diubah_pada': null,
      'dilihat_pada': dilihat ? '2026-11-27T09:30:00' : null, 'milik_saya': saya, 'dapat_diubah': dapatDiubah,
      'pengirim': saya ? {...petugas, 'sisi': 'pembuat'} : {...admin, 'sisi': 'admin'},
    };

class ApiTiketTiruan extends ApiKlien {
  ApiTiketTiruan() : super(alamat: 'http://uji.invalid', token: 'jwt');
  String statusTiket = 'diproses';
  final dibuat = <List<String>>[];
  final dikirim = <String>[];
  final diubah = <(int, String)>[];
  final ditarik = <int>[];
  final statusBaru = <String>[];
  final dibaca = <int>[];
  final perangkatDihapus = <String>[];
  int nTiket = 0, nJumlah = 0, nNotifikasi = 0;
  Json jumlah = {'tindakan': 2, 'informasi': 1, 'total': 3};
  List<Json> pesan = [
    pesanUji(1, 'Grafik tren kosong setelah filter diubah.', saya: true, dilihat: true),
    pesanUji(2, 'Sedang kami periksa.', saya: false, dilihat: true),
    pesanUji(3, 'Terjadi di ponsel Samsung.', saya: true, dapatDiubah: true),
  ];

  Json tiketUji() => {
        'id_tiket': 7, 'kategori': 'bug', 'judul': 'Grafik tren tidak muncul', 'status': statusTiket,
        'dibuat_pada': '2026-11-27T09:00:00', 'diperbarui_pada': '2026-11-27T09:03:00',
        'pembuat': {'id_pengguna': 2, 'nama': 'Petugas Uji'},
        'pesan_terakhir': {'isi': 'Terjadi di ponsel Samsung.', 'dari_saya': true, 'dikirim_pada': '2026-11-27T09:03:00'},
        'belum_dibaca': 1,
      };

  @override
  Future<Json> daftarTiket({String status = '', int halaman = 1}) async => {
        'data': status == 'selesai' ? <Json>[] : [tiketUji()],
        'halaman': 1, 'total': 1, 'total_halaman': 1,
        'jumlah_status': {'semua': 1, 'baru': 0, 'diproses': 1, 'selesai': 0},
      };

  @override
  Future<Json> buatTiket(String kategori, String judul, String isi) async {
    dibuat.add([kategori, judul, isi]);
    return tiketUji();
  }

  @override
  Future<Json> tiket(int id) async {
    nTiket++;
    return {'tiket': tiketUji(), 'pesan': pesan, 'sisi_saya': 'pembuat'};
  }

  @override
  Future<Json> kirimPesan(int id, String isi) async {
    dikirim.add(isi);
    pesan = [...pesan, pesanUji(4, isi, saya: true, dapatDiubah: true)];
    return pesan.last;
  }

  @override
  Future<Json> ubahPesan(int id, int idPesan, String isi) async {
    diubah.add((idPesan, isi));
    pesan = [for (final p in pesan) p['id_pesan'] == idPesan ? {...p, 'isi': isi, 'diubah': true} : p];
    return pesan.firstWhere((p) => p['id_pesan'] == idPesan);
  }

  @override
  Future<Json> tarikPesan(int id, int idPesan) async {
    ditarik.add(idPesan);
    pesan = [
      for (final p in pesan)
        p['id_pesan'] == idPesan ? {...p, 'isi': '', 'ditarik': true, 'dapat_diubah': false} : p
    ];
    return pesan.firstWhere((p) => p['id_pesan'] == idPesan);
  }

  @override
  Future<Json> ubahStatusTiket(int id, String status) async {
    statusBaru.add(status);
    statusTiket = status;
    return tiketUji();
  }

  @override
  Future<Json> jumlahNotifikasi() async {
    nJumlah++;
    return jumlah;
  }

  @override
  Future<Json> notifikasi({String kelompok = ''}) async {
    nNotifikasi++;
    return {
      'data': kelompok == 'informasi'
          ? <Json>[]
          : [
              {'id_notifikasi': 11, 'kelompok': 'tindakan', 'jenis': 'pesan_tiket', 'judul': 'Pesan baru: Grafik tren',
               'isi': 'Petugas Uji: Terjadi di ponsel Samsung.', 'tautan': {'tiket': 7, 'pesan': 3},
               'dibuat_pada': DateTime.now().toIso8601String(), 'dibaca_pada': null},
              {'id_notifikasi': 10, 'kelompok': 'tindakan', 'jenis': 'tiket_baru', 'judul': 'Tiket baru: Grafik tren',
               'isi': 'Petugas Uji, laporan bug.', 'tautan': {'tiket': 7},
               'dibuat_pada': '2026-11-27T09:00:00', 'dibaca_pada': '2026-11-27T09:10:00'},
            ],
      'belum_dibaca': jumlah,
    };
  }

  @override
  Future<Json> bacaNotifikasi(int id) async {
    dibaca.add(id);
    jumlah = {'tindakan': 1, 'informasi': 1, 'total': 2};
    return {'belum_dibaca': jumlah};
  }

  @override
  Future<Json> bacaSemuaNotifikasi({String kelompok = ''}) async {
    jumlah = {'tindakan': 0, 'informasi': 1, 'total': 1};
    return {'ditandai': 1, 'belum_dibaca': jumlah};
  }

  @override
  Future<void> hapusPerangkat(String tokenFcm) async => perangkatDihapus.add(tokenFcm);
}

class PushTiruan extends PushNonaktif {
  @override
  Future<String?> token() async => 'token-fcm-ponsel-ini';
}

void ukuranPonsel(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.625;
  addTearDown(t.view.reset);
}

Future<Sesi> pasang(WidgetTester t, ApiTiketTiruan api, Widget halaman, {Json? pengguna, Realtime? realtime}) async {
  final sesi = Sesi(api: api, realtime: realtime ?? Realtime.nonaktif(), push: PushTiruan())
    ..pengguna = pengguna ?? petugas;
  await t.pumpWidget(SesiScope(
      key: UniqueKey(), sesi: sesi, child: MaterialApp(theme: buatTema(), home: Scaffold(body: halaman))));
  await t.pumpAndSettle();
  return sesi;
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

  testWidgets('daftar tiket petugas: pil status, jumlah belum dibaca, dan tombol Buat Tiket', (t) async {
    ukuranPonsel(t);
    await pasang(t, ApiTiketTiruan(), const HalamanDaftarTiket());
    expect(find.text('Issue Pegawai'), findsOneWidget);       // tab pertama petugas: cari issue serupa dahulu
    await ketuk(t, find.text('Tiket Saya'));
    expect(find.text('Buat Tiket'), findsOneWidget);
    expect(find.text('Semua (1)', findRichText: true), findsOneWidget);
    expect(find.text('Grafik tren tidak muncul'), findsOneWidget);
    expect(find.text('Anda: Terjadi di ponsel Samsung.'), findsOneWidget);
    expect(find.text('1'), findsWidgets);
    await ketuk(t, find.text('Selesai (0)', findRichText: true));
    expect(find.text('Tidak ada tiket selesai'), findsOneWidget);
  });

  testWidgets('admin tidak membuat tiket dan melihat nama pembuat', (t) async {
    ukuranPonsel(t);
    await pasang(t, ApiTiketTiruan(), const HalamanDaftarTiket(), pengguna: admin);
    expect(find.text('Buat Tiket'), findsNothing);
    expect(find.textContaining('Petugas Uji · #7'), findsOneWidget);
  });

  testWidgets('form tiket: kategori, judul, dan pesan wajib, lalu tiket terkirim', (t) async {
    ukuranPonsel(t);
    final api = ApiTiketTiruan();
    await pasang(t, api, const FormTiket());
    expect(find.text('Ringkas, misalnya: Grafik tren tidak muncul'), findsOneWidget);
    await ketuk(t, find.text('Kirim Tiket'));
    expect(find.text('Pilih salah satu kategori.'), findsOneWidget);
    expect(find.text('Judul paling sedikit 3 karakter.'), findsOneWidget);
    expect(find.text('Pesan wajib diisi.'), findsOneWidget);
    expect(api.dibuat, isEmpty);
    await ketuk(t, find.text('Laporan bug'));
    await t.enterText(find.byType(TextFormField).at(0), 'Grafik tren tidak muncul');
    await t.enterText(find.byType(TextFormField).at(1), 'Grafik kosong setelah filter diubah.');
    await t.pump();
    await ketuk(t, find.text('Kirim Tiket'));
    expect(api.dibuat.single, ['bug', 'Grafik tren tidak muncul', 'Grafik kosong setelah filter diubah.']);
  });

  testWidgets('obrolan: status Terkirim dan Dilihat, kirim pesan, ubah dan tarik pesan sebelum dilihat', (t) async {
    ukuranPonsel(t);
    final api = ApiTiketTiruan();
    await pasang(t, api, const HalamanObrolanTiket(idTiket: 7));
    expect(find.text('Grafik tren tidak muncul'), findsOneWidget);
    expect(find.text('Admin Uji (admin)'), findsOneWidget);
    expect(find.textContaining('Dilihat 09.30'), findsOneWidget);       // pesan pertama sudah dilihat admin
    expect(find.textContaining('Terkirim'), findsOneWidget);             // pesan ketiga belum dilihat
    expect(find.text('Tekan lama untuk mengubah atau menarik'), findsOneWidget);
    expect(find.text('Tulis pesan untuk admin'), findsOneWidget);

    // kirim pesan baru
    await t.enterText(find.byType(TextField).last, 'Sudah saya coba ulang.');
    await t.pump();
    await ketuk(t, find.byTooltip('Kirim pesan'));
    expect(api.dikirim.single, 'Sudah saya coba ulang.');

    // ubah pesan ketiga lewat tekan lama
    await t.longPress(find.text('Terjadi di ponsel Samsung.'));
    await t.pumpAndSettle();
    expect(find.text('Pesan hanya dapat diubah atau ditarik sebelum dilihat penerima.'), findsOneWidget);
    await ketuk(t, find.text('Ubah pesan'));
    expect(find.text('Mengubah pesan'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, 'Terjadi di ponsel Xiaomi.');
    await t.pump();
    await ketuk(t, find.byTooltip('Simpan perubahan'));
    expect(api.diubah.single, (3, 'Terjadi di ponsel Xiaomi.'));
    expect(find.textContaining('diubah'), findsWidgets);

    // tarik pesan dengan konfirmasi
    await t.longPress(find.text('Terjadi di ponsel Xiaomi.'));
    await t.pumpAndSettle();
    await ketuk(t, find.text('Tarik pesan'));
    expect(find.text('Tarik pesan ini?'), findsOneWidget);
    await ketuk(t, find.text('Tarik'));
    expect(api.ditarik.single, 3);
    expect(find.text('Pesan ditarik'), findsOneWidget);
  });

  testWidgets('pesan yang sudah dilihat tidak menampilkan menu ubah atau tarik', (t) async {
    ukuranPonsel(t);
    final api = ApiTiketTiruan();
    await pasang(t, api, const HalamanObrolanTiket(idTiket: 7));
    await t.longPress(find.text('Grafik tren kosong setelah filter diubah.'));
    await t.pumpAndSettle();
    expect(find.text('Ubah pesan'), findsNothing);
  });

  testWidgets('peristiwa realtime tiket ini memuat ulang obrolan; tiket lain tidak', (t) async {
    ukuranPonsel(t);
    final api = ApiTiketTiruan();
    final rt = Realtime.nonaktif();
    await pasang(t, api, const HalamanObrolanTiket(idTiket: 7), realtime: rt);
    final awal = api.nTiket;
    expect(HalamanObrolanTiket.sedangTerbuka(7), isTrue);          // notifikasi tiket ini tidak membuka halaman kedua
    rt.suntik({'jenis': 'pesan_baru', 'id_tiket': 8});
    await t.pumpAndSettle();
    expect(api.nTiket, awal);
    api.pesan = [...api.pesan, pesanUji(5, 'Sudah kami perbaiki.', saya: false)];
    rt.suntik({'jenis': 'pesan_baru', 'id_tiket': 7});
    await t.pumpAndSettle();
    expect(api.nTiket, awal + 1);
    expect(find.text('Sudah kami perbaiki.'), findsOneWidget);
  });

  testWidgets('admin mengubah status; tiket selesai menutup bilah ketik', (t) async {
    ukuranPonsel(t);
    final api = ApiTiketTiruan();
    await pasang(t, api, const HalamanObrolanTiket(idTiket: 7), pengguna: admin);
    expect(find.text('Tulis balasan untuk petugas'), findsOneWidget);
    await ketuk(t, find.widgetWithText(SegmentedButton<String>, 'Selesai'));
    await ketuk(t, find.text('Selesai').last);
    expect(find.text('Tandai tiket selesai?'), findsOneWidget);
    await ketuk(t, find.text('Tandai selesai'));
    expect(api.statusBaru.single, 'selesai');
    expect(find.textContaining('Tiket selesai. Ubah status ke Diproses'), findsOneWidget);
    expect(find.byTooltip('Kirim pesan'), findsNothing);
  });

  testWidgets('lonceng: jumlah belum dibaca, pusat notifikasi, dan ketuk membuka tiket', (t) async {
    ukuranPonsel(t);
    final api = ApiTiketTiruan();
    final sesi = await pasang(t, api, const TombolLonceng());
    sesi.perbaruiLonceng(api.jumlah);
    await t.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);
    expect(find.byTooltip('Notifikasi, 3 belum dibaca'), findsOneWidget);
    await ketuk(t, find.byType(TombolLonceng));
    expect(find.text('Perlu tindakan (2)', findRichText: true), findsOneWidget);
    expect(find.text('Informasi (1)', findRichText: true), findsOneWidget);
    expect(find.text('2 belum dibaca'), findsOneWidget);
    expect(find.text('baru saja'), findsOneWidget);
    await ketuk(t, find.text('Pesan baru: Grafik tren'));
    expect(api.dibaca.single, 11);
    expect(find.text('Tiket #7'), findsOneWidget);                    // obrolan tiket terbuka
  });

  testWidgets('tandai semua dibaca dan kelompok informasi yang kosong', (t) async {
    ukuranPonsel(t);
    final api = ApiTiketTiruan();
    await pasang(t, api, const HalamanNotifikasi());
    await ketuk(t, find.text('Tandai semua dibaca'));
    expect(find.text('Semua sudah dibaca'), findsOneWidget);
    await ketuk(t, find.text('Informasi (1)', findRichText: true));
    expect(find.text('Belum ada informasi'), findsOneWidget);
  });

  testWidgets('peristiwa notifikasi dari WebSocket menyegarkan jumlah lonceng', (t) async {
    ukuranPonsel(t);
    final api = ApiTiketTiruan();
    final rt = Realtime.nonaktif();
    final sesi = await pasang(t, api, const TombolLonceng(), realtime: rt);
    final awal = api.nJumlah;
    api.jumlah = {'tindakan': 4, 'informasi': 1, 'total': 5};
    rt.suntik({'jenis': 'notifikasi', 'kelompok': 'tindakan'});
    await t.pumpAndSettle();
    expect(api.nJumlah, awal + 1);
    expect(sesi.belumDibaca['total'], 5);
    expect(find.text('5'), findsOneWidget);
  });

  test('tautan dari notifikasi FCM diurai, dan keluar melepas token perangkat', () async {
    final api = ApiTiketTiruan();
    final sesi = Sesi(api: api, realtime: Realtime.nonaktif(), push: PushTiruan())..pengguna = petugas;
    sesi.bukaData({'jenis': 'pesan_tiket', 'tautan': '{"tiket": 7, "pesan": 3}'});
    expect(sesi.ambilTautan(), {'tiket': 7, 'pesan': 3});
    expect(sesi.ambilTautan(), isNull);
    sesi.bukaData({'tautan': 'bukan json'});
    expect(sesi.tautanDiminta, isNull);
    await sesi.keluar();
    expect(api.perangkatDihapus.single, 'token-fcm-ponsel-ini');
    expect(sesi.belumDibaca['total'], 0);
  });
}

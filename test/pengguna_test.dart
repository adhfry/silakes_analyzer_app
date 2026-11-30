// Uji widget tahap T10 revisi sidang: kelola akun pengguna (filter peran, pencarian, paginasi, unduh), form akun
// tanpa kata sandi dengan undangan email dan foto, hapus akun dengan alasan, dan aktivasi akun dengan kode undangan.
// Layanan diganti klien tiruan; tests/test_pengguna.py menguji layanannya.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:silakes_analyzer/api.dart';
import 'package:silakes_analyzer/halaman/admin.dart';
import 'package:silakes_analyzer/halaman/aktivasi.dart';
import 'package:silakes_analyzer/halaman/masuk.dart';
import 'package:silakes_analyzer/main.dart';
import 'package:silakes_analyzer/sesi.dart';
import 'package:silakes_analyzer/tema.dart';

Json orang(int id, String nama, String username,
        {String peran = 'petugas', bool menunggu = false, bool aktif = true, bool foto = false, String? email}) =>
    {
      'id_pengguna': id, 'nama': nama, 'username': username, 'peran': peran, 'email': email,
      'status_aktif': aktif, 'menunggu_aktivasi': menunggu, 'akun_silakes': null, 'ada_foto': foto,
      'foto_versi': foto ? '$username-ab12.jpg' : null, 'foto_sumber': foto ? 'unggah' : null,
    };

final adminSaya = orang(1, 'Admin Uji', 'admin', peran: 'admin', email: 'admin@uji.test');

class ApiPenggunaTiruan extends ApiKlien {
  ApiPenggunaTiruan() : super(alamat: 'http://uji.invalid', token: 'jwt-admin');

  final akun = <Json>[
    adminSaya,
    orang(2, 'Siti Aminah', 'siti', menunggu: true, email: 'siti@contoh.test'),
    for (var i = 3; i <= 13; i++) orang(i, 'Analis ${i.toString().padLeft(2, '0')}', 'analis$i', email: 'analis$i@contoh.test'),
  ];
  final daftar = <Map<String, Object>>[];
  final dibuat = <Json>[];
  final diubah = <(int, Json)>[];
  final dihapus = <(int, String)>[];
  final fotoDiunggah = <int>[];
  final fotoDihapus = <int>[];
  final unduhan = <(String, String, String)>[];
  Completer<void>? tahanPertama;
  bool undanganGagal = false;
  int nKirimUlang = 0;
  String? sandiAktivasi;

  @override
  Future<Json> daftarPengguna({String peran = '', String cari = '', int halaman = 1, int perHalaman = 10}) async {
    daftar.add({'peran': peran, 'cari': cari, 'halaman': halaman});
    final tahan = tahanPertama;
    if (tahan != null) {
      tahanPertama = null;
      await tahan.future;
    }
    final q = cari.toLowerCase();
    final cocok = akun.where((p) => q.isEmpty || '${p['nama']} ${p['username']}'.toLowerCase().contains(q)).toList();
    final terpilih = cocok.where((p) => peran.isEmpty || p['peran'] == peran).toList();
    final totalHalaman = terpilih.isEmpty ? 1 : (terpilih.length / perHalaman).ceil();
    final h = halaman.clamp(1, totalHalaman);
    return {
      'data': terpilih.skip((h - 1) * perHalaman).take(perHalaman).toList(),
      'halaman': h, 'per_halaman': perHalaman, 'total': terpilih.length, 'total_halaman': totalHalaman,
      'jumlah_peran': {
        'semua': cocok.length,
        'admin': cocok.where((p) => p['peran'] == 'admin').length,
        'petugas': cocok.where((p) => p['peran'] == 'petugas').length,
      },
    };
  }

  @override
  Future<Json> tambahPengguna(Json data) async {
    dibuat.add(data);
    return {
      ...orang(50, data['nama'] as String, data['username'] as String, menunggu: true, email: data['email'] as String?),
      'undangan': undanganGagal
          ? {'terkirim': false, 'pesan': 'Email undangan gagal dikirim ke s***@contoh.test.', 'kirim_ulang_dalam': 0}
          : {'terkirim': true, 'pesan': 'Undangan aktivasi dikirim ke s***@contoh.test.', 'kirim_ulang_dalam': 60},
    };
  }

  @override
  Future<Json> ubahPengguna(int id, Json data) async {
    diubah.add((id, data));
    final i = akun.indexWhere((p) => p['id_pengguna'] == id);
    akun[i] = {...akun[i], ...data};
    return akun[i];
  }

  final dicariSilakes = <String>[];

  @override
  Future<Json> pegawaiSilakes(String akun, {int? idPengguna}) async {
    dicariSilakes.add(akun);
    return switch (akun) {
      'siti@labkesmas' => {'akun_silakes': akun, 'email': 'siti.silakes@contoh.test', 'ada_foto': true, 'email_dipakai': null},
      'kembar@labkesmas' => {'akun_silakes': akun, 'email': 'admin@uji.test', 'ada_foto': false,
                             'email_dipakai': 'Email sudah dipakai akun lain.'},
      'tanpaemail@labkesmas' => {'akun_silakes': akun, 'email': null, 'ada_foto': true, 'email_dipakai': null},
      _ => throw ApiGalat('Username SiLAKES $akun tidak ditemukan.', kode: 404),
    };
  }

  @override
  Future<Json> kirimUlangUndangan(int id) async {
    nKirimUlang++;
    if (nKirimUlang > 1) {
      throw ApiGalat('Tunggu 45 detik sebelum meminta kode baru.', kode: 429, data: {'kirim_ulang_dalam': 45});
    }
    return {'terkirim': true, 'pesan': 'Undangan aktivasi dikirim ke s***@contoh.test.', 'kirim_ulang_dalam': 120};
  }

  @override
  Future<Json> hapusPengguna(int id, String alasan) async {
    dihapus.add((id, alasan));
    akun.removeWhere((p) => p['id_pengguna'] == id);
    return {'pesan': 'Akun dihapus dari daftar dan diarsipkan.'};
  }

  @override
  Future<Json> unggahFotoPengguna(int id, List<int> isi, String namaBerkas) async {
    fotoDiunggah.add(id);
    return orang(id, 'Siti', 'siti', foto: true);
  }

  @override
  Future<Json> hapusFotoPengguna(int id) async {
    fotoDihapus.add(id);
    return orang(id, 'Siti', 'siti');
  }

  @override
  Future<({List<int> isi, String nama})> unduhPengguna(String format, {String peran = '', String cari = ''}) async {
    unduhan.add((format, peran, cari));
    return (isi: <int>[37, 80, 68, 70], nama: 'pengguna_${peran.isEmpty ? 'semua' : peran}_20261127_1000.$format');
  }

  @override
  Future<Json> aktivasiVerifikasi(String username, String kode) async {
    if (kode != '654321') {
      throw ApiGalat('Kode salah. Sisa percobaan 9. Coba lagi dalam 10 detik.',
          kode: 400, data: {'sisa_percobaan': 9, 'coba_lagi_dalam': 10});
    }
    return {'token_atur': 'token-atur-aktivasi-xxxxxxxxxxxx', 'berlaku_dalam': 600, 'nama': 'Siti Aminah'};
  }

  @override
  Future<Json> aktivasiAtur(String tokenAtur, String baru, String konfirmasi) async {
    sandiAktivasi = baru;
    return {'pesan': 'Akun aktif. Silakan masuk dengan username dan kata sandi yang baru dibuat.'};
  }
}

void ukuranPonsel(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.625;
  addTearDown(t.view.reset);
}

Sesi sesiAdmin(ApiPenggunaTiruan api) => Sesi(api: api)..pengguna = adminSaya;

Future<void> pasang(WidgetTester t, Sesi sesi, Widget halaman) async {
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

Future<void> isi(WidgetTester t, String label, String teks) async {
  final f = find.descendant(
      of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first,
      matching: find.byType(TextFormField));
  await t.ensureVisible(f.first);
  await t.enterText(f.first, teks);
  await t.pump();
}

Future<XFile?> fotoTiruan(ImageSource _) async => XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'siti.png');

Widget halamanPengguna({PembagiBerkasUji? bagikan}) => HalamanPengguna(
      kembali: () {},
      bagikan: bagikan ?? (isi, nama) async {},
      pemilihFoto: fotoTiruan,
    );

typedef PembagiBerkasUji = Future<void> Function(List<int> isi, String nama);

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  // ---------- daftar akun ----------

  testWidgets('pil peran dengan jumlah, lencana status, dan paginasi di server', (t) async {
    ukuranPonsel(t);
    final api = ApiPenggunaTiruan();
    await pasang(t, sesiAdmin(api), halamanPengguna());
    expect(find.text('Semua Peran (13)', findRichText: true), findsOneWidget);
    expect(find.text('Admin Saja (1)', findRichText: true), findsOneWidget);
    expect(find.text('Petugas Saja (12)', findRichText: true), findsOneWidget);
    expect(find.text('Menunggu aktivasi'), findsOneWidget);
    expect(find.text('Akun Anda'), findsOneWidget);
    expect(find.text('Menampilkan 1 sampai 10 dari 13 akun'), findsOneWidget);
    expect(find.textContaining('kata sandi disimpan', findRichText: true), findsNothing);
    // akun sendiri tidak dapat dinonaktifkan, sehingga sakelarnya tidak ada; akun lain punya sakelar
    expect(find.byTooltip('Nonaktifkan akun admin'), findsNothing);
    expect(find.byTooltip('Nonaktifkan akun analis3'), findsOneWidget);
    // angka jumlah pada pil ditebalkan
    final pil = t.widget<RichText>(find.text('Semua Peran (13)', findRichText: true));
    final angka = (pil.text as TextSpan).children!.first as TextSpan;
    final jumlah = angka.children!.last as TextSpan;
    expect(jumlah.text, ' (13)');
    expect(jumlah.style!.fontWeight, FontWeight.w800);

    await ketuk(t, find.text('Berikutnya'));
    expect(api.daftar.last, {'peran': '', 'cari': '', 'halaman': 2});
    expect(find.text('Menampilkan 11 sampai 13 dari 13 akun'), findsOneWidget);
    expect(t.widget<OutlinedButton>(find.ancestor(of: find.text('Berikutnya'), matching: find.byWidgetPredicate((w) => w is OutlinedButton))).onPressed, isNull);

    // memilih pil kembali ke halaman 1 dengan filter peran
    await ketuk(t, find.text('Admin Saja (1)', findRichText: true));
    expect(api.daftar.last, {'peran': 'admin', 'cari': '', 'halaman': 1});
    expect(find.text('Admin Uji'), findsOneWidget);
    expect(find.text('Analis 03'), findsNothing);
    expect(find.text('Berikutnya'), findsNothing);              // satu halaman: tombol halaman tidak tampil
  });

  testWidgets('pencarian menunggu jeda ketik, dan jawaban lama tidak menimpa jawaban baru', (t) async {
    ukuranPonsel(t);
    final api = ApiPenggunaTiruan();
    await pasang(t, sesiAdmin(api), halamanPengguna());
    final awal = api.daftar.length;

    api.tahanPertama = Completer<void>();
    await t.enterText(find.byType(TextField).first, 'si');
    await t.pump(const Duration(milliseconds: 200));
    expect(api.daftar.length, awal);                           // belum dikirim selama masih mengetik
    await t.pump(const Duration(milliseconds: 250));
    expect(api.daftar.last['cari'], 'si');                     // permintaan pertama tertahan
    await t.enterText(find.byType(TextField).first, 'analis 1');
    await t.pump(const Duration(milliseconds: 450));
    await t.pumpAndSettle();
    expect(find.text('Analis 10'), findsOneWidget);
    api.tahanPertama?.complete();
    final tertahan = api.daftar.length;
    expect(tertahan, awal + 2);
    // jawaban permintaan "si" tiba belakangan dan dibuang
    await t.pumpAndSettle();
    expect(find.text('Siti Aminah'), findsNothing);
    expect(find.text('Analis 10'), findsOneWidget);
  });

  testWidgets('hasil kosong menjelaskan penyebab, menonaktifkan unduh, dan dapat menghapus saringan', (t) async {
    ukuranPonsel(t);
    final api = ApiPenggunaTiruan();
    await pasang(t, sesiAdmin(api), halamanPengguna());
    await t.enterText(find.byType(TextField).first, 'tidak ada');
    await t.pump(const Duration(milliseconds: 450));
    await t.pumpAndSettle();
    expect(find.text('Tidak ada akun yang cocok'), findsOneWidget);
    expect(t.widget<OutlinedButton>(find.ancestor(of: find.text('Unduh'), matching: find.byWidgetPredicate((w) => w is OutlinedButton))).onPressed, isNull);
    await ketuk(t, find.text('Hapus pencarian dan filter'));
    expect(api.daftar.last, {'peran': '', 'cari': '', 'halaman': 1});
    expect(find.text('Admin Uji'), findsOneWidget);
  });

  testWidgets('unduh PDF sesuai filter lalu diserahkan ke dialog bagikan', (t) async {
    ukuranPonsel(t);
    final api = ApiPenggunaTiruan();
    final dibagikan = <String>[];
    await pasang(t, sesiAdmin(api), halamanPengguna(bagikan: (isi, nama) async => dibagikan.add(nama)));
    await ketuk(t, find.text('Petugas Saja (12)', findRichText: true));
    await ketuk(t, find.text('Unduh'));
    expect(find.text('Sesuai filter: Petugas Saja, 12 akun.'), findsOneWidget);
    expect(find.textContaining('Kata sandi tidak pernah ikut'), findsOneWidget);
    await ketuk(t, find.text('PDF'));
    expect(api.unduhan.single, ('pdf', 'petugas', ''));
    expect(dibagikan.single, 'pengguna_petugas_20261127_1000.pdf');
    expect(find.text('Berkas pengguna_petugas_20261127_1000.pdf siap dibagikan atau disimpan.'), findsOneWidget);
  });

  // ---------- form akun ----------

  testWidgets('akun baru tanpa kata sandi: data, undangan, dan foto dikirim saat disimpan', (t) async {
    ukuranPonsel(t);
    final api = ApiPenggunaTiruan();
    await pasang(t, sesiAdmin(api), halamanPengguna());
    await ketuk(t, find.text('Tambah Akun'));
    expect(find.textContaining('Admin tidak mengisi kata sandi'), findsOneWidget);
    expect(find.text('Simpan dan Kirim Undangan'), findsOneWidget);

    await ketuk(t, find.text('Simpan dan Kirim Undangan'));
    expect(find.text('Email wajib diisi.'), findsOneWidget);
    expect(api.dibuat, isEmpty);

    await isi(t, 'Nama', 'Siti Rahma');
    await isi(t, 'Username', 'siti.rahma');
    await isi(t, 'Email', 'Siti.Rahma@Contoh.Test');
    await ketuk(t, find.text('Tambah foto'));
    await ketuk(t, find.text('Pilih dari galeri'));
    expect(find.text('Foto baru diunggah saat akun disimpan.'), findsOneWidget);
    expect(find.text('Ubah foto'), findsOneWidget);

    await ketuk(t, find.text('Simpan dan Kirim Undangan'));
    final data = api.dibuat.single;
    expect(data.containsKey('kata_sandi'), isFalse);
    expect(data['email'], 'siti.rahma@contoh.test');
    expect(data['username'], 'siti.rahma');
    expect(api.fotoDiunggah, [50]);
    expect(find.text('Akun dibuat. Undangan aktivasi dikirim ke s***@contoh.test.'), findsOneWidget);
    expect(find.text('Simpan dan Kirim Undangan'), findsNothing);   // kembali ke daftar
    expect(api.daftar.length, 2);                                   // daftar dimuat ulang
  });

  testWidgets('username SiLAKES mengisi email otomatis setelah jeda ketik', (t) async {
    ukuranPonsel(t);
    final api = ApiPenggunaTiruan();
    await pasang(t, sesiAdmin(api), halamanPengguna());
    await ketuk(t, find.text('Tambah Akun'));
    await isi(t, 'Email', 'ketik.manual@contoh.test');
    await isi(t, 'Username pegawai SiLAKES', 'Siti@Labkesmas');
    await t.pump(const Duration(milliseconds: 300));
    expect(api.dicariSilakes, isEmpty);                        // masih mengetik
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpAndSettle();
    expect(api.dicariSilakes, ['siti@labkesmas']);
    expect(find.text('siti.silakes@contoh.test'), findsOneWidget);
    expect(find.text('Email diisi otomatis dari data pegawai SiLAKES. Foto pegawai ikut diambil saat akun disimpan.'),
        findsOneWidget);

    // email SiLAKES yang sudah dipakai akun lain tidak diisikan
    await isi(t, 'Username pegawai SiLAKES', 'kembar@labkesmas');
    await t.pump(const Duration(milliseconds: 800));
    await t.pumpAndSettle();
    expect(find.textContaining('sudah dipakai akun lain'), findsOneWidget);
    expect(find.text('siti.silakes@contoh.test'), findsOneWidget);

    // pegawai tanpa email dan username yang tidak ada dijelaskan
    await isi(t, 'Username pegawai SiLAKES', 'tanpaemail@labkesmas');
    await t.pump(const Duration(milliseconds: 800));
    await t.pumpAndSettle();
    expect(find.textContaining('belum memiliki email di SiLAKES'), findsOneWidget);
    await isi(t, 'Username pegawai SiLAKES', 'salah@labkesmas');
    await ketuk(t, find.byTooltip('Ambil email dari SiLAKES'));
    expect(find.text('Username SiLAKES salah@labkesmas tidak ditemukan.'), findsOneWidget);

    // Reset membuang pesan pencarian dan isian
    await ketuk(t, find.text('Reset'));
    expect(find.textContaining('tidak ditemukan'), findsNothing);
    expect(find.text('siti.silakes@contoh.test'), findsNothing);
  });

  testWidgets('email terverifikasi saat aktivasi ditampilkan terkunci dan tidak diganti SiLAKES', (t) async {
    ukuranPonsel(t);
    final api = ApiPenggunaTiruan();
    api.akun[2] = {...orang(3, 'Analis 03', 'analis3', email: 'analis3@contoh.test'), 'email_terverifikasi': true};
    await pasang(t, sesiAdmin(api), halamanPengguna());
    expect(find.byIcon(Icons.verified_outlined), findsOneWidget);          // tanda terverifikasi di daftar
    await ketuk(t, find.byTooltip('Ubah akun analis3'));
    final isianEmail = t.widget<TextFormField>(find.ancestor(
        of: find.text('analis3@contoh.test'), matching: find.byType(TextFormField)));
    expect(isianEmail.enabled, isFalse);
    expect(find.text('Email terverifikasi saat aktivasi akun, sehingga tidak dapat diubah.'), findsOneWidget);
    await isi(t, 'Username pegawai SiLAKES', 'siti@labkesmas');
    await t.pump(const Duration(milliseconds: 800));
    await t.pumpAndSettle();
    expect(find.text('analis3@contoh.test'), findsOneWidget);
    expect(find.textContaining('sudah terverifikasi, sehingga tidak diganti'), findsOneWidget);
  });

  testWidgets('undangan gagal terkirim dijelaskan dengan dialog, bukan pesan singkat', (t) async {
    ukuranPonsel(t);
    final api = ApiPenggunaTiruan()..undanganGagal = true;
    await pasang(t, sesiAdmin(api), halamanPengguna());
    await ketuk(t, find.text('Tambah Akun'));
    await isi(t, 'Nama', 'Budi');
    await isi(t, 'Username', 'budi');
    await isi(t, 'Email', 'budi@contoh.test');
    await ketuk(t, find.text('Simpan dan Kirim Undangan'));
    expect(find.text('Akun dibuat, undangan belum terkirim'), findsOneWidget);
    expect(find.textContaining('Kirim Ulang Undangan'), findsOneWidget);
    await ketuk(t, find.text('Mengerti'));
    expect(find.text('Tambah Akun'), findsWidgets);
    expect(find.text('Simpan dan Kirim Undangan'), findsNothing);
  });

  testWidgets('akun menunggu aktivasi: kirim ulang undangan dengan hitung mundur dari server', (t) async {
    ukuranPonsel(t);
    final api = ApiPenggunaTiruan();
    await pasang(t, sesiAdmin(api), halamanPengguna());
    await ketuk(t, find.byTooltip('Ubah akun siti'));
    expect(find.text('Menunggu Aktivasi'), findsOneWidget);
    await ketuk(t, find.text('Kirim Ulang Undangan'));
    expect(api.nKirimUlang, 1);
    expect(find.text('Undangan aktivasi dikirim ke s***@contoh.test.'), findsOneWidget);
    expect(find.text('Kirim ulang dalam 2:00'), findsOneWidget);
    expect(t.widget<OutlinedButton>(find.ancestor(of: find.text('Kirim ulang dalam 2:00'),
        matching: find.byWidgetPredicate((w) => w is OutlinedButton))).onPressed, isNull);

    // halaman dibuka lagi: jeda dari pesan galat server juga mengatur hitung mundur
    await pasang(t, sesiAdmin(api), halamanPengguna());
    await ketuk(t, find.byTooltip('Ubah akun siti'));
    await ketuk(t, find.text('Kirim Ulang Undangan'));
    expect(find.text('Tunggu 45 detik sebelum meminta kode baru.'), findsOneWidget);
    expect(find.text('Kirim ulang dalam 0:45'), findsOneWidget);
  });

  testWidgets('hapus akun meminta alasan wajib lalu kembali ke daftar tanpa akun itu', (t) async {
    ukuranPonsel(t);
    final api = ApiPenggunaTiruan();
    await pasang(t, sesiAdmin(api), halamanPengguna());
    await ketuk(t, find.byTooltip('Ubah akun analis3'));
    await ketuk(t, find.text('Hapus Akun'));
    expect(find.text('Hapus akun analis3?'), findsOneWidget);
    expect(find.text('Misalnya: pegawai pindah tugas ke puskesmas lain'), findsOneWidget);
    await ketuk(t, find.widgetWithText(TextButton, 'Hapus Akun'));
    expect(find.text('Alasan wajib diisi, paling sedikit 5 karakter.'), findsOneWidget);
    expect(api.dihapus, isEmpty);

    await t.enterText(find.byType(TextField).last, '  Pindah tugas ke dinas.  ');
    await t.pump();
    await ketuk(t, find.widgetWithText(TextButton, 'Hapus Akun'));
    expect(api.dihapus.single, (3, 'Pindah tugas ke dinas.'));
    expect(find.text('Akun dihapus dari daftar dan diarsipkan.'), findsOneWidget);
    expect(find.text('Analis 03'), findsNothing);
  });

  testWidgets('akun sendiri: tanpa tombol hapus dan peran tidak dapat diubah', (t) async {
    ukuranPonsel(t);
    await pasang(t, sesiAdmin(ApiPenggunaTiruan()), halamanPengguna());
    await ketuk(t, find.byTooltip('Ubah akun admin'));
    expect(find.text('Hapus Akun'), findsNothing);
    expect(find.textContaining('Peran akun Anda sendiri tidak dapat diubah'), findsOneWidget);
    expect(t.widget<SegmentedButton<String>>(find.byType(SegmentedButton<String>)).onSelectionChanged, isNull);
  });

  testWidgets('perubahan yang belum disimpan dikonfirmasi sebelum keluar', (t) async {
    ukuranPonsel(t);
    final api = ApiPenggunaTiruan();
    await pasang(t, sesiAdmin(api), halamanPengguna());
    await ketuk(t, find.byTooltip('Ubah akun analis4'));
    expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Simpan Perubahan')).onPressed, isNull);
    await isi(t, 'Nama', 'Analis Baru');
    await t.binding.handlePopRoute();                         // tombol kembali Android
    await t.pumpAndSettle();
    expect(find.text('Buang perubahan?'), findsOneWidget);
    await ketuk(t, find.text('Lanjut mengisi'));
    expect(find.text('Analis Baru'), findsOneWidget);
    await t.binding.handlePopRoute();                         // tombol kembali Android
    await t.pumpAndSettle();
    await ketuk(t, find.text('Buang'));
    expect(find.text('Simpan Perubahan'), findsNothing);
    expect(api.diubah, isEmpty);
  });

  testWidgets('hapus foto ditunda sampai disimpan dan dapat dibatalkan dengan Reset', (t) async {
    ukuranPonsel(t);
    final api = ApiPenggunaTiruan();
    api.akun[3] = orang(4, 'Analis 04', 'analis4', foto: true, email: 'analis4@contoh.test');
    await pasang(t, sesiAdmin(api), halamanPengguna());
    await ketuk(t, find.byTooltip('Ubah akun analis4'));
    expect(find.text('Foto diunggah dari aplikasi.'), findsOneWidget);
    await ketuk(t, find.text('Ubah foto'));
    await ketuk(t, find.text('Hapus foto'));
    expect(find.textContaining('Foto dihapus saat perubahan disimpan'), findsOneWidget);
    expect(api.fotoDihapus, isEmpty);
    await ketuk(t, find.text('Reset'));
    expect(find.text('Foto diunggah dari aplikasi.'), findsOneWidget);

    await ketuk(t, find.text('Ubah foto'));
    await ketuk(t, find.text('Hapus foto'));
    await ketuk(t, find.text('Simpan Perubahan'));
    expect(api.fotoDihapus, [4]);
  });

  // ---------- aktivasi akun dengan kode undangan ----------

  testWidgets('aktivasi dari halaman masuk: kode salah, lalu kata sandi sendiri, username terisi', (t) async {
    ukuranPonsel(t);
    final api = ApiPenggunaTiruan()..token = null;
    await t.pumpWidget(SesiScope(sesi: Sesi(api: api), child: MaterialApp(theme: buatTema(), home: const HalamanMasuk())));
    await t.pumpAndSettle();
    await ketuk(t, find.text('Aktifkan akun dengan kode undangan'));
    expect(find.text('Username yang tertulis di email undangan'), findsOneWidget);
    expect(find.text('6 angka dari email undangan'), findsOneWidget);

    await ketuk(t, find.text('Periksa Kode'));
    expect(find.text('Username wajib diisi.'), findsOneWidget);
    expect(find.text('Kode aktivasi berupa 6 angka.'), findsOneWidget);

    await isi(t, 'Username', 'Siti');
    await isi(t, 'Kode aktivasi', '111111');
    await ketuk(t, find.text('Periksa Kode'));
    expect(find.text('Kode salah. Sisa percobaan 9. Coba lagi dalam 10 detik.'), findsOneWidget);
    expect(find.text('111111'), findsNothing);
    // tombol menunggu jeda dari server dengan hitung mundur
    expect(find.text('Coba lagi dalam 0:10'), findsOneWidget);
    expect(find.text('Periksa Kode'), findsNothing);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10100)));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Periksa Kode'), findsOneWidget);

    await isi(t, 'Kode aktivasi', '654321');
    await ketuk(t, find.text('Periksa Kode'));
    expect(find.text('Akun Siti Aminah (@siti)'), findsOneWidget);
    expect(find.text('Kata sandi yang hanya Anda ketahui'), findsOneWidget);
    // izin membuat kata sandi tersimpan di penyimpanan aman, karena kode undangan sudah terpakai
    expect(await const FlutterSecureStorage().read(key: kunciAktivasi), contains('token-atur-aktivasi'));

    // Aktivasi membuat kata sandi pertama kali, sehingga labelnya bukan "kata sandi baru".
    expect(find.text('Kata sandi baru'), findsNothing);
    await isi(t, 'Buat kata sandi Anda', 'sandisendiri77');
    await isi(t, 'Konfirmasi kata sandi Anda', 'sandisendiri77');
    await ketuk(t, find.widgetWithText(FilledButton, 'Aktifkan Akun'));
    expect(api.sandiAktivasi, 'sandisendiri77');
    expect(find.text('Akun aktif. Silakan masuk dengan username dan kata sandi yang baru dibuat.'), findsOneWidget);
    expect(find.text('Siti'), findsOneWidget);                 // username terisi di halaman masuk
    expect(await const FlutterSecureStorage().read(key: kunciAktivasi), isNull);
  });

  testWidgets('halaman aktivasi yang dibuka ulang melanjutkan langkah kata sandi tanpa kode baru', (t) async {
    ukuranPonsel(t);
    FlutterSecureStorage.setMockInitialValues({
      kunciAktivasi: '{"username":"siti","nama":"Siti Aminah","token_atur":"token-atur-aktivasi-xxxxxxxxxxxx",'
          '"atur_sampai":${DateTime.now().add(const Duration(minutes: 5)).millisecondsSinceEpoch}}',
    });
    final api = ApiPenggunaTiruan()..token = null;
    await t.pumpWidget(SesiScope(sesi: Sesi(api: api), child: MaterialApp(theme: buatTema(), home: const HalamanAktivasi())));
    await t.pumpAndSettle();
    expect(find.text('Kode aktivasi sudah benar. Lanjutkan dengan membuat kata sandi.'), findsOneWidget);
    expect(find.text('Akun Siti Aminah (@siti)'), findsOneWidget);
    expect(find.textContaining('Selesaikan dalam'), findsNothing);   // tanpa hitung mundur saat membuat kata sandi

    // izin yang sudah lewat waktu dibuang dan halaman mulai dari langkah kode
    FlutterSecureStorage.setMockInitialValues({
      kunciAktivasi: '{"username":"siti","token_atur":"x","atur_sampai":0}',
    });
    await t.pumpWidget(SesiScope(
        key: UniqueKey(), sesi: Sesi(api: api), child: MaterialApp(theme: buatTema(), home: const HalamanAktivasi())));
    await t.pumpAndSettle();
    expect(find.text('Periksa Kode'), findsOneWidget);
    expect(await const FlutterSecureStorage().read(key: kunciAktivasi), isNull);
  });
}

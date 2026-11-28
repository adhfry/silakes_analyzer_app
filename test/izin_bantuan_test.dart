// Uji widget gerbang izin notifikasi (wajib sebelum aplikasi dipakai), tombol Butuh Bantuan di tab Akun, dan logout
// saat layanan Firebase tidak terjangkau.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:silakes_analyzer/api.dart';
import 'package:silakes_analyzer/halaman/akun.dart';
import 'package:silakes_analyzer/halaman/izin.dart';
import 'package:silakes_analyzer/halaman/masuk.dart';
import 'package:silakes_analyzer/halaman/petugas.dart';
import 'package:silakes_analyzer/main.dart';
import 'package:silakes_analyzer/push.dart';
import 'package:silakes_analyzer/sesi.dart';

import 'akun_test.dart' show AplikasiUji, ApiAkunTiruan, akun, sesiMasuk, ukuranPonsel;

/// Firebase tidak terjangkau: token FCM tidak pernah didapat.
class PushMacet extends PushNonaktif {
  @override
  Future<String?> token() => Completer<String?>().future;
}

class PushIzinTiruan extends PushNonaktif {
  PushIzinTiruan({required this.diizinkan, this.dialogMengizinkan = false});
  bool diizinkan;
  bool dialogMengizinkan;
  int diminta = 0, pengaturanDibuka = 0;

  @override
  Future<bool> izinNotifikasi() async => diizinkan;

  @override
  Future<bool> mintaIzinNotifikasi() async {
    diminta++;
    if (dialogMengizinkan) diizinkan = true;
    return diizinkan;
  }

  @override
  Future<void> bukaPengaturanNotifikasi() async => pengaturanDibuka++;
}

Future<void> buka(WidgetTester t, Push push) async {
  await t.pumpWidget(Aplikasi(sesi: Sesi(api: ApiKlien(alamat: 'http://uji.invalid'), push: push)));
  await t.pump(const Duration(milliseconds: 1300));
  await t.pumpAndSettle();
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('tanpa izin notifikasi aplikasi tertahan di halaman izin; tidak ada tombol lewati', (t) async {
    ukuranPonsel(t);
    final push = PushIzinTiruan(diizinkan: false);
    await buka(t, push);
    expect(find.byType(HalamanIzin), findsOneWidget);
    expect(find.byType(HalamanMasuk), findsNothing);
    expect(find.text('Wajib'), findsOneWidget);
    expect(find.text('Belum diizinkan'), findsOneWidget);
    expect(find.textContaining('Lewati'), findsNothing);
    expect(find.text('Buka Pengaturan'), findsNothing);

    await t.tap(find.text('Izinkan Notifikasi'));
    await t.pumpAndSettle();
    expect(push.diminta, 1);
    expect(find.text('Ditolak'), findsOneWidget);
    expect(find.byType(HalamanMasuk), findsNothing);              // ditolak: tetap tidak dapat dipakai
    await t.scrollUntilVisible(find.text('Buka Pengaturan'), 200);
    await t.tap(find.text('Buka Pengaturan'));
    await t.pumpAndSettle();
    expect(push.pengaturanDibuka, 1);

    // pengguna mengaktifkan notifikasi di pengaturan Android lalu kembali ke aplikasi
    push.diizinkan = true;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.byType(HalamanIzin), findsNothing);
    expect(find.byType(HalamanMasuk), findsOneWidget);

    // notifikasi dimatikan lagi lewat pengaturan: gerbang menutup aplikasi kembali
    push.diizinkan = false;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.byType(HalamanIzin), findsOneWidget);
  });

  testWidgets('izin diberikan dari dialog sistem membuka halaman masuk', (t) async {
    ukuranPonsel(t);
    final push = PushIzinTiruan(diizinkan: false, dialogMengizinkan: true);
    await buka(t, push);
    await t.tap(find.text('Izinkan Notifikasi'));
    await t.pumpAndSettle();
    expect(find.byType(HalamanMasuk), findsOneWidget);
  });

  testWidgets('izin yang sudah ada tidak menampilkan halaman izin', (t) async {
    ukuranPonsel(t);
    await buka(t, PushIzinTiruan(diizinkan: true));
    expect(find.byType(HalamanIzin), findsNothing);
    expect(find.byType(HalamanMasuk), findsOneWidget);
  });

  testWidgets('animasi dimatikan di pengaturan: titik sesi aktif menyala tanpa berkedip', (t) async {
    await t.pumpWidget(const MaterialApp(
      home: MediaQuery(data: MediaQueryData(disableAnimations: true), child: Center(child: TitikSesiAktif())),
    ));
    double terang() => t.widget<FadeTransition>(find.byType(FadeTransition).last).opacity.value;
    expect(terang(), 1);
    await t.pump(const Duration(milliseconds: 400));
    expect(terang(), 1);
    expect(t.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('tombol Butuh Bantuan hanya di tab Akun petugas; titik merah saat sesi obrolan berjalan', (t) async {
    ukuranPonsel(t);
    final sesi = sesiMasuk(ApiAkunTiruan());
    await t.pumpWidget(SesiScope(sesi: sesi, child: MaterialApp(home: const ShellPetugas())));
    await t.pumpAndSettle();
    expect(find.text('Butuh Bantuan?'), findsNothing);          // beranda tanpa tombol layanan pelanggan
    await t.tap(find.text('Akun').last);
    await t.pumpAndSettle();
    expect(find.text('Butuh Bantuan?'), findsOneWidget);
    expect(find.byIcon(Icons.support_agent), findsOneWidget);
    expect(find.byKey(const Key('titik_sesi_aktif')), findsNothing);

    sesi.perbaruiLonceng({'tindakan': 0, 'informasi': 1, 'total': 1, 'tiket_aktif': 1});
    await t.pump();
    expect(find.byKey(const Key('titik_sesi_aktif')), findsOneWidget);
    // titik berkedip: kecerahannya berubah dari waktu ke waktu
    double terang() => t.widget<FadeTransition>(
        find.descendant(of: find.byKey(const Key('titik_sesi_aktif')), matching: find.byType(FadeTransition))).opacity.value;
    final awal = terang();
    await t.pump(const Duration(milliseconds: 400));
    expect(terang(), isNot(awal));

    sesi.perbaruiLonceng({'tindakan': 0, 'informasi': 0, 'total': 0, 'tiket_aktif': 0});
    await t.pumpAndSettle();
    expect(find.byKey(const Key('titik_sesi_aktif')), findsNothing);

    // tombol hanya untuk tab Akun: kembali ke beranda, tombol hilang
    await t.tap(find.text('Beranda').last);
    await t.pumpAndSettle();
    expect(find.text('Butuh Bantuan?'), findsNothing);

    // admin membalas tiket dari menu admin; halaman akun admin tidak memiliki tombol Butuh Bantuan
    await t.pumpWidget(AplikasiUji(sesiMasuk(ApiAkunTiruan(), pengguna: {...akun(), 'peran': 'admin'}), const HalamanAkun()));
    await t.pumpAndSettle();
    expect(find.text('Butuh Bantuan?'), findsNothing);
  });

  testWidgets('pesan singkat (SnackBar) tidak menutupi tombol Butuh Bantuan', (t) async {
    ukuranPonsel(t);
    final sesi = sesiMasuk(ApiAkunTiruan());
    await t.pumpWidget(SesiScope(sesi: sesi, child: MaterialApp(home: const ShellPetugas())));
    await t.pumpAndSettle();
    await t.tap(find.text('Akun').last);
    await t.pumpAndSettle();
    final sebelum = t.getRect(find.byType(FloatingActionButton));
    ScaffoldMessenger.of(t.element(find.byType(HalamanAkun))).showSnackBar(const SnackBar(content: Text('PIN aktif.')));
    await t.pumpAndSettle();
    final tombol = t.getRect(find.byType(FloatingActionButton));
    final pesan = t.getRect(find.byType(SnackBar));
    expect(tombol.bottom, lessThanOrEqualTo(pesan.top));
    expect(tombol.top, lessThan(sebelum.top));                   // tombol terangkat di atas pesan
  });
  testWidgets('logout tetap selesai walau token FCM tidak didapat (Firebase tidak terjangkau)', (t) async {
    final sesi = Sesi(api: ApiAkunTiruan(), push: PushMacet())..pengguna = akun();
    var selesai = false;
    sesi.keluar().then((_) => selesai = true);
    await t.pump(const Duration(seconds: 4));
    expect(selesai, isFalse);
    await t.pump(const Duration(seconds: 2));
    expect(selesai, isTrue);
    expect(sesi.masuk, isFalse);
  });
}

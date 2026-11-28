import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'api.dart';

/// Notifikasi perangkat lewat Firebase Cloud Messaging. Diganti `PushNonaktif` pada uji widget.
abstract class Push {
  /// Menyiapkan FCM: izin notifikasi, kanal Android, dan token. `daftarToken` dipanggil untuk token awal dan
  /// setiap token berganti; `saatDibuka` saat pengguna mengetuk notifikasi; `saatDiterimaDepan` saat notifikasi FCM
  /// tiba ketika aplikasi terbuka (WebSocket sedang tidak tersambung).
  Future<void> mulai({
    required Future<void> Function(String token) daftarToken,
    required void Function(Json data) saatDibuka,
    required void Function(Json data) saatDiterimaDepan,
  });

  /// Token FCM perangkat ini, atau null bila FCM tidak tersedia.
  Future<String?> token();

  /// Notifikasi perangkat diizinkan. Aplikasi wajib mendapat izin ini sebelum dapat dipakai (gerbang izin).
  Future<bool> izinNotifikasi();

  /// Menampilkan dialog izin notifikasi sistem; true bila diizinkan. Bila Android tidak lagi menampilkan dialog
  /// (pengguna sudah dua kali menolak), hasilnya false dan pengguna diarahkan ke pengaturan.
  Future<bool> mintaIzinNotifikasi();

  /// Membuka pengaturan notifikasi aplikasi ini di Android.
  Future<void> bukaPengaturanNotifikasi();
}

class PushNonaktif implements Push {
  @override
  Future<bool> izinNotifikasi() async => true;

  @override
  Future<bool> mintaIzinNotifikasi() async => true;

  @override
  Future<void> bukaPengaturanNotifikasi() async {}

  @override
  Future<void> mulai({
    required Future<void> Function(String token) daftarToken,
    required void Function(Json data) saatDibuka,
    required void Function(Json data) saatDiterimaDepan,
  }) async {}

  @override
  Future<String?> token() async => null;
}

/// FCM dengan konfigurasi android/app/google-services.json. Bila Firebase tidak dapat dimulai (misalnya berkas
/// konfigurasi tidak ada pada build pengembangan), aplikasi tetap berjalan tanpa notifikasi perangkat.
class PushFirebase implements Push {
  static const _kanal = AndroidNotificationChannel(
    'silakes_analyzer',
    'Tiket dan pemberitahuan',
    description: 'Pesan tiket layanan pelanggan, profil baru yang perlu ditinjau, dan keamanan akun',
    importance: Importance.high,
  );

  final _lokal = FlutterLocalNotificationsPlugin();
  static const _pengaturan = MethodChannel('silakes_analyzer/pengaturan');
  bool _siap = false;
  bool _dimulai = false;
  StreamSubscription<String>? _tokenBaru;
  // Permintaan izin notifikasi yang sedang berjalan. Android hanya melayani satu permintaan sekaligus, sehingga akun
  // kedua yang masuk saat dialog izin masih terbuka memakai permintaan yang sama, bukan memicu galat.
  Future<NotificationSettings>? _izin;

  Future<bool> _siapkan() async {
    if (_siap) return true;
    try {
      await Firebase.initializeApp();
      _siap = true;
    } on Exception catch (e) {
      debugPrint('Firebase tidak dapat dimulai: $e');
    }
    return _siap;
  }

  @override
  Future<void> mulai({
    required Future<void> Function(String token) daftarToken,
    required void Function(Json data) saatDibuka,
    required void Function(Json data) saatDiterimaDepan,
  }) async {
    if (!await _siapkan()) return;
    final fcm = FirebaseMessaging.instance;
    if (!_dimulai) {
      _dimulai = true;
      await _lokal.initialize(
        settings: const InitializationSettings(android: AndroidInitializationSettings('ic_notifikasi')),
        onDidReceiveNotificationResponse: (r) {
          if (r.payload != null) saatDibuka(jsonDecode(r.payload!) as Json);
        },
      );
      await _lokal
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_kanal);
      // Notifikasi yang diketuk saat aplikasi di latar belakang atau tertutup.
      FirebaseMessaging.onMessageOpenedApp.listen((m) => saatDibuka(m.data));
      final awal = await fcm.getInitialMessage();
      if (awal != null) saatDibuka(awal.data);
      // Saat aplikasi terbuka, sistem tidak menampilkan notifikasi FCM; aplikasi menampilkannya sendiri.
      FirebaseMessaging.onMessage.listen((m) {
        final n = m.notification;
        if (n != null) {
          _lokal.show(
            id: m.hashCode,
            title: n.title,
            body: n.body,
            notificationDetails: NotificationDetails(
              android: AndroidNotificationDetails(_kanal.id, _kanal.name,
                  channelDescription: _kanal.description, importance: Importance.high, priority: Priority.high),
            ),
            payload: jsonEncode(m.data),
          );
        }
        saatDiterimaDepan(m.data);
      });
    }
    try {
      await (_izin ??= fcm.requestPermission().whenComplete(() => _izin = null));
    } on Exception {
      // Izin yang ditolak atau gagal ditanyakan tidak menghalangi aplikasi; notifikasi tetap ada di lonceng.
    }
    // Layanan mengirim lewat FCM HTTP v1 dengan sasaran "token", yang membutuhkan token registrasi dari getToken.
    // API register()/onRegistered yang baru memberi ID instalasi untuk "direct send", sasaran yang berbeda.
    String? t;
    try {
      // ignore: deprecated_member_use
      t = await fcm.getToken();
    } on Exception {
      return; // misalnya jaringan ke Firebase putus; token didaftarkan lagi saat sesi berikutnya dimulai
    }
    if (t != null) await daftarToken(t);
    await _tokenBaru?.cancel();
    // ignore: deprecated_member_use
    _tokenBaru = fcm.onTokenRefresh.listen(daftarToken);
  }

  // Izin tidak bergantung pada Firebase, sehingga gerbang izin tetap berjalan walau Firebase gagal dimulai.
  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _lokal.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  // Status izin dibaca langsung lewat kanal aplikasi (MainActivity.kt): izin POST_NOTIFICATIONS dan sakelar
  // notifikasi aplikasi.
  @override
  Future<bool> izinNotifikasi() async {
    try {
      return await _pengaturan.invokeMethod<bool>('izinNotifikasi') ?? false;
    } on MissingPluginException {
      return true; // bukan Android: tidak ada gerbang izin
    }
  }

  @override
  Future<bool> mintaIzinNotifikasi() async {
    if (await izinNotifikasi()) return true;
    try {
      await _android?.requestNotificationsPermission();
    } on PlatformException {
      // dialog tidak dapat ditampilkan; pengguna diarahkan ke pengaturan
    }
    return izinNotifikasi();
  }

  @override
  Future<void> bukaPengaturanNotifikasi() async {
    try {
      await _pengaturan.invokeMethod<void>('bukaNotifikasi');
    } on PlatformException catch (e) {
      debugPrint('Pengaturan notifikasi tidak dapat dibuka: $e');
    }
  }

  @override
  Future<String?> token() async {
    if (!_siap) return null;
    try {
      // Dibatasi 5 detik: bila layanan Firebase tidak terjangkau (misalnya ponsel luring), getToken terus mencoba
      // ulang dan logout yang menunggu token ini tertahan tanpa tanda apa pun.
      // ignore: deprecated_member_use
      return await FirebaseMessaging.instance.getToken().timeout(const Duration(seconds: 5));
    } on Exception {
      return null; // termasuk TimeoutException
    }
  }
}

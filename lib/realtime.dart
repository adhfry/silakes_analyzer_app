import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'api.dart';

/// Membuka kanal WebSocket. Diganti tiruan pada uji widget.
typedef PembukaSoket = WebSocketChannel Function(Uri uri, Map<String, String> kepala);

WebSocketChannel _bukaBawaan(Uri uri, Map<String, String> kepala) =>
    // Ping protokol tiap 25 detik menjaga koneksi tetap hidup di balik nginx (batas baca 120 detik).
    IOWebSocketChannel.connect(uri, headers: kepala, pingInterval: const Duration(seconds: 25));

/// Koneksi WebSocket ke layanan (`/api/ws`) selama aplikasi terbuka dan akun masuk.
///
/// Layanan mengirim peristiwa kecil, misalnya {"jenis": "pesan_baru", "id_tiket": 3}; halaman yang terbuka lalu
/// mengambil data terbaru lewat REST API. Koneksi ditutup saat aplikasi ke latar belakang, sehingga layanan
/// beralih ke notifikasi FCM. Bila koneksi putus saat aplikasi terbuka, koneksi dicoba lagi dengan jeda bertambah
/// (2, 4, 8, sampai 30 detik).
class Realtime {
  Realtime({PembukaSoket? buka}) : _buka = buka ?? _bukaBawaan, aktif = true;

  /// Tanpa koneksi sama sekali: bawaan Sesi pada uji widget. Aplikasi sungguhan memberikan Realtime() dari main.dart.
  Realtime.nonaktif() : _buka = _bukaBawaan, aktif = false;

  final PembukaSoket _buka;
  final bool aktif;
  final _peristiwa = StreamController<Json>.broadcast();
  WebSocketChannel? _kanal;
  StreamSubscription<dynamic>? _langganan;
  Timer? _cobaLagi;
  int _jeda = 2;
  Uri? _uri;
  String? _token;

  /// Peristiwa dari layanan untuk halaman yang sedang terbuka.
  Stream<Json> get peristiwa => _peristiwa.stream;

  bool terhubung = false;

  /// Uji widget: meniru peristiwa dari layanan.
  @visibleForTesting
  void suntik(Json peristiwa) => _peristiwa.add(peristiwa);

  void sambung(Uri uri, String token) {
    if (!aktif) return;
    if (_kanal != null && _uri == uri && _token == token) return;
    putus();
    _uri = uri;
    _token = token;
    _buat();
  }

  void _buat() {
    final uri = _uri, token = _token;
    if (uri == null || token == null) return;
    _cobaLagi?.cancel();
    final WebSocketChannel kanal;
    try {
      kanal = _buka(uri, {'Authorization': 'Bearer $token'});
    } on Exception {
      _jadwalkanUlang();
      return;
    }
    _kanal = kanal;
    // Kegagalan membuka koneksi juga dilaporkan lewat stream (onError), sehingga di sini cukup diredam.
    kanal.ready.then((_) {}, onError: (_) {});
    _langganan = kanal.stream.listen(
      (data) {
        if (data is! String || data == 'pong') return;
        final Json p;
        try {
          p = jsonDecode(data) as Json;
        } on FormatException {
          return;
        }
        if (p['jenis'] == 'terhubung') {
          terhubung = true;
          _jeda = 2;
        }
        _peristiwa.add(p);
      },
      onDone: () => _terputus(kanal),
      onError: (_) => _terputus(kanal),
      cancelOnError: true,
    );
  }

  void _terputus(WebSocketChannel kanal) {
    if (!identical(kanal, _kanal)) return;
    terhubung = false;
    _kanal = null;
    _langganan = null;
    _jadwalkanUlang();
  }

  void _jadwalkanUlang() {
    if (_token == null) return;
    _cobaLagi?.cancel();
    _cobaLagi = Timer(Duration(seconds: _jeda), _buat);
    _jeda = (_jeda * 2).clamp(2, 30);
  }

  /// Menutup koneksi tanpa mencoba lagi (aplikasi ke latar belakang atau akun keluar).
  void putus() {
    _cobaLagi?.cancel();
    _cobaLagi = null;
    _token = null;
    _uri = null;
    terhubung = false;
    final kanal = _kanal;
    _kanal = null;
    _langganan?.cancel();
    _langganan = null;
    kanal?.sink.close();
    _jeda = 2;
  }
}

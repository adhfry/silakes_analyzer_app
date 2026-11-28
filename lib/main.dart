import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'halaman/admin.dart';
import 'halaman/izin.dart';
import 'halaman/kunci.dart';
import 'halaman/masuk.dart';
import 'halaman/petugas.dart';
import 'halaman/notifikasi.dart';
import 'push.dart';
import 'realtime.dart';
import 'sesi.dart';
import 'tema.dart';
import 'widget/umum.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  runApp(Aplikasi(sesi: Sesi(realtime: Realtime(), push: PushFirebase())));
}

/// Memberi akses Sesi ke seluruh halaman: `SesiScope.of(context)`.
class SesiScope extends InheritedNotifier<Sesi> {
  const SesiScope({super.key, required Sesi sesi, required super.child}) : super(notifier: sesi);
  static Sesi of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SesiScope>()!.notifier!;
}

class Aplikasi extends StatefulWidget {
  const Aplikasi({super.key, required this.sesi});
  final Sesi sesi;

  @override
  State<Aplikasi> createState() => _AplikasiState();
}

class _AplikasiState extends State<Aplikasi> with WidgetsBindingObserver {
  late final Future<void> _awal = _mulai();
  DateTime? _diLatarSejak;
  final _navigator = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.sesi.addListener(_cekTautan);
  }

  @override
  void dispose() {
    widget.sesi.removeListener(_cekTautan);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Notifikasi perangkat yang diketuk dibuka setelah akun masuk dan layar kunci terbuka.
  void _cekTautan() {
    final s = widget.sesi;
    if (!s.masuk || s.terkunci || s.tautanDiminta == null) return;
    final tautan = s.ambilTautan();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final nav = _navigator.currentState;
      if (nav != null) bukaTautan(nav, s, tautan);
    });
  }

  /// Kembali dari latar belakang lebih dari satu menit: aplikasi dikunci lagi bila PIN aktif.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _diLatarSejak ??= DateTime.now();
      // WebSocket ditutup di latar belakang; layanan beralih ke notifikasi FCM.
      widget.sesi.keLatar();
    } else if (state == AppLifecycleState.resumed) {
      if (_diLatarSejak != null) widget.sesi.kunciBila(DateTime.now().difference(_diLatarSejak!));
      _diLatarSejak = null;
      widget.sesi.keDepan();
    }
  }

  /// Durasi minimum splash dihitung setelah bingkai pertama tampil, bukan sejak widget dibuat,
  /// agar splash tetap terlihat pada perangkat yang lambat saat aplikasi pertama kali dibuka.
  Future<void> _mulai() async {
    await WidgetsBinding.instance.endOfFrame;
    await Future.wait([
      widget.sesi.muat(),
      Future.delayed(const Duration(milliseconds: 1200)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return SesiScope(
      sesi: widget.sesi,
      child: MaterialApp(
        title: 'SiLAKES Analyzer',
        navigatorKey: _navigator,
        debugShowCheckedModeBanner: false,
        theme: buatTema(),
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        // Layar kunci menutupi seluruh navigator, termasuk halaman dan dialog yang sedang terbuka. Isi aplikasi tetap
        // hidup di bawahnya (unggahan atau isian tidak hilang), tetapi tidak tampil dan tidak dibacakan pembaca layar.
        builder: (context, anak) => ListenableBuilder(
          listenable: widget.sesi,
          builder: (context, _) {
            final terkunci = widget.sesi.terkunci;
            return Stack(children: [
              Offstage(
                offstage: terkunci,
                child: ExcludeSemantics(excluding: terkunci, child: TickerMode(enabled: !terkunci, child: anak!)),
              ),
              // Navigator sendiri agar dialog dan tooltip layar kunci memiliki Overlay.
              // HeroControllerScope.none: HeroController aplikasi hanya boleh dipakai satu Navigator.
              if (terkunci)
                HeroControllerScope.none(
                  child: Navigator(onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => const HalamanKunci())),
                ),
            ]);
          },
        ),
        home: FutureBuilder(
          future: _awal,
          builder: (context, s) {
            if (s.connectionState != ConnectionState.done) return const HalamanSplash();
            // Notifikasi wajib diizinkan sebelum halaman masuk dan seluruh isi aplikasi.
            return GerbangIzin(
              push: widget.sesi.push,
              child: ListenableBuilder(
                listenable: widget.sesi,
                builder: (context, _) {
                  if (!widget.sesi.masuk) return const HalamanMasuk();
                  return widget.sesi.admin ? const ShellAdmin() : const ShellPetugas();
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Splash screen sesuai wireframe (a): logo, nama aplikasi, keterangan, dan indikator pemuatan.
class HalamanSplash extends StatelessWidget {
  const HalamanSplash({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Warna.permukaan,
      body: SafeArea(
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Logo(ukuran: 120),
            const SizedBox(height: 18),
            const Text('SiLAKES Analyzer', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: Warna.brand900)),
            const SizedBox(height: 6),
            const Text('Deteksi Anomali Pra-Analitik\nLaboratorium Klinis',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: Warna.bodyLemah, height: 1.4)),
            const SizedBox(height: 36),
            SizedBox(
              width: 180,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: const LinearProgressIndicator(minHeight: 8, color: Warna.brand700, backgroundColor: Warna.brand50),
              ),
            ),
            const SizedBox(height: 10),
            const Text('Memuat aplikasi...', style: TextStyle(fontSize: 13, color: Warna.bodyLemah)),
          ]),
        ),
      ),
    );
  }
}

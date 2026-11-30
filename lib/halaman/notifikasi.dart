import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart' as fmt;
import '../main.dart';
import '../sesi.dart';
import '../tema.dart';
import '../widget/umum.dart';
import 'issue.dart';
import 'pesan_admin.dart';
import 'tiket.dart';

/// Membuka tujuan notifikasi: obrolan tiket, atau tab tertentu di menu utama.
void bukaTautan(NavigatorState navigator, Sesi sesi, Json? tautan) {
  if (tautan == null) return;
  final tiket = tautan['tiket'];
  if (tiket is int) {
    // Bila obrolan tiket itu sedang terbuka, pesan barunya sudah tampil lewat WebSocket; halaman tidak ditumpuk.
    if (!HalamanObrolanTiket.sedangTerbuka(tiket)) {
      navigator.push(MaterialPageRoute(builder: (_) => HalamanObrolanTiket(idTiket: tiket)));
    }
    return;
  }
  final issue = tautan['issue'];
  if (issue is int) {
    navigator.push(MaterialPageRoute(builder: (_) => HalamanIssue(idTiket: issue)));
    return;
  }
  final pesanAdmin = tautan['pesan_admin'];
  if (pesanAdmin is int) {
    final petugas = tautan['petugas'];
    navigator.push(
      MaterialPageRoute(
        builder: (_) => HalamanRincianPesanAdmin(idPesan: pesanAdmin, idPetugas: petugas is int ? petugas : null),
      ),
    );
    return;
  }
  final halaman = tautan['halaman'];
  if (halaman is String) {
    navigator.popUntil((r) => r.isFirst);
    sesi.mintaTab(halaman);
  }
}

/// Lonceng di kepala halaman utama, dengan jumlah notifikasi yang belum dibaca.
class TombolLonceng extends StatelessWidget {
  const TombolLonceng({super.key});

  @override
  Widget build(BuildContext context) {
    final n = (SesiScope.of(context).belumDibaca['total'] as int?) ?? 0;
    return IconButton(
      tooltip: n == 0 ? 'Notifikasi' : 'Notifikasi, $n belum dibaca',
      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HalamanNotifikasi())),
      icon: Badge(
        isLabelVisible: n > 0,
        label: Text(n > 99 ? '99+' : '$n', style: const TextStyle(fontWeight: FontWeight.w700)),
        backgroundColor: Warna.tandaMerah,
        child: const Icon(Icons.notifications_none, size: 28, color: Warna.brand700),
      ),
    );
  }
}

const _ikonJenis = {
  'tiket_baru': Icons.confirmation_number_outlined,
  'pesan_tiket': Icons.chat_bubble_outline,
  'status_tiket': Icons.flag_outlined,
  'profil_perlu_ditinjau': Icons.fact_check_outlined,
  'keamanan_akun': Icons.shield_outlined,
  'akun_aktif': Icons.person_add_alt_outlined,
  'komentar_issue': Icons.forum_outlined,
  'balasan_komentar': Icons.reply,
  'pesan_admin': Icons.campaign_outlined,
  'balasan_pesan_admin': Icons.mark_chat_read_outlined,
};

String waktuRelatif(String iso, [DateTime? kini]) {
  final w = DateTime.parse(iso);
  final selisih = (kini ?? DateTime.now()).difference(w);
  if (selisih.inMinutes < 1) return 'baru saja';
  if (selisih.inMinutes < 60) return '${selisih.inMinutes} menit lalu';
  if (selisih.inHours < 24) return '${selisih.inHours} jam lalu';
  return fmt.waktu(iso);
}

/// Pusat notifikasi: dua kelompok ("Perlu tindakan" dan "Informasi"), tanda belum dibaca, dan tandai semua dibaca.
class HalamanNotifikasi extends StatefulWidget {
  const HalamanNotifikasi({super.key});

  @override
  State<HalamanNotifikasi> createState() => _HalamanNotifikasiState();
}

class _HalamanNotifikasiState extends State<HalamanNotifikasi> {
  String _kelompok = 'tindakan';
  List<Json>? _data;
  String? _galat;
  bool _memuat = false;
  StreamSubscription<Json>? _langganan;
  bool _awal = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_awal) {
      _awal = false;
      _langganan = SesiScope.of(context).realtime.peristiwa.listen((p) {
        if (p['jenis'] == 'notifikasi') _muat();
      });
      _muat();
    }
  }

  @override
  void dispose() {
    _langganan?.cancel();
    super.dispose();
  }

  Future<void> _muat() async {
    final sesi = SesiScope.of(context);
    setState(() {
      _memuat = true;
      _galat = null;
    });
    try {
      final d = await sesi.api.notifikasi(kelompok: _kelompok);
      if (!mounted) return;
      sesi.perbaruiLonceng(d['belum_dibaca'] as Json);
      setState(() => _data = (d['data'] as List).cast<Json>());
    } on ApiGalat catch (e) {
      if (mounted) setState(() => _galat = e.pesan);
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Future<void> _buka(Json n) async {
    final sesi = SesiScope.of(context);
    final navigator = Navigator.of(context);
    if (n['dibaca_pada'] == null) {
      try {
        final d = await sesi.api.bacaNotifikasi(n['id_notifikasi'] as int);
        sesi.perbaruiLonceng(d['belum_dibaca'] as Json);
      } on ApiGalat {
        // tetap dibuka; tanda baca dicoba lagi saat dimuat ulang
      }
    }
    if (!mounted) return;
    bukaTautan(navigator, sesi, n['tautan'] as Json?);
    await _muat();
  }

  Future<void> _bacaSemua() async {
    final sesi = SesiScope.of(context);
    try {
      final d = await sesi.api.bacaSemuaNotifikasi(kelompok: _kelompok);
      sesi.perbaruiLonceng(d['belum_dibaca'] as Json);
      await _muat();
    } on ApiGalat catch (e) {
      if (mounted) pesan(context, e.pesan, galat: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final jumlah = SesiScope.of(context).belumDibaca;
    final belum = (jumlah[_kelompok] as int?) ?? 0;
    Widget isi;
    if (_data == null && _galat != null) {
      isi = Kondisi.galat(pesan: _galat!, onTombol: _muat);
    } else if (_data == null) {
      isi = const Kondisi.memuat(pesan: 'Memuat notifikasi...');
    } else if (_data!.isEmpty) {
      isi = Kondisi.kosong(
        judul: _kelompok == 'tindakan' ? 'Tidak ada yang perlu ditindaklanjuti' : 'Belum ada informasi',
        pesan: _kelompok == 'tindakan'
            ? 'Tiket, pesan dari admin atau petugas, dan profil baru yang perlu ditinjau akan muncul di sini.'
            : 'Pemberitahuan admin, balasan tiket dan komentar issue, serta keamanan akun akan muncul di sini.',
      );
    } else {
      isi = Column(children: [for (final n in _data!) _BarisNotifikasi(n, onTap: () => _buka(n))]);
    }
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: Warna.brand700,
          onRefresh: _muat,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              const KepalaSub('Notifikasi'),
              const JudulHalaman(
                'Notifikasi',
                'Tiket, pesan admin, issue, profil yang perlu ditinjau, dan keamanan akun.',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        PilFilter(
                          label: 'Perlu tindakan',
                          jumlah: jumlah['tindakan'],
                          dipilih: _kelompok == 'tindakan',
                          onPilih: () {
                            setState(() => _kelompok = 'tindakan');
                            _muat();
                          },
                        ),
                        PilFilter(
                          label: 'Informasi',
                          jumlah: jumlah['informasi'],
                          dipilih: _kelompok == 'informasi',
                          onPilih: () {
                            setState(() => _kelompok = 'informasi');
                            _muat();
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            belum == 0 ? 'Semua sudah dibaca' : '$belum belum dibaca',
                            style: const TextStyle(fontSize: 13, color: Warna.bodyLemah),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: belum == 0 ? null : _bacaSemua,
                          style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                          icon: const Icon(Icons.done_all),
                          label: const Text('Tandai semua dibaca'),
                        ),
                      ],
                    ),
                    SizedBox(
                      height: 3,
                      child: _memuat && _data != null ? const LinearProgressIndicator(color: Warna.brand700) : null,
                    ),
                  ],
                ),
              ),
              Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), child: isi),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarisNotifikasi extends StatelessWidget {
  const _BarisNotifikasi(this.n, {required this.onTap});
  final Json n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final belum = n['dibaca_pada'] == null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        label: '${belum ? 'Belum dibaca. ' : ''}${n['judul']}. ${n['isi']}',
        excludeSemantics: true,
        child: Material(
          color: belum ? Warna.brand50 : Warna.permukaan,
          borderRadius: BorderRadius.circular(radius),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(radius),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(color: belum ? Warna.brand700 : Warna.garis),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(_ikonJenis[n['jenis']] ?? Icons.notifications_none, color: Warna.brand700),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          n['judul'] as String,
                          style: TextStyle(fontSize: 15, fontWeight: belum ? FontWeight.w700 : FontWeight.w500),
                        ),
                        const SizedBox(height: 2),
                        Text(n['isi'] as String, style: const TextStyle(fontSize: 13, color: Warna.body)),
                        const SizedBox(height: 4),
                        Text(
                          waktuRelatif(n['dibuat_pada'] as String),
                          style: const TextStyle(fontSize: 12, color: Warna.bodyLemah),
                        ),
                      ],
                    ),
                  ),
                  // Titik menandai keadaan nyata: notifikasi belum dibaca. Tidak berkedip.
                  if (belum)
                    Container(
                      width: 10,
                      height: 10,
                      margin: const EdgeInsets.only(top: 6, left: 8),
                      decoration: const BoxDecoration(color: Warna.brand700, shape: BoxShape.circle),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

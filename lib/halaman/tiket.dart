import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart' as fmt;
import '../main.dart';
import '../tema.dart';
import '../widget/isian.dart';
import '../widget/umum.dart';
import 'issue.dart';

const labelKategori = {'saran': 'Saran', 'kritik': 'Kritik', 'bug': 'Laporan bug', 'lainnya': 'Lainnya'};
const labelStatusTiket = {'baru': 'Baru', 'diproses': 'Diproses', 'selesai': 'Selesai'};
const _peristiwaTiket = {'tiket', 'pesan_baru', 'pesan_diubah', 'pesan_ditarik', 'pesan_dilihat', 'status_tiket'};

/// Lencana status tiket: Baru terisi biru (perlu diambil admin), Diproses bergaris, Selesai bergaris dengan centang.
class LencanaTiket extends StatelessWidget {
  const LencanaTiket(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) => Lencana(
    status == 'selesai' ? '✓ ${labelStatusTiket[status]}' : labelStatusTiket[status] ?? status,
    isi: status == 'baru',
  );
}

/// Daftar tiket layanan pelanggan. Petugas melihat tiketnya sendiri dan dapat membuat tiket; admin melihat semua
/// tiket. Daftar dimuat ulang otomatis saat ada pesan atau perubahan status (WebSocket).
class HalamanDaftarTiket extends StatefulWidget {
  const HalamanDaftarTiket({super.key});

  @override
  State<HalamanDaftarTiket> createState() => _HalamanDaftarTiketState();
}

class _HalamanDaftarTiketState extends State<HalamanDaftarTiket> {
  String _status = '';
  // Tab Issue Pegawai: petugas melihatnya lebih dulu agar dapat mencari issue serupa sebelum membuat tiket.
  bool? _lihatIssue;
  Json? _data;
  String? _galat;
  bool _memuat = false;
  int _nomor = 0;
  StreamSubscription<Json>? _langganan;
  bool _awal = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_awal) {
      _awal = false;
      _langganan = SesiScope.of(context).realtime.peristiwa.listen((p) {
        if (_peristiwaTiket.contains(p['jenis'])) _muat();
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
    final nomor = ++_nomor;
    setState(() {
      _memuat = true;
      _galat = null;
    });
    try {
      final d = await SesiScope.of(context).api.daftarTiket(status: _status);
      if (mounted && nomor == _nomor) setState(() => _data = d);
    } on ApiGalat catch (e) {
      if (mounted && nomor == _nomor) setState(() => _galat = e.pesan);
    } finally {
      if (mounted && nomor == _nomor) setState(() => _memuat = false);
    }
  }

  Future<void> _buat() async {
    final id = await Navigator.push<int>(context, MaterialPageRoute(builder: (_) => const FormTiket()));
    if (id == null || !mounted) return;
    await _muat();
    if (!mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => HalamanObrolanTiket(idTiket: id)));
    if (mounted) await _muat();
  }

  Future<void> _buka(int id) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => HalamanObrolanTiket(idTiket: id)));
    if (mounted) await _muat();
  }

  @override
  Widget build(BuildContext context) {
    final admin = SesiScope.of(context).admin;
    final lihatIssue = _lihatIssue ?? !admin;
    final d = _data;
    final daftar = ((d?['data'] as List?) ?? const []).cast<Json>();
    final jumlah = (d?['jumlah_status'] as Json?) ?? const {};
    Widget isi;
    if (d == null && _galat != null) {
      isi = Kondisi.galat(pesan: _galat!, onTombol: _muat);
    } else if (d == null) {
      isi = const Kondisi.memuat(pesan: 'Memuat tiket...');
    } else if (daftar.isEmpty) {
      isi = Kondisi.kosong(
        judul: _status.isEmpty ? 'Belum ada tiket' : 'Tidak ada tiket ${labelStatusTiket[_status]!.toLowerCase()}',
        pesan: admin
            ? 'Tiket dari petugas laboratorium akan muncul di sini.'
            : 'Kirim saran, kritik, atau laporan bug kepada admin dengan tombol Buat Tiket.',
      );
    } else {
      isi = Column(
        children: [
          for (final t in daftar)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _KartuTiket(t, admin: admin, onTap: () => _buka(t['id_tiket'] as int)),
            ),
        ],
      );
    }
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: Warna.brand700,
          onRefresh: _muat,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              const KepalaSub('Layanan Pelanggan'),
              JudulHalaman(
                'Layanan Pelanggan',
                admin ? 'Tiket saran, kritik, dan laporan bug dari petugas. Balas dan perbarui statusnya.' : 'Cari issue serupa dari pegawai lain, atau sampaikan saran, kritik, dan laporan bug kepada admin.',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: [
                        for (final issue in admin ? [false, true] : [true, false])
                          ButtonSegment(
                            value: issue,
                            icon: Icon(issue ? Icons.forum_outlined : Icons.confirmation_number_outlined),
                            label: Text(issue ? 'Issue Pegawai' : (admin ? 'Tiket' : 'Tiket Saya')),
                          ),
                      ],
                      selected: {lihatIssue},
                      onSelectionChanged: (v) => setState(() => _lihatIssue = v.first),
                    ),
                    const SizedBox(height: 14),
                    if (lihatIssue)
                      const BagianIssue()
                    else ...[
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final s in ['', 'baru', 'diproses', 'selesai'])
                            PilFilter(
                              label: s.isEmpty ? 'Semua' : labelStatusTiket[s]!,
                              jumlah: jumlah[s.isEmpty ? 'semua' : s],
                              dipilih: _status == s,
                              onPilih: () {
                                setState(() => _status = s);
                                _muat();
                              },
                            ),
                        ],
                      ),
                      SizedBox(
                        height: 12,
                        child: _memuat && d != null
                            ? const Center(child: LinearProgressIndicator(color: Warna.brand700))
                            : null,
                      ),
                      if (!admin) ...[
                        FilledButton.icon(
                          onPressed: _buat,
                          icon: const Icon(Icons.add),
                          label: const Text('Buat Tiket'),
                        ),
                        const SizedBox(height: 12),
                      ],
                      isi,
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KartuTiket extends StatelessWidget {
  const _KartuTiket(this.t, {required this.admin, required this.onTap});
  final Json t;
  final bool admin;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final belum = t['belum_dibaca'] as int;
    final terakhir = t['pesan_terakhir'] as Json?;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: Kartu(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t['judul'] as String,
                      style: TextStyle(fontSize: 16, fontWeight: belum > 0 ? FontWeight.w800 : FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${admin ? '${(t['pembuat'] as Json)['nama']} · ' : ''}#${t['id_tiket']} · '
                      '${fmt.waktu(t['diperbarui_pada'] as String)}',
                      style: const TextStyle(fontSize: 13, color: Warna.bodyLemah),
                    ),
                    if (terakhir != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        '${terakhir['dari_saya'] == true ? 'Anda: ' : ''}${terakhir['isi']}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, color: Warna.body),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        LencanaTiket(t['status'] as String),
                        Lencana(labelKategori[t['kategori']] ?? '${t['kategori']}'),
                      ],
                    ),
                  ],
                ),
              ),
              if (belum > 0)
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: Warna.brand700, borderRadius: BorderRadius.circular(99)),
                  child: Text(
                    '$belum',
                    semanticsLabel: '$belum pesan belum dibaca',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Form tiket baru: kategori, judul, dan pesan pertama. Mengembalikan id tiket yang dibuat.
class FormTiket extends StatefulWidget {
  const FormTiket({super.key});

  @override
  State<FormTiket> createState() => _FormTiketState();
}

class _FormTiketState extends State<FormTiket> {
  final _form = GlobalKey<FormState>();
  final _judul = TextEditingController();
  final _isi = TextEditingController();
  String? _kategori;
  bool _proses = false;
  bool _sudahDicoba = false;

  bool get _berubah => _kategori != null || _judul.text.isNotEmpty || _isi.text.isNotEmpty;

  @override
  void dispose() {
    _judul.dispose();
    _isi.dispose();
    super.dispose();
  }

  void _reset() {
    _form.currentState!.reset();
    _judul.clear();
    _isi.clear();
    setState(() {
      _kategori = null;
      _sudahDicoba = false;
    });
  }

  Future<void> _kirim() async {
    if (!_sudahDicoba) setState(() => _sudahDicoba = true);
    final sah = _form.currentState!.validate();
    if (!sah || _kategori == null) return;
    setState(() => _proses = true);
    try {
      final t = await SesiScope.of(context).api.buatTiket(_kategori!, _judul.text.trim(), _isi.text.trim());
      if (!mounted) return;
      pesan(context, 'Tiket terkirim ke admin.');
      Navigator.pop(context, t['id_tiket'] as int);
    } on ApiGalat catch (e) {
      if (mounted) pesan(context, e.pesan, galat: true);
    } finally {
      if (mounted) setState(() => _proses = false);
    }
  }

  Future<void> _konfirmasiKeluar() async {
    final buang = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Buang tiket ini?'),
        content: const Text('Isian tiket yang belum dikirim akan hilang.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Lanjut mengisi')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Warna.galatTeks),
            child: const Text('Buang'),
          ),
        ],
      ),
    );
    if (buang == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_berubah || _proses,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _konfirmasiKeluar();
      },
      child: Scaffold(
        body: SafeArea(
          child: Form(
            key: _form,
            autovalidateMode: _sudahDicoba ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
            onChanged: () => setState(() {}),
            child: ListView(
              children: [
                const KepalaSub('Buat Tiket'),
                const JudulHalaman('Buat Tiket', 'Tiket dikirim ke admin. Balasan admin muncul di tiket dan lonceng.'),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const LabelIsian('Kategori'),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final e in labelKategori.entries)
                            PilFilter(
                              label: e.value,
                              dipilih: _kategori == e.key,
                              onPilih: () => setState(() => _kategori = e.key),
                            ),
                        ],
                      ),
                      if (_sudahDicoba && _kategori == null)
                        const Padding(
                          padding: EdgeInsets.only(top: 6, left: 12),
                          child: Text(
                            'Pilih salah satu kategori.',
                            style: TextStyle(fontSize: 12, color: Warna.galatTeks),
                          ),
                        ),
                      const SizedBox(height: 16),
                      IsianBerlabel(
                        'Judul',
                        child: TextFormField(
                          controller: _judul,
                          maxLength: 100,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            hintText: 'Ringkas, misalnya: Grafik tren tidak muncul',
                            counterText: '',
                          ),
                          validator: (v) => (v ?? '').trim().length < 3 ? 'Judul paling sedikit 3 karakter.' : null,
                        ),
                      ),
                      const SizedBox(height: 14),
                      IsianBerlabel(
                        'Pesan',
                        child: TextFormField(
                          controller: _isi,
                          minLines: 4,
                          maxLines: 8,
                          maxLength: 2000,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            hintText: 'Ceritakan detailnya: apa yang terjadi, di halaman mana, dan kapan',
                          ),
                          validator: (v) => (v ?? '').trim().isEmpty ? 'Pesan wajib diisi.' : null,
                        ),
                      ),
                      const SizedBox(height: 8),
                      BarisReset(
                        adaWajib: false,
                        onReset: _proses || !_berubah ? null : _reset,
                        keteranganReset: 'Kosongkan kategori, judul, dan pesan',
                      ),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: _proses ? null : _kirim,
                        icon: _proses
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                              )
                            : const Icon(Icons.send),
                        label: const Text('Kirim Tiket'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Obrolan di dalam tiket, dua arah dan realtime. Pesan sendiri yang belum dilihat penerima dapat diubah atau
/// ditarik dengan menekan lama gelembung pesan. Admin dapat mengubah status tiket.
class HalamanObrolanTiket extends StatefulWidget {
  const HalamanObrolanTiket({super.key, required this.idTiket});
  final int idTiket;

  static final _terbuka = <int>{};

  /// Obrolan tiket ini sedang terbuka; notifikasi tiket yang sama tidak membuka halaman kedua.
  static bool sedangTerbuka(int idTiket) => _terbuka.contains(idTiket);

  @override
  State<HalamanObrolanTiket> createState() => _HalamanObrolanTiketState();
}

class _HalamanObrolanTiketState extends State<HalamanObrolanTiket> {
  Json? _data;
  String? _galat;
  final _isi = TextEditingController();
  Json? _diubah; // pesan yang sedang diubah
  bool _mengirim = false;
  int _nomor = 0;
  StreamSubscription<Json>? _langganan;
  bool _awal = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_awal) {
      _awal = false;
      _langganan = SesiScope.of(context).realtime.peristiwa.listen((p) {
        if (_peristiwaTiket.contains(p['jenis']) && p['id_tiket'] == widget.idTiket) _muat();
      });
      _muat();
    }
  }

  @override
  void initState() {
    super.initState();
    HalamanObrolanTiket._terbuka.add(widget.idTiket);
  }

  @override
  void dispose() {
    HalamanObrolanTiket._terbuka.remove(widget.idTiket);
    _langganan?.cancel();
    _isi.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    final nomor = ++_nomor;
    final sesi = SesiScope.of(context);
    try {
      final d = await sesi.api.tiket(widget.idTiket);
      if (!mounted || nomor != _nomor) return;
      setState(() {
        _data = d;
        _galat = null;
      });
      // Membuka tiket menandai notifikasi tiket ini terbaca.
      sesi.segarkanLonceng();
    } on ApiGalat catch (e) {
      if (mounted && nomor == _nomor) setState(() => _galat = e.pesan);
    }
  }

  Future<void> _kirim() async {
    final teks = _isi.text.trim();
    if (teks.isEmpty || _mengirim) return;
    final api = SesiScope.of(context).api;
    setState(() => _mengirim = true);
    try {
      final ubah = _diubah;
      if (ubah == null) {
        await api.kirimPesan(widget.idTiket, teks);
      } else {
        await api.ubahPesan(widget.idTiket, ubah['id_pesan'] as int, teks);
      }
      _isi.clear();
      setState(() => _diubah = null);
      await _muat();
    } on ApiGalat catch (e) {
      if (mounted) pesan(context, e.pesan, galat: true);
      await _muat();
    } finally {
      if (mounted) setState(() => _mengirim = false);
    }
  }

  Future<void> _menuPesan(Json m) async {
    final pilihan = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Text(
                'Pesan Anda',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Warna.brand900),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Pesan hanya dapat diubah atau ditarik sebelum dilihat penerima.',
                style: TextStyle(fontSize: 13, color: Warna.bodyLemah),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Ubah pesan'),
              onTap: () => Navigator.pop(context, 'ubah'),
            ),
            ListTile(
              leading: const Icon(Icons.undo, color: Warna.galatTeks),
              title: const Text('Tarik pesan', style: TextStyle(color: Warna.galatTeks)),
              onTap: () => Navigator.pop(context, 'tarik'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || pilihan == null) return;
    if (pilihan == 'ubah') {
      setState(() => _diubah = m);
      _isi.text = m['isi'] as String;
      return;
    }
    final ya = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tarik pesan ini?'),
        content: const Text('Pesan hilang dari obrolan dan penerima melihat tulisan "Pesan ditarik".'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Warna.galatTeks),
            child: const Text('Tarik'),
          ),
        ],
      ),
    );
    if (ya != true || !mounted) return;
    try {
      await SesiScope.of(context).api.tarikPesan(widget.idTiket, m['id_pesan'] as int);
      if (mounted) pesan(context, 'Pesan ditarik.');
    } on ApiGalat catch (e) {
      if (mounted) pesan(context, e.pesan, galat: true);
    }
    await _muat();
  }

  Future<void> _ubahStatus(String status) async {
    if (status == 'selesai') {
      final ya = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Tandai tiket selesai?'),
          content: const Text('Petugas tidak dapat mengirim pesan lagi sampai tiket dibuka kembali.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Tandai selesai')),
          ],
        ),
      );
      if (ya != true || !mounted) return;
    }
    try {
      await SesiScope.of(context).api.ubahStatusTiket(widget.idTiket, status);
      if (mounted) pesan(context, 'Status tiket: ${labelStatusTiket[status]}.');
    } on ApiGalat catch (e) {
      if (mounted) pesan(context, e.pesan, galat: true);
    }
    await _muat();
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    if (d == null) {
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const KepalaSub('Tiket'),
              Expanded(
                child: _galat != null
                    ? Kondisi.galat(pesan: _galat!, onTombol: _muat)
                    : const Kondisi.memuat(pesan: 'Memuat tiket...'),
              ),
            ],
          ),
        ),
      );
    }
    final t = d['tiket'] as Json;
    final pesanTiket = (d['pesan'] as List).cast<Json>();
    final admin = SesiScope.of(context).admin;
    final selesai = t['status'] == 'selesai';
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            KepalaSub('Tiket #${t['id_tiket']}'),
            Expanded(
              child: RefreshIndicator(
                color: Warna.brand700,
                onRefresh: _muat,
                // Daftar terbalik: pesan terbaru selalu tampil di bawah, dekat bilah ketik, tanpa perlu menggulir.
                child: ListView(
                  reverse: true,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  children: [
                    for (final m in pesanTiket.reversed)
                      _Gelembung(m, onTekanLama: m['dapat_diubah'] == true ? () => _menuPesan(m) : null),
                    const SizedBox(height: 12),
                    _kepalaTiket(t, admin),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            ),
            if (selesai)
              Container(
                width: double.infinity,
                color: Warna.latar,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Text(
                  admin
                      ? 'Tiket selesai. Ubah status ke Diproses untuk membuka kembali percakapan.'
                      : 'Tiket selesai. Buat tiket baru bila ada hal lain.',
                  style: const TextStyle(fontSize: 13, color: Warna.bodyLemah),
                ),
              )
            else
              _bilahKetik(admin),
          ],
        ),
      ),
    );
  }

  Widget _kepalaTiket(Json t, bool admin) => Kartu(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t['judul'] as String,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Warna.brand900),
        ),
        const SizedBox(height: 4),
        Text(
          'Dari ${(t['pembuat'] as Json)['nama']} · ${fmt.waktu(t['dibuat_pada'] as String)}',
          style: const TextStyle(fontSize: 13, color: Warna.bodyLemah),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [LencanaTiket(t['status'] as String), Lencana(labelKategori[t['kategori']] ?? '${t['kategori']}')],
        ),
        if (admin) ...[
          const SizedBox(height: 12),
          const Text('Status tiket', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          SegmentedButton<String>(
            segments: [for (final e in labelStatusTiket.entries) ButtonSegment(value: e.key, label: Text(e.value))],
            selected: {t['status'] as String},
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
              selectedBackgroundColor: Warna.brand50,
              selectedForegroundColor: Warna.brand700,
              foregroundColor: Warna.body,
              side: const BorderSide(color: Warna.garis),
              minimumSize: const Size.fromHeight(44),
            ),
            onSelectionChanged: (s) => _ubahStatus(s.first),
          ),
        ],
      ],
    ),
  );

  Widget _bilahKetik(bool admin) => Container(
    decoration: const BoxDecoration(
      color: Warna.permukaan,
      border: Border(top: BorderSide(color: Warna.garis)),
    ),
    padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_diubah != null)
          Row(
            children: [
              const Icon(Icons.edit_outlined, size: 18, color: Warna.brand700),
              const SizedBox(width: 6),
              const Expanded(
                child: Text('Mengubah pesan', style: TextStyle(fontSize: 13, color: Warna.brand700)),
              ),
              IconButton(
                tooltip: 'Batal mengubah',
                onPressed: () {
                  _isi.clear();
                  setState(() => _diubah = null);
                },
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _isi,
                minLines: 1,
                maxLines: 5,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: admin ? 'Tulis balasan untuk petugas' : 'Tulis pesan untuk admin',
                  counterText: '',
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton.filled(
              tooltip: _diubah == null ? 'Kirim pesan' : 'Simpan perubahan',
              onPressed: _mengirim || _isi.text.trim().isEmpty ? null : _kirim,
              style: IconButton.styleFrom(backgroundColor: Warna.brand700, minimumSize: const Size(48, 48)),
              icon: _mengirim
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                    )
                  : Icon(_diubah == null ? Icons.send : Icons.check, color: Colors.white),
            ),
          ],
        ),
      ],
    ),
  );
}

/// Satu pesan. Pesan sendiri di kanan (biru), pesan pihak lain di kiri (putih). Di bawah pesan sendiri tampil
/// "Terkirim" atau "Dilihat" beserta waktunya.
class _Gelembung extends StatelessWidget {
  const _Gelembung(this.m, {this.onTekanLama});
  final Json m;
  final VoidCallback? onTekanLama;

  @override
  Widget build(BuildContext context) {
    final saya = m['milik_saya'] == true;
    final ditarik = m['ditarik'] == true;
    final pengirim = m['pengirim'] as Json;
    final latar = ditarik ? Warna.latar : (saya ? Warna.brand700 : Warna.permukaan);
    final warnaTeks = ditarik ? Warna.bodyLemah : (saya ? Colors.white : Warna.body);
    final status = <String>[
      fmt.jam(m['dikirim_pada'] as String),
      if (m['diubah'] == true && !ditarik) 'diubah',
      if (saya && !ditarik) m['dilihat_pada'] == null ? 'Terkirim' : 'Dilihat ${fmt.jam(m['dilihat_pada'] as String)}',
    ].join(' · ');
    return Align(
      alignment: saya ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: saya ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              if (!saya)
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 2),
                  child: Text(
                    '${pengirim['nama']}${pengirim['sisi'] == 'admin' ? ' (admin)' : ''}',
                    style: const TextStyle(fontSize: 12, color: Warna.bodyLemah, fontWeight: FontWeight.w600),
                  ),
                ),
              Semantics(
                onLongPressHint: onTekanLama == null ? null : 'ubah atau tarik pesan',
                child: GestureDetector(
                  onLongPress: onTekanLama,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: latar,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(14),
                        topRight: const Radius.circular(14),
                        bottomLeft: Radius.circular(saya ? 14 : 4),
                        bottomRight: Radius.circular(saya ? 4 : 14),
                      ),
                      border: saya && !ditarik ? null : Border.all(color: Warna.garis),
                    ),
                    child: ditarik
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.block, size: 16, color: Warna.bodyLemah),
                              const SizedBox(width: 6),
                              Text(
                                'Pesan ditarik',
                                style: TextStyle(fontStyle: FontStyle.italic, color: warnaTeks),
                              ),
                            ],
                          )
                        : Text(m['isi'] as String, style: TextStyle(fontSize: 15, color: warnaTeks, height: 1.35)),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 3, left: 4, right: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (saya && !ditarik) ...[
                      Icon(
                        m['dilihat_pada'] == null ? Icons.done : Icons.done_all,
                        size: 14,
                        color: m['dilihat_pada'] == null ? Warna.bodyLemah : Warna.amanTeks,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Text(status, style: const TextStyle(fontSize: 11, color: Warna.bodyLemah)),
                  ],
                ),
              ),
              if (onTekanLama != null)
                const Padding(
                  padding: EdgeInsets.only(top: 1, right: 4),
                  child: Text(
                    'Tekan lama untuk mengubah atau menarik',
                    style: TextStyle(fontSize: 11, color: Warna.bodyLemah),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

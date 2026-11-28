import 'dart:async';
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart' as fmt;
import '../main.dart';
import '../tema.dart';
import '../widget/berkas.dart';
import '../widget/isian.dart';
import '../widget/umum.dart';
import 'petugas.dart' show bukaDetail;

const labelPola = {'tertukar': 'Indikasi WBIT', 'pengenceran': 'Indikasi pengenceran'};
const keteranganPola = {
  'tertukar': 'Pola menyerupai sampel tertukar (wrong blood in tube)',
  'pengenceran': 'Kadar panel turun bersamaan, menyerupai sampel terencerkan',
};
const labelKeputusanDasbor = {...fmt.labelKeputusan, 'belum': 'Belum ditindaklanjuti'};
const _labelStatusFilter = {'': 'Semua status', ...fmt.labelStatus};
const _labelSatuan = {'hari': 'hari', 'minggu': 'minggu', 'bulan': 'bulan'};

enum Periode { tujuh, tigaPuluh, sembilanPuluh, semua, pilih }

const _labelPeriode = {
  Periode.tujuh: '7 hari',
  Periode.tigaPuluh: '30 hari',
  Periode.sembilanPuluh: '90 hari',
  Periode.semua: 'Semua data',
};

String _iso(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

/// Dashboard analitik untuk admin dan petugas: berapa profil yang perlu ditinjau, pola anomalinya, sejauh mana sudah
/// ditindaklanjuti, trennya, dan riwayat kejadian beserta laporan PDF. Semua angka berasal dari layanan
/// (`GET /api/dashboard`) dan mengikuti filter yang sama dengan laporan PDF.
class HalamanDashboard extends StatefulWidget {
  const HalamanDashboard({super.key, this.bagikan = bagikanBerkas});
  final PembagiBerkas bagikan;

  @override
  State<HalamanDashboard> createState() => _HalamanDashboardState();
}

class _HalamanDashboardState extends State<HalamanDashboard> {
  Periode _periode = Periode.tigaPuluh;
  DateTimeRange? _rentangPilihan;
  // Kejadian = profil perlu ditinjau, sehingga status bawaan dashboard adalah perlu ditinjau.
  String _status = 'perlu_ditinjau';
  String _pola = '';
  String _keputusan = '';
  int? _petugas;
  String _satuan = '';

  Json? _data;
  final List<Json> _riwayat = [];
  int _halaman = 1;
  bool _memuat = false;
  bool _memuatLagi = false;
  bool _mengunduh = false;
  bool _tabelTren = false;
  String? _galat;
  int _nomor = 0;

  DateTime? get _terbaru {
    final r = (_data?['rentang_data'] as List?)?.cast<String?>();
    return r == null || r[1] == null ? null : DateTime.parse(r[1]!);
  }

  DateTime? get _terlama {
    final r = (_data?['rentang_data'] as List?)?.cast<String?>();
    return r == null || r[0] == null ? null : DateTime.parse(r[0]!);
  }

  Map<String, String> get _filter {
    final m = <String, String>{};
    final akhir = _terbaru;
    if (_periode == Periode.pilih && _rentangPilihan != null) {
      m['dari'] = _iso(_rentangPilihan!.start);
      m['sampai'] = _iso(_rentangPilihan!.end);
    } else if (_periode == Periode.semua && akhir != null && _terlama != null) {
      m['dari'] = _iso(_terlama!);
      m['sampai'] = _iso(akhir);
    } else if (akhir != null && _periode != Periode.tigaPuluh) {
      // Periode dihitung mundur dari tanggal pemeriksaan terbaru yang sudah tersinkron.
      final hari = _periode == Periode.tujuh ? 7 : 90;
      m['dari'] = _iso(akhir.subtract(Duration(days: hari - 1)));
      m['sampai'] = _iso(akhir);
    }
    if (_status.isNotEmpty) m['status'] = _status;
    if (_pola.isNotEmpty) m['pola'] = _pola;
    if (_keputusan.isNotEmpty) m['keputusan'] = _keputusan;
    if (_petugas != null) m['petugas'] = '$_petugas';
    if (_satuan.isNotEmpty) m['satuan'] = _satuan;
    return m;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _muat());
  }

  Future<void> _muat() async {
    final nomor = ++_nomor;
    setState(() {
      _memuat = true;
      _galat = null;
    });
    try {
      final d = await SesiScope.of(context).api.dashboard(_filter);
      if (!mounted || nomor != _nomor) return;
      setState(() {
        _data = d;
        _halaman = 1;
        _riwayat
          ..clear()
          ..addAll(((d['riwayat'] as Json)['data'] as List).cast<Json>());
      });
    } on ApiGalat catch (e) {
      if (mounted && nomor == _nomor) setState(() => _galat = e.pesan);
    } finally {
      if (mounted && nomor == _nomor) setState(() => _memuat = false);
    }
  }

  Future<void> _muatBerikut() async {
    final nomor = _nomor;
    setState(() => _memuatLagi = true);
    try {
      final d = await SesiScope.of(context).api.dashboard(_filter, halaman: _halaman + 1);
      if (!mounted || nomor != _nomor) return;
      final rw = d['riwayat'] as Json;
      setState(() {
        _halaman = rw['halaman'] as int;
        _riwayat.addAll((rw['data'] as List).cast<Json>());
      });
    } on ApiGalat catch (e) {
      if (mounted) pesan(context, e.pesan, galat: true);
    } finally {
      if (mounted) setState(() => _memuatLagi = false);
    }
  }

  void _ubah(VoidCallback ubah) {
    setState(ubah);
    _muat();
  }

  Future<void> _pilihTanggal() async {
    final awal = _terlama ?? DateTime(2026, 1, 1);
    final akhir = _terbaru ?? DateTime.now();
    final f = _data?['filter'] as Json?;
    final hasil = await showDateRangePicker(
      context: context,
      firstDate: awal,
      lastDate: akhir.isBefore(awal) ? awal : akhir,
      initialDateRange: f == null
          ? null
          : DateTimeRange(
              start: _batas(DateTime.parse(f['dari'] as String), awal, akhir),
              end: _batas(DateTime.parse(f['sampai'] as String), awal, akhir)),
      helpText: 'Pilih rentang tanggal pemeriksaan',
      saveText: 'Terapkan',
      fieldStartLabelText: 'Tanggal awal',
      fieldEndLabelText: 'Tanggal akhir',
    );
    if (hasil == null || !mounted) return;
    _ubah(() {
      _periode = Periode.pilih;
      _rentangPilihan = hasil;
      _satuan = '';
    });
  }

  DateTime _batas(DateTime t, DateTime awal, DateTime akhir) => t.isBefore(awal) ? awal : (t.isAfter(akhir) ? akhir : t);

  Future<void> _bukaFilter() async {
    final pilihan = _data?['pilihan'] as Json?;
    final petugas = ((pilihan?['petugas'] as List?) ?? const []).cast<Json>();
    final hasil = await showModalBottomSheet<({String status, String pola, String keputusan, int? petugas})>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _LembarFilter(
        status: _status,
        pola: _pola,
        keputusan: _keputusan,
        petugas: _petugas,
        daftarPetugas: petugas,
      ),
    );
    if (hasil == null || !mounted) return;
    _ubah(() {
      _status = hasil.status;
      _pola = hasil.pola;
      _keputusan = hasil.keputusan;
      _petugas = hasil.petugas;
    });
  }

  Future<void> _unduh() async {
    final api = SesiScope.of(context).api;
    setState(() => _mengunduh = true);
    try {
      final b = await api.unduhLaporan(_filter);
      await widget.bagikan(b.isi, b.nama);
      if (mounted) pesan(context, 'Laporan ${b.nama} siap dibagikan atau disimpan.');
    } on ApiGalat catch (e) {
      if (mounted) pesan(context, e.pesan, galat: true);
    } on Exception {
      if (mounted) pesan(context, 'Laporan tidak dapat disimpan atau dibagikan dari ponsel ini.', galat: true);
    } finally {
      if (mounted) setState(() => _mengunduh = false);
    }
  }

  String get _namaPetugas {
    final daftar = (((_data?['pilihan'] as Json?)?['petugas'] as List?) ?? const []).cast<Json>();
    return daftar.firstWhere((p) => p['id_pengguna'] == _petugas, orElse: () => {'nama': 'Petugas'})['nama'] as String;
  }

  int get _jumlahFilterLanjut =>
      (_status != 'perlu_ditinjau' ? 1 : 0) + (_pola.isEmpty ? 0 : 1) + (_keputusan.isEmpty ? 0 : 1) + (_petugas == null ? 0 : 1);

  // ---------- tampilan ----------

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final f = d?['filter'] as Json?;
    final periode = f == null ? 'Memuat periode...' : fmt.rentangTanggal(f['dari'] as String, f['sampai'] as String);
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: Warna.brand700,
          onRefresh: _muat,
          child: ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
            const KepalaSub('Dashboard Analitik'),
            JudulHalaman('Dashboard Analitik', 'Indikasi kesalahan pra-analitik, pemeriksaan $periode.'),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _barisPeriode(),
                const SizedBox(height: 10),
                _barisAksi(),
                if (_jumlahFilterLanjut > 0 || _status == 'perlu_ditinjau') ...[
                  const SizedBox(height: 10),
                  _cipAktif(),
                ],
                SizedBox(
                    height: 4,
                    child: _memuat && d != null ? const LinearProgressIndicator(color: Warna.brand700) : null),
                const SizedBox(height: 8),
                ..._isi(),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  List<Widget> _isi() {
    final d = _data;
    if (d == null && _galat != null) return [Kondisi.galat(pesan: _galat!, onTombol: _muat)];
    if (d == null) return [const Kondisi.memuat(pesan: 'Menghitung dashboard...')];
    final r = d['ringkasan'] as Json;
    if (r['diperiksa'] == 0) {
      return [
        Kondisi.kosong(
          judul: 'Belum ada profil pada periode ini',
          pesan: 'Tidak ada pemeriksaan yang tersinkron pada rentang tanggal ini. Pilih Semua data atau rentang lain.',
          tombol: 'Tampilkan semua data',
          onTombol: () => _ubah(() {
            _periode = Periode.semua;
            _satuan = '';
          }),
        ),
      ];
    }
    return [
      if (_galat != null) ...[KotakPesan(_galat!), const SizedBox(height: 10)],
      _KartuUtama(ringkasan: r, status: _status),
      const SizedBox(height: 12),
      _kartuPola(r),
      const SizedBox(height: 12),
      _kartuTindakLanjut(r),
      const SizedBox(height: 12),
      _kartuTren(d),
      const SizedBox(height: 12),
      _kartuRiwayat(d),
      const SizedBox(height: 12),
      const KotakInfo('Laporan PDF memuat nama pasien dari SiLAKES. Data pasien bersifat rahasia; bagikan hanya di '
          'lingkungan laboratorium.', ikon: Icons.lock_outline),
    ];
  }

  Widget _barisPeriode() => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final p in _labelPeriode.keys)
          PilFilter(
            label: _labelPeriode[p]!,
            dipilih: _periode == p,
            onPilih: () => _ubah(() {
              _periode = p;
              _satuan = '';
            }),
          ),
        PilFilter(
          label: _periode == Periode.pilih && _rentangPilihan != null
              ? fmt.rentangTanggal(_iso(_rentangPilihan!.start), _iso(_rentangPilihan!.end))
              : 'Pilih tanggal',
          dipilih: _periode == Periode.pilih,
          onPilih: _pilihTanggal,
        ),
      ]);

  Widget _barisAksi() {
    final kejadian = ((_data?['ringkasan'] as Json?)?['kejadian'] as int?) ?? 0;
    final n = _jumlahFilterLanjut;
    return Row(children: [
      Expanded(
        child: Tooltip(
          message: 'Saring menurut status, pola anomali, keputusan, dan petugas penangan',
          child: OutlinedButton.icon(
            onPressed: _data == null ? null : _bukaFilter,
            icon: const Icon(Icons.tune),
            label: Text(n == 0 ? 'Filter' : 'Filter ($n)'),
          ),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Tooltip(
          message: kejadian == 0
              ? 'Tidak ada kejadian untuk dilaporkan pada filter ini'
              : 'Unduh laporan PDF sesuai filter, termasuk nama pasien',
          child: FilledButton.icon(
            onPressed: _mengunduh || kejadian == 0 ? null : _unduh,
            icon: _mengunduh
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.picture_as_pdf_outlined),
            label: Text(_mengunduh ? 'Menyiapkan...' : 'Unduh PDF'),
          ),
        ),
      ),
    ]);
  }

  Widget _cipAktif() {
    Widget cip(String teks, String tooltip, VoidCallback hapus) => InputChip(
          label: Text(teks),
          onDeleted: hapus,
          deleteButtonTooltipMessage: tooltip,
          backgroundColor: Warna.brand50,
          side: const BorderSide(color: Warna.brand700),
          labelStyle: const TextStyle(color: Warna.brand900, fontWeight: FontWeight.w500),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
        );
    return Wrap(spacing: 8, runSpacing: 8, children: [
      if (_status.isNotEmpty)
        cip('Status: ${_labelStatusFilter[_status]}', 'Tampilkan semua status', () => _ubah(() => _status = '')),
      if (_pola.isNotEmpty) cip(labelPola[_pola]!, 'Hapus filter pola', () => _ubah(() => _pola = '')),
      if (_keputusan.isNotEmpty)
        cip(labelKeputusanDasbor[_keputusan]!, 'Hapus filter keputusan', () => _ubah(() => _keputusan = '')),
      if (_petugas != null) cip(_namaPetugas, 'Hapus filter petugas', () => _ubah(() => _petugas = null)),
    ]);
  }

  Widget _kartuPola(Json r) {
    final perlu = r['perlu_ditinjau'] as int;
    final perPola = r['per_pola'] as Json;
    return Kartu(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const JudulKartu('Pola Anomali', ikon: Icons.biotech_outlined),
        const SizedBox(height: 2),
        Text('Pola pada $perlu profil perlu ditinjau. Ketuk satu pola untuk menyaring dashboard.',
            style: const TextStyle(fontSize: 13, color: Warna.bodyLemah)),
        const SizedBox(height: 8),
        for (final p in labelPola.keys)
          _BarisMeter(
            judul: labelPola[p]!,
            keterangan: keteranganPola[p],
            nilai: perPola[p] as int,
            total: perlu,
            dipilih: _pola == p,
            onTap: () => _ubah(() => _pola = _pola == p ? '' : p),
          ),
      ]),
    );
  }

  Widget _kartuTindakLanjut(Json r) {
    final perlu = r['perlu_ditinjau'] as int;
    final sudah = r['sudah_ditindaklanjuti'] as int;
    final perKeputusan = r['per_keputusan'] as Json;
    return Kartu(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const JudulKartu('Tindak Lanjut', ikon: Icons.fact_check_outlined),
        const SizedBox(height: 6),
        Text.rich(TextSpan(style: const TextStyle(fontSize: 14, color: Warna.body), children: [
          TextSpan(text: '$sudah', style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: angkaTabular)),
          TextSpan(text: ' dari $perlu profil perlu ditinjau sudah ditindaklanjuti'),
        ])),
        const SizedBox(height: 8),
        _BatangMeter(rasio: perlu == 0 ? 0 : sudah / perlu, tinggi: 10),
        const SizedBox(height: 8),
        for (final k in labelKeputusanDasbor.keys)
          _BarisMeter(
            judul: labelKeputusanDasbor[k]!,
            nilai: perKeputusan[k] as int,
            total: perlu,
            dipilih: _keputusan == k,
            tandai: k == 'belum',
            onTap: () => _ubah(() => _keputusan = _keputusan == k ? '' : k),
          ),
      ]),
    );
  }

  Widget _kartuTren(Json d) {
    final tren = (d['tren'] as List).cast<Json>();
    final satuan = (d['filter'] as Json)['satuan'] as String;
    final kejadian = (d['ringkasan'] as Json)['kejadian'] as int;
    final judul = switch (_status) {
      'perlu_ditinjau' => 'Profil perlu ditinjau per ${_labelSatuan[satuan]}',
      'tidak_ada_indikasi' => 'Profil tanpa indikasi per ${_labelSatuan[satuan]}',
      _ => 'Profil sesuai filter per ${_labelSatuan[satuan]}',
    };
    return Kartu(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        JudulKartu(judul, ikon: Icons.bar_chart),
        const SizedBox(height: 10),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'hari', label: Text('Harian')),
            ButtonSegment(value: 'minggu', label: Text('Mingguan')),
            ButtonSegment(value: 'bulan', label: Text('Bulanan')),
          ],
          selected: {satuan},
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
            selectedBackgroundColor: Warna.brand50,
            selectedForegroundColor: Warna.brand700,
            foregroundColor: Warna.body,
            side: const BorderSide(color: Warna.garis),
            minimumSize: const Size.fromHeight(44),
          ),
          onSelectionChanged: (s) => _ubah(() => _satuan = s.first),
        ),
        const SizedBox(height: 12),
        if (kejadian == 0)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text('Tidak ada kejadian pada periode dan filter ini.',
                textAlign: TextAlign.center, style: TextStyle(color: Warna.bodyLemah)),
          )
        else
          SizedBox(height: 210, child: GrafikTren(tren)),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() => _tabelTren = !_tabelTren),
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            icon: Icon(_tabelTren ? Icons.expand_less : Icons.table_rows_outlined),
            label: Text(_tabelTren ? 'Sembunyikan tabel' : 'Lihat sebagai tabel'),
          ),
        ),
        if (_tabelTren) _TabelTren(tren),
      ]),
    );
  }

  Widget _kartuRiwayat(Json d) {
    final rw = d['riwayat'] as Json;
    final total = rw['total'] as int;
    return Kartu(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        JudulKartu('Riwayat Kejadian', ikon: Icons.history,
            kanan: Text('$total', style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: angkaTabular))),
        const SizedBox(height: 2),
        const Text('Urut dari tanggal pemeriksaan terbaru. Ketuk untuk membuka detail profil.',
            style: TextStyle(fontSize: 13, color: Warna.bodyLemah)),
        if (_riwayat.any((k) => k['nama_pasien'] == null))
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('Sebagian nama pasien belum dibaca dari SiLAKES; profil itu ditampilkan dengan kode pasien.',
                style: TextStyle(fontSize: 12, color: Warna.bodyLemah)),
          ),
        if (_riwayat.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('Tidak ada kejadian yang cocok dengan filter.', style: TextStyle(color: Warna.bodyLemah)),
          ),
        for (final k in _riwayat) ...[const Divider(height: 20), _BarisKejadian(k)],
        if (_riwayat.length < total) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _memuatLagi ? null : _muatBerikut,
            child: Text(_memuatLagi ? 'Memuat...' : 'Muat ${math.min(20, total - _riwayat.length)} berikutnya'),
          ),
        ],
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text('Menampilkan ${_riwayat.length} dari $total kejadian',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: Warna.bodyLemah)),
        ),
      ]),
    );
  }
}

/// Angka utama: berapa profil yang perlu ditinjau dari seluruh profil yang diperiksa pada periode itu.
class _KartuUtama extends StatelessWidget {
  const _KartuUtama({required this.ringkasan, required this.status});
  final Json ringkasan;
  final String status;

  @override
  Widget build(BuildContext context) {
    final diperiksa = ringkasan['diperiksa'] as int;
    final kejadian = ringkasan['kejadian'] as int;
    final label = switch (status) {
      'perlu_ditinjau' => 'profil perlu ditinjau',
      'tidak_ada_indikasi' => 'profil tanpa indikasi',
      _ => 'profil sesuai filter',
    };
    final persen = diperiksa == 0 ? 0 : kejadian / diperiksa * 100;
    return Kartu(
      tebal: true,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('$kejadian',
            style: const TextStyle(
                fontSize: 48, height: 1, fontWeight: FontWeight.w700, color: Warna.brand900, fontFeatures: angkaTabular)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            Text('dari $diperiksa profil diperiksa (${fmt.angka(persen, 1)}%)',
                style: const TextStyle(fontSize: 13, color: Warna.bodyLemah)),
          ]),
        ),
      ]),
    );
  }
}

/// Batang rasio satu warna (brand-700 di atas slate-200) dengan ujung membulat.
class _BatangMeter extends StatelessWidget {
  const _BatangMeter({required this.rasio, this.tinggi = 8});
  final double rasio;
  final double tinggi;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(tinggi / 2),
        child: SizedBox(
          height: tinggi,
          child: Stack(fit: StackFit.expand, children: [
            const ColoredBox(color: Warna.garis),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: rasio.clamp(0, 1).toDouble(),
              child: const ColoredBox(color: Warna.brand700),
            ),
          ]),
        ),
      );
}

/// Satu baris meteran: nama, jumlah, persen terhadap total, dan batang. Dapat diketuk untuk menyaring.
class _BarisMeter extends StatelessWidget {
  const _BarisMeter({
    required this.judul,
    required this.nilai,
    required this.total,
    required this.dipilih,
    required this.onTap,
    this.keterangan,
    this.tandai = false,
  });
  final String judul;
  final String? keterangan;
  final int nilai;
  final int total;
  final bool dipilih;
  final bool tandai;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final persen = total == 0 ? 0 : nilai / total * 100;
    return Semantics(
      button: true,
      selected: dipilih,
      label: '$judul, $nilai dari $total, ${fmt.angka(persen, 0)} persen',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          child: Container(
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: dipilih ? Warna.brand50 : null,
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: dipilih ? Warna.brand700 : Colors.transparent),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                if (tandai && nilai > 0) ...[
                  const Icon(Icons.schedule, size: 18, color: Warna.ditinjauTeks),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(judul,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: tandai && nilai > 0 ? Warna.ditinjauTeks : Warna.body)),
                ),
                Text('$nilai', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, fontFeatures: angkaTabular)),
                SizedBox(
                  width: 48,
                  child: Text('${fmt.angka(persen, 0)}%',
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontSize: 13, color: Warna.bodyLemah, fontFeatures: angkaTabular)),
                ),
              ]),
              if (keterangan != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(keterangan!, style: const TextStyle(fontSize: 12, color: Warna.bodyLemah)),
                ),
              const SizedBox(height: 6),
              _BatangMeter(rasio: total == 0 ? 0 : nilai / total),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Grafik batang satu seri (jumlah kejadian per periode). Ketuk batang untuk melihat angka periode itu.
class GrafikTren extends StatelessWidget {
  const GrafikTren(this.tren, {super.key});
  final List<Json> tren;

  @override
  Widget build(BuildContext context) {
    final nilai = [for (final t in tren) (t['kejadian'] as int).toDouble()];
    final maks = nilai.fold<double>(0, math.max);
    final langkah = maks <= 5 ? 1.0 : (maks / 4).ceilToDouble();
    final atas = (maks / langkah).ceil() * langkah;
    // Label sumbu bawah dijarangkan agar tidak bertabrakan: paling banyak sekitar enam label.
    final jarak = math.max(1, (tren.length / 6).ceil());
    return LayoutBuilder(builder: (context, batas) {
      final lebar = ((batas.maxWidth - 40) / tren.length * 0.6).clamp(3.0, 28.0);
      return BarChart(
        BarChartData(
          maxY: atas == 0 ? 1 : atas,
          alignment: BarChartAlignment.spaceAround,
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: langkah,
            getDrawingHorizontalLine: (_) => const FlLine(color: Warna.garis, strokeWidth: 1),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 32,
                interval: langkah,
                getTitlesWidget: (v, meta) => SideTitleWidget(
                  meta: meta,
                  child: Text(v.toInt().toString(),
                      style: const TextStyle(fontSize: 11, color: Warna.bodyLemah, fontFeatures: angkaTabular)),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                interval: 1,
                getTitlesWidget: (v, meta) {
                  final i = v.toInt();
                  if (i < 0 || i >= tren.length || i % jarak != 0) return const SizedBox.shrink();
                  return SideTitleWidget(
                    meta: meta,
                    child: Text(tren[i]['label'] as String, style: const TextStyle(fontSize: 11, color: Warna.bodyLemah)),
                  );
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => Warna.brand900,
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              maxContentWidth: 180,
              getTooltipItem: (grup, _, rod, _) {
                final t = tren[grup.x];
                return BarTooltipItem(
                  '${t['label']}\n',
                  const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                  children: [
                    TextSpan(
                      text: '${t['kejadian']} kejadian dari ${t['diperiksa']} profil diperiksa',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w400, fontSize: 12),
                    ),
                  ],
                );
              },
            ),
          ),
          barGroups: [
            for (var i = 0; i < tren.length; i++)
              BarChartGroupData(x: i, barRods: [
                BarChartRodData(
                  toY: nilai[i],
                  width: lebar,
                  color: Warna.brand700,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                ),
              ]),
          ],
        ),
      );
    });
  }
}

/// Tampilan tabel tren untuk pembaca layar dan untuk membaca angka persis.
class _TabelTren extends StatelessWidget {
  const _TabelTren(this.tren);
  final List<Json> tren;

  @override
  Widget build(BuildContext context) {
    const kepala = TextStyle(fontSize: 13, fontWeight: FontWeight.w700);
    const isi = TextStyle(fontSize: 13, fontFeatures: angkaTabular);
    return Table(
      columnWidths: const {0: FlexColumnWidth(2), 1: FlexColumnWidth(), 2: FlexColumnWidth()},
      border: const TableBorder(horizontalInside: BorderSide(color: Warna.garis)),
      children: [
        const TableRow(children: [
          Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Periode', style: kepala)),
          Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Diperiksa', textAlign: TextAlign.right, style: kepala)),
          Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Kejadian', textAlign: TextAlign.right, style: kepala)),
        ]),
        for (final t in tren)
          TableRow(children: [
            Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(t['label'] as String, style: isi)),
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text('${t['diperiksa']}', textAlign: TextAlign.right, style: isi)),
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text('${t['kejadian']}', textAlign: TextAlign.right, style: isi)),
          ]),
      ],
    );
  }
}

/// Satu kejadian pada riwayat: nama pasien, nomor surat dan kode, tanggal periksa dan deteksi, pola, peluang, dan
/// tindak lanjut terakhir.
class _BarisKejadian extends StatelessWidget {
  const _BarisKejadian(this.k);
  final Json k;

  @override
  Widget build(BuildContext context) {
    final nama = k['nama_pasien'] as String?;
    final status = k['status_deteksi'] as String;
    final pola = k['pola'] as String?;
    final keputusan = k['keputusan'] as String?;
    final (warna, _) = warnaStatus(status);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => bukaDetail(context, k['id_deteksi'] as int),
        borderRadius: BorderRadius.circular(radius),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // Nama yang belum dibaca dari SiLAKES diganti kode pasien samaran, sama seperti daftar Hasil Deteksi.
                Text(nama ?? 'Pasien ${fmt.kodePendek(k['kode_pasien'] as String)}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                Text(
                    nama == null
                        ? 'Surat #${k['id_surat_silakes']}'
                        : 'Surat #${k['id_surat_silakes']} · ${fmt.kodePendek(k['kode_pasien'] as String)}',
                    style: const TextStyle(fontSize: 13, color: Warna.bodyLemah)),
                Text(
                    'Diperiksa ${fmt.tanggal(k['tanggal_periksa'] as String)} · '
                    'dideteksi ${fmt.tanggalPendek(k['waktu_deteksi'] as String)}',
                    style: const TextStyle(fontSize: 13, color: Warna.bodyLemah)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  if (pola != null) Lencana(labelPola[pola]!) else LencanaStatus(status),
                ]),
                const SizedBox(height: 6),
                Row(children: [
                  Icon(keputusan == null ? Icons.schedule : Icons.check_circle_outline,
                      size: 16, color: keputusan == null ? Warna.ditinjauTeks : Warna.amanTeks),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      keputusan == null
                          ? (status == 'perlu_ditinjau' ? 'Belum ditindaklanjuti' : 'Tidak perlu tindak lanjut')
                          : '${fmt.labelKeputusan[keputusan]} · ${(k['petugas'] as Json)['nama']} · '
                              '${fmt.waktu(k['dicatat_pada'] as String?)}',
                      style: TextStyle(
                          fontSize: 13,
                          color: keputusan == null && status == 'perlu_ditinjau' ? Warna.ditinjauTeks : Warna.body),
                    ),
                  ),
                ]),
              ]),
            ),
            const SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              const Text('Peluang', style: TextStyle(fontSize: 12, color: Warna.bodyLemah)),
              Text(fmt.peluang(k['peluang'] as num),
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: warna, fontFeatures: angkaTabular)),
            ]),
          ]),
        ),
      ),
    );
  }
}

typedef HasilFilter = ({String status, String pola, String keputusan, int? petugas});

/// Lembar filter lanjutan. Pilihan baru diterapkan setelah tombol Terapkan, sehingga dashboard tidak dimuat ulang
/// setiap kali satu pil diketuk.
class _LembarFilter extends StatefulWidget {
  const _LembarFilter({
    required this.status,
    required this.pola,
    required this.keputusan,
    required this.petugas,
    required this.daftarPetugas,
  });
  final String status;
  final String pola;
  final String keputusan;
  final int? petugas;
  final List<Json> daftarPetugas;

  @override
  State<_LembarFilter> createState() => _LembarFilterState();
}

class _LembarFilterState extends State<_LembarFilter> {
  late String _status = widget.status;
  late String _pola = widget.pola;
  late String _keputusan = widget.keputusan;
  late int? _petugas = widget.petugas;

  Widget _bagian(String judul, List<Widget> pil) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(judul, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Warna.brand900)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: pil),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Filter dashboard', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Warna.brand900)),
            const SizedBox(height: 4),
            const Text('Ringkasan, tren, riwayat, dan laporan PDF mengikuti filter yang sama.',
                style: TextStyle(fontSize: 13, color: Warna.bodyLemah)),
            const SizedBox(height: 16),
            _bagian('Status deteksi', [
              for (final e in _labelStatusFilter.entries)
                PilFilter(label: e.value, dipilih: _status == e.key, onPilih: () => setState(() => _status = e.key)),
            ]),
            _bagian('Pola anomali', [
              PilFilter(label: 'Semua pola', dipilih: _pola.isEmpty, onPilih: () => setState(() => _pola = '')),
              for (final e in labelPola.entries)
                PilFilter(label: e.value, dipilih: _pola == e.key, onPilih: () => setState(() => _pola = e.key)),
            ]),
            _bagian('Keputusan tindak lanjut', [
              PilFilter(label: 'Semua keputusan', dipilih: _keputusan.isEmpty, onPilih: () => setState(() => _keputusan = '')),
              for (final e in labelKeputusanDasbor.entries)
                PilFilter(label: e.value, dipilih: _keputusan == e.key, onPilih: () => setState(() => _keputusan = e.key)),
            ]),
            _bagian('Petugas penangan', [
              PilFilter(label: 'Semua petugas', dipilih: _petugas == null, onPilih: () => setState(() => _petugas = null)),
              for (final p in widget.daftarPetugas)
                PilFilter(
                  label: p['nama'] as String,
                  dipilih: _petugas == p['id_pengguna'],
                  onPilih: () => setState(() => _petugas = p['id_pengguna'] as int),
                ),
            ]),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => setState(() {
                    _status = 'perlu_ditinjau';
                    _pola = '';
                    _keputusan = '';
                    _petugas = null;
                  }),
                  child: const Text('Reset filter'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop<HasilFilter>(
                      context, (status: _status, pola: _pola, keputusan: _keputusan, petugas: _petugas)),
                  child: const Text('Terapkan'),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

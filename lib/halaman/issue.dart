import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart' as fmt;
import '../main.dart';
import '../tema.dart';
import '../widget/bilah_ketik.dart';
import '../widget/umum.dart';
import 'tiket.dart' show LencanaTiket, labelKategori;

/// Daftar issue pegawai di halaman Layanan Pelanggan: saran, kritik, laporan bug, dan hal lain yang disampaikan
/// pegawai ke admin. Pegawai dapat mencari issue serupa sebelum membuat tiket, lalu mengomentarinya.
class BagianIssue extends StatefulWidget {
  const BagianIssue({super.key});

  @override
  State<BagianIssue> createState() => _BagianIssueState();
}

class _BagianIssueState extends State<BagianIssue> {
  final _cari = TextEditingController();
  String _kategori = '';
  String _kataCari = '';
  final List<Json> _daftar = [];
  Json? _jumlah;
  int _halaman = 1;
  int _totalHalaman = 1;
  int _total = 0;
  String? _galat;
  bool _memuat = false;
  int _nomor = 0;
  bool _awal = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_awal) {
      _awal = false;
      _muat();
    }
  }

  @override
  void dispose() {
    _cari.dispose();
    super.dispose();
  }

  Future<void> _muat({bool lanjut = false}) async {
    final nomor = ++_nomor;
    setState(() {
      _memuat = true;
      _galat = null;
    });
    try {
      final d = await SesiScope.of(context).api
          .daftarIssue(cari: _kataCari, kategori: _kategori, halaman: lanjut ? _halaman + 1 : 1);
      if (!mounted || nomor != _nomor) return;
      setState(() {
        if (!lanjut) _daftar.clear();
        _daftar.addAll((d['data'] as List).cast<Json>());
        _jumlah = d['jumlah_kategori'] as Json;
        _halaman = d['halaman'] as int;
        _totalHalaman = d['total_halaman'] as int;
        _total = d['total'] as int;
      });
    } on ApiGalat catch (e) {
      if (mounted && nomor == _nomor) setState(() => _galat = e.pesan);
    } finally {
      if (mounted && nomor == _nomor) setState(() => _memuat = false);
    }
  }

  void _jalankanCari() {
    FocusScope.of(context).unfocus();
    _kataCari = _cari.text.trim();
    _muat();
  }

  void _reset() {
    FocusScope.of(context).unfocus();
    _cari.clear();
    setState(() {
      _kataCari = '';
      _kategori = '';
    });
    _muat();
  }

  Future<void> _buka(int id) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => HalamanIssue(idTiket: id)));
    if (mounted) _muat();
  }

  @override
  Widget build(BuildContext context) {
    final adaSaringan = _kataCari.isNotEmpty || _kategori.isNotEmpty || _cari.text.isNotEmpty;
    Widget isi;
    if (_daftar.isEmpty && _galat != null) {
      isi = Kondisi.galat(pesan: _galat!, onTombol: _muat);
    } else if (_jumlah == null) {
      isi = const Kondisi.memuat(pesan: 'Memuat issue pegawai...');
    } else if (_daftar.isEmpty) {
      isi = Kondisi.kosong(
        judul: adaSaringan ? 'Tidak ada issue yang cocok' : 'Belum ada issue',
        pesan: adaSaringan
            ? 'Ubah kata kunci atau kategori, atau tekan Reset untuk melihat semua issue.'
            : 'Saran, kritik, dan laporan bug pegawai akan tampil di sini.',
      );
    } else {
      isi = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final t in _daftar)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _KartuIssue(t, onTap: () => _buka(t['id_tiket'] as int)),
            ),
          if (_halaman < _totalHalaman)
            OutlinedButton(
              onPressed: _memuat ? null : () => _muat(lanjut: true),
              child: Text(_memuat ? 'Memuat...' : 'Muat issue berikutnya'),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const KotakInfo(
          'Cari dulu issue yang serupa. Bila sudah ada, beri komentar pada issue tersebut; bila belum, '
          'buat tiket baru di tab Tiket Saya.',
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _cari,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _jalankanCari(),
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Cari judul atau isi issue',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _memuat ? null : _jalankanCari,
              style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
              child: const Text('Cari'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Text(
                _jumlah == null ? '' : '$_total issue${_kataCari.isEmpty ? '' : ' untuk "$_kataCari"'}',
                style: const TextStyle(fontSize: 13, color: Warna.bodyLemah),
              ),
            ),
            Tooltip(
              message: 'Kosongkan pencarian dan kategori',
              child: TextButton.icon(
                onPressed: adaSaringan && !_memuat ? _reset : null,
                style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                icon: const Icon(Icons.restart_alt, size: 20),
                label: const Text('Reset'),
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final k in ['', 'kritik', 'saran', 'bug', 'lainnya'])
              PilFilter(
                label: k.isEmpty ? 'Semua' : labelKategori[k]!,
                jumlah: _jumlah?[k.isEmpty ? 'semua' : k],
                dipilih: _kategori == k,
                onPilih: () {
                  setState(() => _kategori = k);
                  _muat();
                },
              ),
          ],
        ),
        SizedBox(
          height: 12,
          child: _memuat && _jumlah != null
              ? const Center(child: LinearProgressIndicator(color: Warna.brand700))
              : null,
        ),
        isi,
      ],
    );
  }
}

class _KartuIssue extends StatelessWidget {
  const _KartuIssue(this.t, {required this.onTap});
  final Json t;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pembuat = t['pembuat'] as Json;
    final komentar = t['jumlah_komentar'] as int;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: Kartu(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t['judul'] as String, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(
                '${t['milik_saya'] == true ? 'Anda' : pembuat['nama']} · ${fmt.waktu(t['dibuat_pada'] as String)}',
                style: const TextStyle(fontSize: 13, color: Warna.bodyLemah),
              ),
              const SizedBox(height: 6),
              Text(
                t['isi'] as String,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, color: Warna.body),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Lencana(labelKategori[t['kategori']] ?? '${t['kategori']}'),
                        LencanaTiket(t['status'] as String),
                      ],
                    ),
                  ),
                  const Icon(Icons.mode_comment_outlined, size: 18, color: Warna.bodyLemah),
                  const SizedBox(width: 4),
                  Text(
                    '$komentar',
                    semanticsLabel: '$komentar komentar',
                    style: const TextStyle(fontSize: 13, color: Warna.bodyLemah, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Detail issue: isi issue, komentar pegawai beserta balasannya, dan bilah ketik. Komentar sendiri dapat dihapus.
class HalamanIssue extends StatefulWidget {
  const HalamanIssue({super.key, required this.idTiket});
  final int idTiket;

  @override
  State<HalamanIssue> createState() => _HalamanIssueState();
}

class _HalamanIssueState extends State<HalamanIssue> {
  final _isi = TextEditingController();
  Json? _data;
  String? _galat;
  bool _mengirim = false;
  Json? _dibalas;
  bool _awal = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_awal) {
      _awal = false;
      _muat();
    }
  }

  @override
  void dispose() {
    _isi.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    try {
      final d = await SesiScope.of(context).api.issue(widget.idTiket);
      if (mounted) setState(() => _data = d);
    } on ApiGalat catch (e) {
      if (mounted) setState(() => _galat = e.pesan);
    }
  }

  Future<void> _kirim() async {
    final teks = _isi.text.trim();
    if (teks.isEmpty) return;
    setState(() => _mengirim = true);
    try {
      await SesiScope.of(context).api.kirimKomentar(widget.idTiket, teks, idInduk: _dibalas?['id_komentar'] as int?);
      _isi.clear();
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() => _dibalas = null);
      await _muat();
    } on ApiGalat catch (e) {
      if (mounted) pesan(context, e.pesan, galat: true);
    } finally {
      if (mounted) setState(() => _mengirim = false);
    }
  }

  Future<void> _hapus(Json k) async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus komentar ini?'),
        content: const Text('Komentar yang sudah memiliki balasan tetap tampil sebagai keterangan "Komentar dihapus".'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Warna.galatTeks),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ya != true || !mounted) return;
    try {
      await SesiScope.of(context).api.hapusKomentar(widget.idTiket, k['id_komentar'] as int);
      if (!mounted) return;
      if (_dibalas?['id_komentar'] == k['id_komentar']) setState(() => _dibalas = null);
      pesan(context, 'Komentar dihapus.');
      await _muat();
    } on ApiGalat catch (e) {
      if (mounted) pesan(context, e.pesan, galat: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    if (d == null) {
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const KepalaSub('Issue Pegawai'),
              Expanded(
                child: _galat != null
                    ? Kondisi.galat(pesan: _galat!, onTombol: _muat)
                    : const Kondisi.memuat(pesan: 'Memuat issue...'),
              ),
            ],
          ),
        ),
      );
    }
    final t = d['issue'] as Json;
    final komentar = (d['komentar'] as List).cast<Json>();
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const KepalaSub('Issue Pegawai'),
            Expanded(
              child: RefreshIndicator(
                color: Warna.brand700,
                onRefresh: _muat,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  children: [
                    _kepala(t),
                    const SizedBox(height: 16),
                    Text(
                      'Komentar (${t['jumlah_komentar']})',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Warna.brand900),
                    ),
                    const SizedBox(height: 8),
                    if (komentar.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Belum ada komentar. Tulis pengalaman atau saran Anda tentang issue ini.',
                          style: TextStyle(color: Warna.bodyLemah),
                        ),
                      ),
                    for (final k in komentar) ...[
                      _Komentar(k, onBalas: () => _balas(k), onHapus: () => _hapus(k)),
                      for (final b in (k['balasan'] as List).cast<Json>())
                        Padding(
                          padding: const EdgeInsets.only(left: 40),
                          child: _Komentar(
                            b,
                            onBalas: () => _balas(k, kepada: b),
                            onHapus: () => _hapus(b),
                          ),
                        ),
                      const Divider(height: 20),
                    ],
                  ],
                ),
              ),
            ),
            BilahKetik(
              isi: _isi,
              petunjuk: _dibalas == null ? 'Tulis komentar untuk issue ini' : 'Tulis balasan',
              mengirim: _mengirim,
              onKirim: _kirim,
              onUbah: () => setState(() {}),
              tooltipKirim: _dibalas == null ? 'Kirim komentar' : 'Kirim balasan',
              konteks: _dibalas == null ? null : 'Membalas ${_dibalas!['_nama']}',
              onBatal: () => setState(() => _dibalas = null),
            ),
          ],
        ),
      ),
    );
  }

  /// Balasan selalu masuk ke komentar utama (satu tingkat); nama yang dibalas ditampilkan pada bilah ketik.
  void _balas(Json induk, {Json? kepada}) {
    final orang = (kepada ?? induk)['pengirim'] as Json;
    final saya = (kepada ?? induk)['milik_saya'] == true;
    setState(() => _dibalas = {...induk, '_nama': saya ? 'komentar Anda' : orang['nama']});
  }

  Widget _kepala(Json t) {
    final pembuat = t['pembuat'] as Json;
    return Kartu(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t['judul'] as String,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Warna.brand900),
          ),
          const SizedBox(height: 4),
          Text(
            '${t['milik_saya'] == true ? 'Anda' : pembuat['nama']} · ${fmt.waktu(t['dibuat_pada'] as String)}',
            style: const TextStyle(fontSize: 13, color: Warna.bodyLemah),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Lencana(labelKategori[t['kategori']] ?? '${t['kategori']}'),
              LencanaTiket(t['status'] as String),
            ],
          ),
          const SizedBox(height: 10),
          Text(t['isi'] as String, style: const TextStyle(fontSize: 15, height: 1.45)),
        ],
      ),
    );
  }
}

class _Komentar extends StatelessWidget {
  const _Komentar(this.k, {required this.onBalas, required this.onHapus});
  final Json k;
  final VoidCallback onBalas;
  final VoidCallback onHapus;

  @override
  Widget build(BuildContext context) {
    final orang = k['pengirim'] as Json;
    final dihapus = k['dihapus'] == true;
    final admin = orang['peran'] == 'admin';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Avatar(fmt.inisial(orang['nama'] as String), ukuran: 32),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    Text(
                      k['milik_saya'] == true ? 'Anda' : orang['nama'] as String,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    if (admin) const Lencana('Admin'),
                    Text(
                      fmt.waktu(k['dibuat_pada'] as String),
                      style: const TextStyle(fontSize: 12, color: Warna.bodyLemah),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  dihapus ? 'Komentar dihapus' : k['isi'] as String,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: dihapus ? Warna.bodyLemah : Warna.body,
                    fontStyle: dihapus ? FontStyle.italic : FontStyle.normal,
                  ),
                ),
                if (!dihapus)
                  Row(
                    children: [
                      TextButton(
                        onPressed: onBalas,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(44, 36),
                          padding: EdgeInsets.zero,
                          alignment: Alignment.centerLeft,
                        ),
                        child: const Text('Balas'),
                      ),
                      if (k['dapat_dihapus'] == true) ...[
                        const SizedBox(width: 12),
                        TextButton(
                          onPressed: onHapus,
                          style: TextButton.styleFrom(
                            foregroundColor: Warna.galatTeks,
                            minimumSize: const Size(44, 36),
                            padding: EdgeInsets.zero,
                            alignment: Alignment.centerLeft,
                          ),
                          child: const Text('Hapus'),
                        ),
                      ],
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

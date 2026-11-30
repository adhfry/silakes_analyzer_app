import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart' as fmt;
import '../main.dart';
import '../tema.dart';
import '../widget/bilah_ketik.dart';
import '../widget/isian.dart';
import '../widget/umum.dart';

const _labelJenis = {'pemberitahuan': 'Pemberitahuan', 'pesan': 'Pesan'};

/// Pemberitahuan dan pesan admin. Petugas melihat pesan yang diterimanya; admin melihat pesan yang dikirim dan dapat
/// mengirim pemberitahuan ke seluruh petugas atau pesan ke satu petugas.
class HalamanPesanAdmin extends StatefulWidget {
  const HalamanPesanAdmin({super.key});

  @override
  State<HalamanPesanAdmin> createState() => _HalamanPesanAdminState();
}

class _HalamanPesanAdminState extends State<HalamanPesanAdmin> {
  Json? _data;
  String? _galat;
  bool _awal = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_awal) {
      _awal = false;
      _muat();
    }
  }

  Future<void> _muat() async {
    try {
      final d = await SesiScope.of(context).api.daftarPesanAdmin();
      if (mounted) {
        setState(() {
          _data = d;
          _galat = null;
        });
      }
    } on ApiGalat catch (e) {
      if (mounted) setState(() => _galat = e.pesan);
    }
  }

  Future<void> _kirim() async {
    final hasil = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const FormPesanAdmin()));
    if (hasil == null || !mounted) return;
    pesan(context, hasil);
    await _muat();
  }

  Future<void> _buka(Json p) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => HalamanRincianPesanAdmin(idPesan: p['id_pesan_admin'] as int)),
    );
    if (mounted) await _muat();
  }

  @override
  Widget build(BuildContext context) {
    final admin = SesiScope.of(context).admin;
    final d = _data;
    final daftar = ((d?['data'] as List?) ?? const []).cast<Json>();
    Widget isi;
    if (d == null && _galat != null) {
      isi = Kondisi.galat(pesan: _galat!, onTombol: _muat);
    } else if (d == null) {
      isi = const Kondisi.memuat(pesan: 'Memuat pesan...');
    } else if (daftar.isEmpty) {
      isi = Kondisi.kosong(
        judul: admin ? 'Belum ada pesan terkirim' : 'Belum ada pesan dari admin',
        pesan: admin
            ? 'Kirim pemberitahuan ke seluruh petugas atau pesan ke satu petugas dengan tombol Kirim Pesan.'
            : 'Pemberitahuan dan pesan dari admin akan tampil di sini dan di lonceng notifikasi.',
      );
    } else {
      isi = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final p in daftar)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _KartuPesan(p, admin: admin, onTap: () => _buka(p)),
            ),
        ],
      );
    }
    return Scaffold(
      floatingActionButton: admin
          ? FloatingActionButton.extended(
              heroTag: 'kirim_pesan_admin',
              onPressed: _kirim,
              backgroundColor: Warna.brand700,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.campaign_outlined),
              label: const Text('Kirim Pesan'),
            )
          : null,
      body: SafeArea(
        child: RefreshIndicator(
          color: Warna.brand700,
          onRefresh: _muat,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 88),
            children: [
              const KepalaSub('Pemberitahuan dan Pesan'),
              JudulHalaman(
                'Pemberitahuan dan Pesan',
                admin
                    ? 'Pemberitahuan ke seluruh petugas dan pesan ke satu petugas, beserta balasannya.'
                    : 'Pemberitahuan dan pesan dari admin. Anda dapat membalas setiap pesan.',
              ),
              Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), child: isi),
            ],
          ),
        ),
      ),
    );
  }
}

class _KartuPesan extends StatelessWidget {
  const _KartuPesan(this.p, {required this.admin, required this.onTap});
  final Json p;
  final bool admin;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final belum = !admin && p['dibaca'] == false;
    final balasan = p['jumlah_balasan'] as int;
    final penerima = (p['penerima'] as List? ?? const []).cast<Json>();
    final keterangan = admin
        ? (p['jenis'] == 'pemberitahuan'
              ? 'Ke ${p['jumlah_penerima']} petugas'
              : 'Ke ${penerima.isEmpty ? '-' : penerima.first['nama']}')
        : 'Dari ${(p['pengirim'] as Json)['nama']}';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: Kartu(
          tebal: belum,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    p['jenis'] == 'pemberitahuan' ? Icons.campaign_outlined : Icons.mail_outline,
                    size: 20,
                    color: Warna.brand700,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      p['judul'] as String,
                      style: TextStyle(fontSize: 16, fontWeight: belum ? FontWeight.w800 : FontWeight.w600),
                    ),
                  ),
                  if (belum) const Lencana('Baru', isi: true),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '$keterangan · ${fmt.waktu(p['dibuat_pada'] as String)}',
                style: const TextStyle(fontSize: 13, color: Warna.bodyLemah),
              ),
              const SizedBox(height: 6),
              Text(
                p['isi'] as String,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, color: Warna.body),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Lencana(_labelJenis[p['jenis']] ?? '${p['jenis']}'),
                  const Spacer(),
                  const Icon(Icons.reply, size: 18, color: Warna.bodyLemah),
                  const SizedBox(width: 4),
                  Text('$balasan balasan', style: const TextStyle(fontSize: 13, color: Warna.bodyLemah)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Form admin: pemberitahuan ke seluruh petugas aktif, atau pesan ke satu petugas (misalnya teguran).
class FormPesanAdmin extends StatefulWidget {
  const FormPesanAdmin({super.key, this.penerima});

  /// Petugas yang langsung dipilih, misalnya dari kartu akun pada halaman kelola akun.
  final Json? penerima;

  int? get idPenerima => penerima?['id_pengguna'] as int?;

  @override
  State<FormPesanAdmin> createState() => _FormPesanAdminState();
}

class _FormPesanAdminState extends State<FormPesanAdmin> {
  final _form = GlobalKey<FormState>();
  final _judul = TextEditingController();
  final _isi = TextEditingController();
  late String _jenis = widget.idPenerima == null ? 'pemberitahuan' : 'pesan';
  late int? _penerima = widget.idPenerima;
  List<Json>? _petugas;
  String? _galat;
  bool _proses = false;
  bool _awal = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_awal) {
      _awal = false;
      _muatPetugas();
    }
  }

  @override
  void dispose() {
    _judul.dispose();
    _isi.dispose();
    super.dispose();
  }

  Future<void> _muatPetugas() async {
    try {
      final d = await SesiScope.of(context).api.daftarPengguna(peran: 'petugas', perHalaman: 50);
      final aktif = (d['data'] as List)
          .cast<Json>()
          .where((p) => p['status_aktif'] == true && p['menunggu_aktivasi'] != true)
          .toList();
      // Petugas yang dipilih dari Kelola Akun selalu ada di pilihan walau tidak termasuk 50 akun pertama.
      final dipilih = widget.penerima;
      if (dipilih != null && !aktif.any((p) => p['id_pengguna'] == dipilih['id_pengguna'])) aktif.insert(0, dipilih);
      if (mounted) setState(() => _petugas = aktif);
    } on ApiGalat catch (e) {
      if (mounted) setState(() => _galat = e.pesan);
    }
  }

  bool get _berubah => _judul.text.isNotEmpty || _isi.text.isNotEmpty || (_penerima != widget.idPenerima);

  Future<void> _kirim() async {
    setState(() => _galat = null);
    if (!_form.currentState!.validate()) return;
    if (_jenis == 'pesan' && _penerima == null) {
      setState(() => _galat = 'Pilih petugas penerima pesan.');
      return;
    }
    setState(() => _proses = true);
    try {
      final d = await SesiScope.of(context).api.kirimPesanAdmin(
        _jenis,
        _judul.text.trim(),
        _isi.text.trim(),
        idPenerima: _jenis == 'pesan' ? _penerima : null,
      );
      if (mounted) Navigator.pop(context, d['pesan'] as String);
    } on ApiGalat catch (e) {
      if (mounted) {
        setState(() {
          _galat = e.pesan;
          _proses = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final petugas = _petugas;
    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            children: [
              const KepalaSub('Kirim Pesan'),
              const JudulHalaman(
                'Kirim Pesan',
                'Pesan masuk ke lonceng dan notifikasi ponsel petugas, dan petugas dapat membalasnya.',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const LabelIsian('Jenis'),
                    const SizedBox(height: 6),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: 'pemberitahuan',
                          icon: Icon(Icons.campaign_outlined),
                          label: Text('Semua petugas'),
                        ),
                        ButtonSegment(value: 'pesan', icon: Icon(Icons.person_outline), label: Text('Satu petugas')),
                      ],
                      selected: {_jenis},
                      onSelectionChanged: _proses ? null : (v) => setState(() => _jenis = v.first),
                    ),
                    const SizedBox(height: 14),
                    if (_jenis == 'pesan') ...[
                      IsianBerlabel(
                        'Petugas penerima',
                        child: petugas == null
                            ? const LinearProgressIndicator(color: Warna.brand700)
                            : DropdownButtonFormField<int>(
                                initialValue: _penerima,
                                isExpanded: true,
                                hint: const Text('Pilih petugas yang dihubungi'),
                                items: [
                                  for (final p in petugas)
                                    DropdownMenuItem(
                                      value: p['id_pengguna'] as int,
                                      child: Text('${p['nama']} (@${p['username']})'),
                                    ),
                                ],
                                onChanged: _proses ? null : (v) => setState(() => _penerima = v),
                              ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    IsianBerlabel(
                      'Judul',
                      child: TextFormField(
                        controller: _judul,
                        maxLength: 120,
                        textCapitalization: TextCapitalization.sentences,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: _jenis == 'pemberitahuan'
                              ? 'Misalnya: Hasil rapat pemeriksaan 30 November'
                              : 'Misalnya: Catatan tindak lanjut perlu dilengkapi',
                          counterText: '',
                        ),
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Judul wajib diisi.' : null,
                      ),
                    ),
                    const SizedBox(height: 14),
                    IsianBerlabel(
                      'Isi pesan',
                      child: TextFormField(
                        controller: _isi,
                        minLines: 4,
                        maxLines: 8,
                        maxLength: 2000,
                        textCapitalization: TextCapitalization.sentences,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'Misalnya: Untuk pemeriksaan harap dilakukan secara teliti berdasarkan hasil rapat',
                        ),
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Isi pesan wajib diisi.' : null,
                      ),
                    ),
                    if (_galat != null) ...[const SizedBox(height: 14), KotakPesan(_galat!)],
                    const SizedBox(height: 8),
                    BarisReset(
                      adaWajib: false,
                      keteranganReset: 'Kosongkan judul, isi, dan penerima',
                      onReset: _proses || !_berubah
                          ? null
                          : () {
                              _judul.clear();
                              _isi.clear();
                              setState(() {
                                _penerima = widget.idPenerima;
                                _galat = null;
                              });
                            },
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
                      label: Text(_jenis == 'pemberitahuan' ? 'Kirim ke Semua Petugas' : 'Kirim Pesan'),
                    ),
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

/// Rincian pesan admin. Petugas: isi pesan dan percakapannya dengan admin. Admin: isi pesan dan daftar penerima;
/// percakapan satu petugas dibuka dengan `idPetugas`.
class HalamanRincianPesanAdmin extends StatefulWidget {
  const HalamanRincianPesanAdmin({super.key, required this.idPesan, this.idPetugas});
  final int idPesan;
  final int? idPetugas;

  @override
  State<HalamanRincianPesanAdmin> createState() => _HalamanRincianPesanAdminState();
}

class _HalamanRincianPesanAdminState extends State<HalamanRincianPesanAdmin> {
  final _isi = TextEditingController();
  Json? _data;
  String? _galat;
  bool _mengirim = false;
  bool _awal = true;
  // Balasan sendiri yang sedang diubah; bilah ketik berubah menjadi mode ubah.
  Json? _diubah;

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
      final d = await SesiScope.of(context).api.pesanAdmin(widget.idPesan, petugas: widget.idPetugas);
      if (mounted) {
        setState(() {
          _data = d;
          _galat = null;
        });
      }
    } on ApiGalat catch (e) {
      if (mounted) setState(() => _galat = e.pesan);
    }
  }

  Future<void> _kirim() async {
    final teks = _isi.text.trim();
    if (teks.isEmpty) return;
    setState(() => _mengirim = true);
    try {
      final api = SesiScope.of(context).api;
      final diubah = _diubah;
      if (diubah == null) {
        await api.balasPesanAdmin(widget.idPesan, teks, idPetugas: widget.idPetugas);
      } else {
        await api.ubahBalasanPesanAdmin(widget.idPesan, diubah['id_balasan'] as int, teks);
      }
      _isi.clear();
      if (mounted) setState(() => _diubah = null);
      if (diubah != null && mounted) pesan(context, 'Balasan diubah.');
      await _muat();
    } on ApiGalat catch (e) {
      if (mounted) pesan(context, e.pesan, galat: true);
    } finally {
      if (mounted) setState(() => _mengirim = false);
    }
  }

  /// Tekan lama balasan sendiri: ubah atau hapus, kapan saja.
  Future<void> _menuBalasan(Json b) async {
    final pilihan = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Balasan Anda',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Warna.brand900),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Ubah balasan'),
              onTap: () => Navigator.pop(context, 'ubah'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Warna.galatTeks),
              title: const Text('Hapus balasan', style: TextStyle(color: Warna.galatTeks)),
              onTap: () => Navigator.pop(context, 'hapus'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || pilihan == null) return;
    if (pilihan == 'ubah') {
      setState(() => _diubah = b);
      _isi.text = b['isi'] as String;
      return;
    }
    final ya = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus balasan ini?'),
        content: const Text('Balasan hilang dari percakapan dan pihak lain melihat tulisan "Balasan dihapus".'),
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
      await SesiScope.of(context).api.hapusBalasanPesanAdmin(widget.idPesan, b['id_balasan'] as int);
      if (!mounted) return;
      if (_diubah?['id_balasan'] == b['id_balasan']) {
        _isi.clear();
        setState(() => _diubah = null);
      }
      pesan(context, 'Balasan dihapus.');
    } on ApiGalat catch (e) {
      if (mounted) pesan(context, e.pesan, galat: true);
    }
    await _muat();
  }

  Future<void> _bukaPercakapan(int idPetugas) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HalamanRincianPesanAdmin(idPesan: widget.idPesan, idPetugas: idPetugas),
      ),
    );
    if (mounted) await _muat();
  }

  @override
  Widget build(BuildContext context) {
    final admin = SesiScope.of(context).admin;
    final d = _data;
    final judulHalaman = admin && widget.idPetugas == null ? 'Rincian Pesan' : 'Percakapan';
    if (d == null) {
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              KepalaSub(judulHalaman),
              Expanded(
                child: _galat != null
                    ? Kondisi.galat(pesan: _galat!, onTombol: _muat)
                    : const Kondisi.memuat(pesan: 'Memuat pesan...'),
              ),
            ],
          ),
        ),
      );
    }
    final p = d['pesan'] as Json;
    final percakapan = d['balasan'] != null;
    final balasan = ((d['balasan'] as List?) ?? const []).cast<Json>();
    final penerima = ((d['penerima'] as List?) ?? const []).cast<Json>();
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            KepalaSub(judulHalaman),
            Expanded(
              child: RefreshIndicator(
                color: Warna.brand700,
                onRefresh: _muat,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  children: [
                    _kepala(p, d['petugas'] as Json?),
                    const SizedBox(height: 16),
                    if (percakapan) ...[
                      if (balasan.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            admin
                                ? 'Petugas belum membalas pesan ini.'
                                : 'Belum ada balasan. Tulis balasan untuk admin di bawah.',
                            style: const TextStyle(color: Warna.bodyLemah),
                          ),
                        ),
                      for (final b in balasan)
                        _Gelembung(b, onTekanLama: b['dapat_diubah'] == true ? () => _menuBalasan(b) : null),
                      if (balasan.any((b) => b['dapat_diubah'] == true))
                        const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Text(
                            'Tekan lama balasan Anda untuk mengubah atau menghapusnya.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: Warna.bodyLemah),
                          ),
                        ),
                    ] else ...[
                      Text(
                        'Penerima (${penerima.length})',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Warna.brand900),
                      ),
                      const SizedBox(height: 8),
                      for (final o in penerima)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () => _bukaPercakapan(o['id_pengguna'] as int),
                              borderRadius: BorderRadius.circular(radius),
                              child: Kartu(
                                padding: const EdgeInsets.all(12),
                                child: Row(
                                  children: [
                                    Avatar(fmt.inisial(o['nama'] as String), ukuran: 36),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            o['nama'] as String,
                                            style: const TextStyle(fontWeight: FontWeight.w700),
                                          ),
                                          Text(
                                            o['balasan_terakhir'] == null
                                                ? (o['dibaca'] == true
                                                      ? 'Sudah dibaca, belum membalas'
                                                      : 'Belum dibaca')
                                                : '${(o['balasan_terakhir'] as Json)['milik_saya'] == true ? 'Anda: ' : ''}'
                                                      '${(o['balasan_terakhir'] as Json)['isi']}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontSize: 13, color: Warna.bodyLemah),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      '${o['jumlah_balasan']} balasan',
                                      style: const TextStyle(fontSize: 13, color: Warna.bodyLemah),
                                    ),
                                    const Icon(Icons.chevron_right, color: Warna.bodyLemah),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
            if (percakapan)
              BilahKetik(
                isi: _isi,
                petunjuk: admin ? 'Tulis balasan untuk petugas' : 'Tulis balasan untuk admin',
                mengirim: _mengirim,
                onKirim: _kirim,
                onUbah: () => setState(() {}),
                tooltipKirim: _diubah == null ? 'Kirim balasan' : 'Simpan perubahan',
                ikonKirim: _diubah == null ? Icons.send : Icons.check,
                konteks: _diubah == null ? null : 'Mengubah balasan',
                ikonKonteks: Icons.edit_outlined,
                tooltipBatal: 'Batal mengubah',
                onBatal: () {
                  _isi.clear();
                  setState(() => _diubah = null);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _kepala(Json p, Json? petugas) => Kartu(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(p['jenis'] == 'pemberitahuan' ? Icons.campaign_outlined : Icons.mail_outline, color: Warna.brand700),
            const SizedBox(width: 8),
            Lencana(_labelJenis[p['jenis']] ?? '${p['jenis']}'),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          p['judul'] as String,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Warna.brand900),
        ),
        const SizedBox(height: 4),
        Text(
          'Dari ${(p['pengirim'] as Json)['nama']}${petugas == null ? '' : ' kepada ${petugas['nama']}'} · '
          '${fmt.waktu(p['dibuat_pada'] as String)}',
          style: const TextStyle(fontSize: 13, color: Warna.bodyLemah),
        ),
        const SizedBox(height: 10),
        Text(p['isi'] as String, style: const TextStyle(fontSize: 15, height: 1.45)),
      ],
    ),
  );
}

class _Gelembung extends StatelessWidget {
  const _Gelembung(this.b, {this.onTekanLama});
  final Json b;
  final VoidCallback? onTekanLama;

  @override
  Widget build(BuildContext context) {
    final saya = b['milik_saya'] == true;
    final dihapus = b['dihapus'] == true;
    final orang = b['pengirim'] as Json;
    final isiTerang = saya && !dihapus;
    final waktu = [fmt.waktu(b['dikirim_pada'] as String), if (b['diubah'] == true && !dihapus) 'diubah'].join(' · ');
    return Align(
      alignment: saya ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
        child: Semantics(
          onLongPressHint: onTekanLama == null ? null : 'ubah atau hapus balasan',
          child: GestureDetector(
            onLongPress: onTekanLama,
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              decoration: BoxDecoration(
                color: dihapus ? Warna.latar : (saya ? Warna.brand700 : Warna.permukaan),
                border: isiTerang ? null : Border.all(color: Warna.garis),
                borderRadius: BorderRadius.circular(radius),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!saya)
                    Text(
                      orang['nama'] as String,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Warna.brand900),
                    ),
                  if (dihapus)
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.block, size: 16, color: Warna.bodyLemah),
                        SizedBox(width: 6),
                        Text(
                          'Balasan dihapus',
                          style: TextStyle(fontStyle: FontStyle.italic, color: Warna.bodyLemah),
                        ),
                      ],
                    )
                  else
                    Text(
                      b['isi'] as String,
                      style: TextStyle(fontSize: 15, height: 1.4, color: isiTerang ? Colors.white : Warna.body),
                    ),
                  const SizedBox(height: 2),
                  Text(waktu, style: TextStyle(fontSize: 11, color: isiTerang ? Colors.white70 : Warna.bodyLemah)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

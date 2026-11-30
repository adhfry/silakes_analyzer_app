import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api.dart';
import '../format.dart' as fmt;
import '../main.dart';
import '../tema.dart';
import '../widget/berkas.dart';
import '../widget/foto_akun.dart';
import '../widget/isian.dart';
import '../widget/kode_otp.dart';
import '../widget/umum.dart';
import 'akun.dart';
import 'dashboard.dart';
import 'pesan_admin.dart';
import 'tiket.dart';
import '../sesi.dart';

/// Menu admin sesuai use case admin: dashboard, mengelola akun pengguna, mengatur ambang deteksi, dan
/// menjalankan sinkronisasi data (yang mencakup deteksi anomali), serta akun untuk logout.
class ShellAdmin extends StatefulWidget {
  const ShellAdmin({super.key});

  @override
  State<ShellAdmin> createState() => _ShellAdminState();
}

class _ShellAdminState extends State<ShellAdmin> {
  int _menu = 0;
  // Kunci berganti setiap kali tab dibuka agar data tab selalu baru.
  final _versi = [0, 0, 0, 0];
  Sesi? _sesi;

  // Tab yang diminta dari lonceng notifikasi, misalnya akun undangan yang baru aktif.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = SesiScope.of(context);
    if (!identical(s, _sesi)) {
      _sesi?.removeListener(_cekTab);
      _sesi = s..addListener(_cekTab);
    }
  }

  @override
  void dispose() {
    _sesi?.removeListener(_cekTab);
    super.dispose();
  }

  void _cekTab() {
    final i = const {'beranda': 0, 'pengguna': 1, 'sinkronisasi': 2, 'akun': 3}[_sesi?.tabDiminta];
    if (i == null) return;
    _sesi!.ambilTab();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _pilih(i);
    });
  }

  void _pilih(int i) => setState(() {
    _menu = i;
    _versi[i]++;
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: _menu,
          children: [
            BerandaAdmin(key: ValueKey('b${_versi[0]}'), keMenu: _pilih),
            HalamanPengguna(key: ValueKey('p${_versi[1]}'), kembali: () => _pilih(0)),
            HalamanSinkronisasi(key: ValueKey('s${_versi[2]}'), kembali: () => _pilih(0)),
            HalamanAkun(kembali: () => _pilih(0)),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _menu,
        onDestinationSelected: _pilih,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Beranda'),
          NavigationDestination(icon: Icon(Icons.group_outlined), selectedIcon: Icon(Icons.group), label: 'Pengguna'),
          NavigationDestination(icon: Icon(Icons.sync), label: 'Sinkronisasi'),
          NavigationDestination(
            icon: Icon(Icons.account_circle_outlined),
            selectedIcon: Icon(Icons.account_circle),
            label: 'Akun',
          ),
        ],
      ),
    );
  }
}

String rentangWaktu(String? mulai, String? selesai) {
  if (mulai == null) return '-';
  return '${fmt.waktu(mulai)}–${fmt.jam(selesai)}';
}

class BerandaAdmin extends StatelessWidget {
  const BerandaAdmin({super.key, required this.keMenu});
  final void Function(int) keMenu;

  @override
  Widget build(BuildContext context) {
    final api = SesiScope.of(context).api;
    return Pemuat<Json>(
      ambil: api.ringkasanAdmin,
      isi: (context, d, muatUlang) {
        final m = d['model_aktif'] as Json?;
        final s = d['sinkronisasi_terakhir'] as Json?;
        return ListView(
          children: [
            KepalaUtama(keAkun: () => keMenu(3)),
            const JudulHalaman(
              'Selamat datang,',
              'Kelola akun, ambang deteksi, dan sinkronisasi data.',
              subjudul: 'Admin',
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Kartu(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Model Aktif', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                                const SizedBox(height: 6),
                                Text(
                                  m == null ? 'Belum ada' : 'XGBoost',
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                    color: Warna.brand900,
                                  ),
                                ),
                                Text(
                                  m == null ? 'Impor model di server' : 'Versi ${m['versi']}',
                                  style: const TextStyle(fontSize: 12, color: Warna.bodyLemah),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Kartu(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Ambang Deteksi',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  m == null ? '-' : fmt.peluang(m['ambang'] as num),
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                    color: Warna.brand900,
                                    fontFeatures: angkaTabular,
                                  ),
                                ),
                                const Text(
                                  'Peluang > ambang = perlu ditinjau',
                                  style: TextStyle(fontSize: 12, color: Warna.bodyLemah),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Kartu(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        JudulKartu(
                          'Sinkronisasi Terakhir',
                          kanan: s == null
                              ? null
                              : const Text(
                                  'Berhasil',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Warna.amanTeks),
                                ),
                        ),
                        const SizedBox(height: 12),
                        if (s == null)
                          const Text('Belum ada sinkronisasi yang berhasil.', style: TextStyle(color: Warna.bodyLemah))
                        else ...[
                          Row(
                            children: [
                              _Angka('${s['jumlah_profil']}', 'Profil diproses'),
                              _Angka('${s['perlu_ditinjau']}', 'Perlu ditinjau', warna: Warna.ditinjauTeks),
                              _Angka('${s['tidak_ada_indikasi']}', 'Tidak ada indikasi', warna: Warna.amanTeks),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            rentangWaktu(s['waktu_mulai'] as String?, s['waktu_selesai'] as String?),
                            style: const TextStyle(fontSize: 13, color: Warna.bodyLemah),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  KartuMenu(
                    Icons.analytics_outlined,
                    'Dashboard Analitik',
                    'Tren, pola anomali, tindak lanjut, laporan PDF',
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HalamanDashboard())),
                  ),
                  const SizedBox(height: 10),
                  KartuMenu(
                    Icons.support_agent,
                    'Tiket Layanan Pelanggan',
                    'Balas saran, kritik, dan laporan bug petugas',
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HalamanDaftarTiket())),
                  ),
                  const SizedBox(height: 10),
                  KartuMenu(
                    Icons.campaign_outlined,
                    'Pemberitahuan dan Pesan',
                    'Kirim pemberitahuan atau pesan ke petugas',
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HalamanPesanAdmin())),
                  ),
                  const SizedBox(height: 10),
                  KartuMenu(
                    Icons.manage_accounts_outlined,
                    'Kelola Akun Pengguna',
                    'Undang, ubah, nonaktifkan, dan hapus akun',
                    () => keMenu(1),
                  ),
                  const SizedBox(height: 10),
                  KartuMenu(
                    Icons.tune,
                    'Atur Ambang Deteksi',
                    'Ambang peluang pada model aktif',
                    m == null
                        ? null
                        : () async {
                            await Navigator.push(context, MaterialPageRoute(builder: (_) => const HalamanAmbang()));
                            await muatUlang();
                          },
                  ),
                  const SizedBox(height: 10),
                  KartuMenu(
                    Icons.sync,
                    'Sinkronisasi Data',
                    'Baca surat hasil baru dan jalankan deteksi',
                    () => keMenu(2),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Angka extends StatelessWidget {
  const _Angka(this.nilai, this.label, {this.warna});
  final String nilai;
  final String label;
  final Color? warna;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Text(
          nilai,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: warna ?? Warna.brand900,
            fontFeatures: angkaTabular,
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: Warna.bodyLemah),
        ),
      ],
    ),
  );
}

/// Label pil filter peran, sama dengan label pada berkas unduhan dari layanan.
const labelPeran = {'': 'Semua Peran', 'admin': 'Admin Saja', 'petugas': 'Petugas Saja'};

class HalamanPengguna extends StatefulWidget {
  const HalamanPengguna({
    super.key,
    required this.kembali,
    this.bagikan = bagikanBerkas,
    this.pemilihFoto = pilihFotoBawaan,
  });
  final VoidCallback kembali;
  final PembagiBerkas bagikan;
  final PemilihFoto pemilihFoto;

  @override
  State<HalamanPengguna> createState() => _HalamanPenggunaState();
}

class _HalamanPenggunaState extends State<HalamanPengguna> {
  final _cari = TextEditingController();
  Timer? _jeda;
  String _peran = '';
  int _halaman = 1;
  Json? _data;
  bool _memuat = false;
  bool _mengunduh = false;
  String? _galat;
  // Nomor permintaan terakhir: jawaban permintaan lama (misalnya pencarian sebelum huruf terakhir diketik) dibuang.
  int _nomor = 0;
  final Set<int> _mengubah = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _muat());
  }

  @override
  void dispose() {
    _jeda?.cancel();
    _cari.dispose();
    super.dispose();
  }

  Future<void> _muat({int? halaman}) async {
    final nomor = ++_nomor;
    setState(() {
      _memuat = true;
      _galat = null;
    });
    try {
      final r = await SesiScope.of(context).api
          .daftarPengguna(peran: _peran, cari: _cari.text.trim(), halaman: halaman ?? _halaman);
      if (!mounted || nomor != _nomor) return;
      setState(() {
        _data = r;
        _halaman = r['halaman'] as int;
      });
    } on ApiGalat catch (e) {
      if (mounted && nomor == _nomor) setState(() => _galat = e.pesan);
    } finally {
      if (mounted && nomor == _nomor) setState(() => _memuat = false);
    }
  }

  void _ubahCari(String _) {
    _jeda?.cancel();
    _jeda = Timer(const Duration(milliseconds: 400), () => _muat(halaman: 1));
  }

  void _hapusSaringan() {
    _jeda?.cancel();
    _cari.clear();
    setState(() => _peran = '');
    _muat(halaman: 1);
  }

  Future<void> _buka([Json? p]) async {
    // Fokus pencarian dilepas agar papan ketik tidak terbuka sendiri saat kembali dari form.
    FocusScope.of(context).unfocus();
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => FormPengguna(pengguna: p, pemilihFoto: widget.pemilihFoto),
      ),
    );
    if (ok == true && mounted) await _muat();
  }

  Future<void> _ubahAktif(Json p, bool aktif) async {
    final id = p['id_pengguna'] as int;
    setState(() => _mengubah.add(id));
    try {
      await SesiScope.of(context).api.ubahPengguna(id, {'status_aktif': aktif});
      if (!mounted) return;
      pesan(context, aktif ? 'Akun ${p['username']} diaktifkan.' : 'Akun ${p['username']} dinonaktifkan.');
      await _muat();
    } on ApiGalat catch (e) {
      if (mounted) pesan(context, e.pesan, galat: true);
    } finally {
      if (mounted) setState(() => _mengubah.remove(id));
    }
  }

  String get _keteranganSaringan {
    final q = _cari.text.trim();
    return '${labelPeran[_peran]}${q.isEmpty ? '' : ', pencarian "$q"'}, ${_data?['total'] ?? 0} akun';
  }

  Future<void> _unduh() async {
    final format = await showModalBottomSheet<String>(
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
                'Unduh daftar akun',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Warna.brand900),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Sesuai filter: $_keteranganSaringan.',
                style: const TextStyle(fontSize: 13, color: Warna.bodyLemah),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.table_chart_outlined, color: Warna.brand700),
              title: const Text('Excel (.xlsx)'),
              subtitle: const Text('Untuk diolah di Excel atau Google Sheets'),
              onTap: () => Navigator.pop(context, 'xlsx'),
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined, color: Warna.brand700),
              title: const Text('PDF'),
              subtitle: const Text('Untuk dicetak atau dibagikan sebagai laporan'),
              onTap: () => Navigator.pop(context, 'pdf'),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Text(
                'Berkas memuat nama, username, peran, email, dan status akun. Kata sandi tidak pernah ikut.',
                style: TextStyle(fontSize: 13, color: Warna.bodyLemah),
              ),
            ),
          ],
        ),
      ),
    );
    if (format == null || !mounted) return;
    final api = SesiScope.of(context).api;
    setState(() => _mengunduh = true);
    try {
      final b = await api.unduhPengguna(format, peran: _peran, cari: _cari.text.trim());
      await widget.bagikan(b.isi, b.nama);
      if (mounted) pesan(context, 'Berkas ${b.nama} siap dibagikan atau disimpan.');
    } on ApiGalat catch (e) {
      if (mounted) pesan(context, e.pesan, galat: true);
    } on Exception {
      if (mounted) pesan(context, 'Berkas tidak dapat disimpan atau dibagikan dari ponsel ini.', galat: true);
    } finally {
      if (mounted) setState(() => _mengunduh = false);
    }
  }

  Widget _pil(String nilai) => PilFilter(
    label: labelPeran[nilai]!,
    jumlah: (_data?['jumlah_peran'] as Json?)?[nilai.isEmpty ? 'semua' : nilai],
    dipilih: _peran == nilai,
    onPilih: () {
      setState(() => _peran = nilai);
      _muat(halaman: 1);
    },
  );

  Widget _kartu(Json p, int saya) {
    final id = p['id_pengguna'] as int;
    final aktif = p['status_aktif'] == true;
    final email = p['email'] as String?;
    return Kartu(
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
      child: Row(
        children: [
          Avatar(fmt.inisial(p['nama'] as String), ukuran: 46, foto: fotoAkun(context, p)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p['nama'] as String, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                Text('@${p['username']}', style: const TextStyle(fontSize: 13, color: Warna.bodyLemah)),
                if (email != null)
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, color: Warna.bodyLemah),
                        ),
                      ),
                      if (p['email_terverifikasi'] == true) ...[
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.verified_outlined,
                          size: 16,
                          color: Warna.amanTeks,
                          semanticLabel: 'email terverifikasi',
                        ),
                      ],
                    ],
                  ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Lencana(p['peran'] == 'admin' ? 'Admin' : 'Petugas'),
                    if (p['menunggu_aktivasi'] == true)
                      const Lencana('Menunggu aktivasi')
                    else
                      Lencana(aktif ? 'Aktif' : 'Nonaktif', isi: aktif),
                    if (id == saya) const Lencana('Akun Anda'),
                  ],
                ),
              ],
            ),
          ),
          // Akun sendiri tidak dapat dinonaktifkan, sehingga sakelarnya tidak ditampilkan; statusnya terbaca dari lencana.
          if (id != saya)
            Tooltip(
              message: aktif ? 'Nonaktifkan akun ${p['username']}' : 'Aktifkan akun ${p['username']}',
              child: Semantics(
                label: 'Status aktif akun ${p['username']}',
                child: Switch(
                  value: aktif,
                  activeThumbColor: Warna.brand700,
                  onChanged: _mengubah.contains(id) ? null : (v) => _ubahAktif(p, v),
                ),
              ),
            ),
          IconButton(
            tooltip: 'Ubah akun ${p['username']}',
            onPressed: () => _buka(p),
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
    );
  }

  Widget _paginasi(int total) {
    final akhir = (_data?['total_halaman'] as int?) ?? 1;
    final per = (_data?['per_halaman'] as int?) ?? 10;
    final awal = (_halaman - 1) * per + 1;
    final ujung = (awal + per - 1).clamp(0, total);
    return Column(
      children: [
        Text(
          'Menampilkan $awal sampai $ujung dari $total akun',
          style: const TextStyle(fontSize: 13, color: Warna.bodyLemah),
        ),
        if (akhir > 1) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _memuat || _halaman <= 1 ? null : () => _muat(halaman: _halaman - 1),
                  icon: const Icon(Icons.chevron_left),
                  label: const Text('Sebelumnya'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  '$_halaman / $akhir',
                  semanticsLabel: 'Halaman $_halaman dari $akhir',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: angkaTabular),
                ),
              ),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _memuat || _halaman >= akhir ? null : () => _muat(halaman: _halaman + 1),
                  icon: const Icon(Icons.chevron_right),
                  iconAlignment: IconAlignment.end,
                  label: const Text('Berikutnya'),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final saya = SesiScope.of(context).pengguna!['id_pengguna'] as int;
    final daftar = ((_data?['data'] as List?) ?? const []).cast<Json>();
    final total = (_data?['total'] as int?) ?? 0;
    final adaSaring = _cari.text.trim().isNotEmpty || _peran.isNotEmpty;

    Widget isi;
    if (_data == null && _galat != null) {
      isi = Kondisi.galat(pesan: _galat!, onTombol: _muat);
    } else if (_data == null) {
      isi = const Kondisi.memuat(pesan: 'Memuat daftar akun...');
    } else if (daftar.isEmpty) {
      isi = Kondisi.kosong(
        judul: adaSaring ? 'Tidak ada akun yang cocok' : 'Belum ada akun',
        pesan: adaSaring
            ? 'Periksa ejaan nama atau username, atau pilih Semua Peran.'
            : 'Tambahkan akun petugas atau admin dengan tombol Tambah Akun.',
        tombol: adaSaring ? 'Hapus pencarian dan filter' : null,
        onTombol: adaSaring ? _hapusSaringan : null,
      );
    } else {
      isi = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Galat saat memuat ulang ditampilkan di atas data terakhir, bukan menggantinya.
          if (_galat != null) ...[KotakPesan(_galat!), const SizedBox(height: 10)],
          for (final p in daftar) ...[_kartu(p, saya), const SizedBox(height: 10)],
          _paginasi(total),
        ],
      );
    }

    return RefreshIndicator(
      color: Warna.brand700,
      onRefresh: _muat,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          KepalaSub('Kelola Akun Pengguna', kembali: widget.kembali),
          const JudulHalaman('Kelola Akun Pengguna', 'Akun petugas laboratorium dan admin.'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _cari,
                  onChanged: (v) {
                    setState(() {});
                    _ubahCari(v);
                  },
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Cari nama atau username',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _cari.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Hapus pencarian',
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _cari.clear();
                              setState(() {});
                              _jeda?.cancel();
                              _muat(halaman: 1);
                            },
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                // Membungkus ke baris berikutnya pada layar sempit, sehingga tidak ada pil yang terpotong.
                Wrap(spacing: 8, runSpacing: 8, children: [_pil(''), _pil('admin'), _pil('petugas')]),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _data == null ? ' ' : '$total akun',
                        style: const TextStyle(fontSize: 13, color: Warna.bodyLemah),
                      ),
                    ),
                    Tooltip(
                      message: total == 0
                          ? 'Tidak ada akun untuk diunduh pada filter ini'
                          : 'Unduh daftar sesuai filter sebagai Excel atau PDF',
                      child: OutlinedButton.icon(
                        // Tema membuat tombol selebar layar; di dalam baris lebarnya mengikuti isi.
                        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                        onPressed: _mengunduh || _data == null || total == 0 ? null : _unduh,
                        icon: _mengunduh
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Warna.brand700),
                              )
                            : const Icon(Icons.download_outlined),
                        label: Text(_mengunduh ? 'Menyiapkan...' : 'Unduh'),
                      ),
                    ),
                  ],
                ),
                SizedBox(
                  height: 4,
                  child: _memuat && _data != null ? const LinearProgressIndicator(color: Warna.brand700) : null,
                ),
                const SizedBox(height: 8),
                isi,
                const SizedBox(height: 12),
                const KotakInfo(
                  'Akun baru menerima email undangan dan membuat kata sandinya sendiri. Akun nonaktif dan '
                  'akun yang dihapus tidak dapat dipakai untuk masuk.',
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => _buka(),
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah Akun'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

final _polaEmail = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

class FormPengguna extends StatefulWidget {
  const FormPengguna({super.key, this.pengguna, this.pemilihFoto = pilihFotoBawaan});
  final Json? pengguna;
  final PemilihFoto pemilihFoto;

  @override
  State<FormPengguna> createState() => _FormPenggunaState();
}

class _FormPenggunaState extends State<FormPengguna> {
  final _form = GlobalKey<FormState>();
  late final _nama = TextEditingController(text: _awal('nama'));
  late final _username = TextEditingController(text: _awal('username'));
  late final _email = TextEditingController(text: _awal('email'));
  late final _akunSilakes = TextEditingController(text: _awal('akun_silakes'));
  late String _peran = _peranAwal;
  bool _proses = false;
  // Setelah percobaan simpan pertama, pesan galat diperbarui setiap kali isian diubah.
  bool _sudahDicoba = false;

  // Foto dipilih dulu lalu diunggah atau dihapus saat Simpan, sehingga tombol Reset juga membatalkan foto.
  Uint8List? _fotoIsi;
  String? _fotoNama;
  bool _hapusFoto = false;

  bool _mengirimUndangan = false;
  DateTime? _kirimUlangPada;
  Timer? _detak;

  // Pencarian email pegawai SiLAKES saat username SiLAKES diketik. Nomor permintaan membuang jawaban lama.
  Timer? _jedaSilakes;
  int _nomorSilakes = 0;
  bool _mencariSilakes = false;
  String? _infoSilakes;
  bool _infoSilakesGalat = false;

  bool get _baru => widget.pengguna == null;
  bool get _menungguAktivasi => widget.pengguna?['menunggu_aktivasi'] == true;
  bool get _akunSendiri => !_baru && widget.pengguna!['id_pengguna'] == SesiScope.of(context).pengguna?['id_pengguna'];
  bool get _adaFotoTersimpan => widget.pengguna?['ada_foto'] == true;
  bool get _emailTerverifikasi => widget.pengguna?['email_terverifikasi'] == true;

  /// Petugas yang sudah aktif dapat dihubungi admin; akun yang belum aktivasi atau nonaktif belum dapat menerima pesan.
  bool get _dapatDihubungi =>
      !_baru &&
      widget.pengguna!['peran'] == 'petugas' &&
      widget.pengguna!['status_aktif'] == true &&
      !_menungguAktivasi;

  Future<void> _hubungi() async {
    final hasil = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => FormPesanAdmin(penerima: widget.pengguna)),
    );
    if (hasil != null && mounted) pesan(context, hasil);
  }

  String _awal(String kunci) => (widget.pengguna?[kunci] as String?) ?? '';
  String get _peranAwal => (widget.pengguna?['peran'] as String?) ?? 'petugas';

  bool get _berubah =>
      _nama.text != _awal('nama') ||
      _username.text != _awal('username') ||
      _email.text != _awal('email') ||
      _akunSilakes.text != _awal('akun_silakes') ||
      _peran != _peranAwal ||
      _fotoIsi != null ||
      _hapusFoto;

  @override
  void initState() {
    super.initState();
    _detak = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && sisaDetik(_kirimUlangPada) > 0) setState(() {});
    });
  }

  @override
  void dispose() {
    _detak?.cancel();
    _jedaSilakes?.cancel();
    for (final c in [_nama, _username, _email, _akunSilakes]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Akun baru: isian dikosongkan. Ubah akun: isian kembali ke data akun tersimpan, dan foto pilihan dibatalkan.
  void _reset() {
    _form.currentState!.reset();
    _nama.text = _awal('nama');
    _username.text = _awal('username');
    _email.text = _awal('email');
    _akunSilakes.text = _awal('akun_silakes');
    _jedaSilakes?.cancel();
    _nomorSilakes++;
    setState(() {
      _peran = _peranAwal;
      _sudahDicoba = false;
      _mencariSilakes = false;
      _infoSilakes = null;
      _fotoIsi = null;
      _fotoNama = null;
      _hapusFoto = false;
    });
  }

  Future<void> _menuFoto() async {
    final adaFoto = _fotoIsi != null || (_adaFotoTersimpan && !_hapusFoto);
    final pilihan = await menuFoto(context, adaFoto: adaFoto, judul: _baru ? 'Foto akun baru' : 'Foto akun');
    if (!mounted || pilihan == null) return;
    if (pilihan == PilihanFoto.hapus) {
      setState(() {
        _fotoIsi = null;
        _fotoNama = null;
        _hapusFoto = _adaFotoTersimpan;
      });
      return;
    }
    final foto = await ambilFoto(
      context,
      widget.pemilihFoto,
      pilihan == PilihanFoto.kamera ? ImageSource.camera : ImageSource.gallery,
    );
    if (foto == null || !mounted) return;
    setState(() {
      _fotoIsi = foto.isi;
      _fotoNama = foto.nama;
      _hapusFoto = false;
    });
  }

  String get _keteranganFoto {
    if (_fotoIsi != null) return 'Foto baru diunggah saat akun disimpan.';
    if (_hapusFoto) return 'Foto dihapus saat perubahan disimpan. Inisial nama tampil sebagai pengganti.';
    return switch (widget.pengguna?['foto_sumber']) {
      _ when !_adaFotoTersimpan => 'Belum ada foto. Inisial nama tampil sebagai pengganti.',
      'silakes' => 'Foto diambil dari data pegawai SiLAKES.',
      'unggah' => 'Foto diunggah dari aplikasi.',
      _ => 'Foto akun tersimpan.',
    };
  }

  void _ubahAkunSilakes(String _) {
    _jedaSilakes?.cancel();
    _jedaSilakes = Timer(const Duration(milliseconds: 700), _cariPegawai);
  }

  /// Email pegawai SiLAKES langsung mengisi isian Email. Email yang sudah terverifikasi tidak diganti.
  Future<void> _cariPegawai() async {
    _jedaSilakes?.cancel();
    final akun = _akunSilakes.text.trim().toLowerCase();
    final nomor = ++_nomorSilakes;
    if (!RegExp(r'^[a-z0-9._@-]{3,60}$').hasMatch(akun)) {
      setState(() {
        _mencariSilakes = false;
        _infoSilakes = null;
      });
      return;
    }
    setState(() {
      _mencariSilakes = true;
      _infoSilakes = null;
    });
    try {
      final r = await SesiScope.of(context).api
          .pegawaiSilakes(akun, idPengguna: widget.pengguna?['id_pengguna'] as int?);
      if (!mounted || nomor != _nomorSilakes) return;
      final email = r['email'] as String?;
      setState(() {
        _infoSilakesGalat = false;
        if (_emailTerverifikasi) {
          _infoSilakes = 'Pegawai ditemukan. Email akun sudah terverifikasi, sehingga tidak diganti.';
        } else if (email == null) {
          _infoSilakesGalat = true;
          _infoSilakes = 'Pegawai ditemukan, tetapi belum memiliki email di SiLAKES. Isi email secara manual.';
        } else if (r['email_dipakai'] != null) {
          _infoSilakesGalat = true;
          _infoSilakes = 'Email pegawai di SiLAKES ($email) sudah dipakai akun lain. Isi email lain secara manual.';
        } else {
          _email.text = email;
          _infoSilakes = r['ada_foto'] == true
              ? 'Email diisi otomatis dari data pegawai SiLAKES. Foto pegawai ikut diambil saat akun disimpan.'
              : 'Email diisi otomatis dari data pegawai SiLAKES.';
        }
      });
    } on ApiGalat catch (e) {
      if (!mounted || nomor != _nomorSilakes) return;
      setState(() {
        _infoSilakesGalat = true;
        _infoSilakes = e.pesan;
      });
    } finally {
      if (mounted && nomor == _nomorSilakes) setState(() => _mencariSilakes = false);
    }
  }

  Widget _barisInfoSilakes() {
    if (_mencariSilakes) {
      return const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Row(
          children: [
            SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Warna.brand700)),
            SizedBox(width: 8),
            Expanded(
              child: Text('Mencari pegawai di SiLAKES...', style: TextStyle(fontSize: 13, color: Warna.bodyLemah)),
            ),
          ],
        ),
      );
    }
    if (_infoSilakes == null) return const SizedBox.shrink();
    final warna = _infoSilakesGalat ? Warna.galatTeks : Warna.amanTeks;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(_infoSilakesGalat ? Icons.error_outline : Icons.check_circle_outline, size: 18, color: warna),
          const SizedBox(width: 8),
          Expanded(
            child: Text(_infoSilakes!, style: TextStyle(fontSize: 13, color: warna)),
          ),
        ],
      ),
    );
  }

  Future<void> _kirimUlangUndangan() async {
    final api = SesiScope.of(context).api;
    setState(() => _mengirimUndangan = true);
    try {
      final r = await api.kirimUlangUndangan(widget.pengguna!['id_pengguna'] as int);
      if (!mounted) return;
      setState(() => _kirimUlangPada = DateTime.now().add(Duration(seconds: r['kirim_ulang_dalam'] as int? ?? 0)));
      pesan(context, r['pesan'] as String);
    } on ApiGalat catch (e) {
      if (!mounted) return;
      if (e.kirimUlangDalam != null) {
        setState(() => _kirimUlangPada = DateTime.now().add(Duration(seconds: e.kirimUlangDalam!)));
      }
      pesan(context, e.pesan, galat: true);
    } finally {
      if (mounted) setState(() => _mengirimUndangan = false);
    }
  }

  Future<void> _simpan() async {
    if (!_sudahDicoba) setState(() => _sudahDicoba = true);
    if (!_form.currentState!.validate()) return;
    setState(() => _proses = true);
    final sesi = SesiScope.of(context);
    final data = <String, dynamic>{
      'nama': _nama.text.trim(),
      'username': _username.text.trim().toLowerCase(),
      'peran': _peran,
      'email': _email.text.trim().toLowerCase(),
      'akun_silakes': _akunSilakes.text.trim().toLowerCase(),
    };
    try {
      Json hasil = _baru
          ? await sesi.api.tambahPengguna(data)
          : await sesi.api.ubahPengguna(widget.pengguna!['id_pengguna'] as int, data);
      final id = hasil['id_pengguna'] as int;
      final undangan = hasil['undangan'] as Json?;
      final undanganDibatalkan = hasil['undangan_dibatalkan'] == true;
      // Data akun sudah tersimpan; kegagalan foto dilaporkan tanpa membatalkan akun.
      String? galatFoto;
      try {
        if (_fotoIsi != null) {
          hasil = await sesi.api.unggahFotoPengguna(id, _fotoIsi!, _fotoNama ?? 'foto.jpg');
        } else if (_hapusFoto) {
          hasil = await sesi.api.hapusFotoPengguna(id);
        }
      } on ApiGalat catch (e) {
        galatFoto = e.pesan;
      }
      if (id == sesi.pengguna!['id_pengguna']) sesi.perbaruiPengguna(hasil);
      if (!mounted) return;
      final fotoGagal = galatFoto == null ? '' : ' Foto belum tersimpan: $galatFoto';
      if (undangan != null && undangan['terkirim'] != true) {
        // Akun sudah dibuat tetapi undangan belum terkirim: dijelaskan dengan dialog, bukan pesan singkat.
        setState(() => _proses = false);
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            icon: const Icon(Icons.mark_email_unread_outlined, size: 36, color: Warna.galatTeks),
            title: const Text('Akun dibuat, undangan belum terkirim'),
            content: Text(
              '${undangan['pesan']} Buka Ubah Akun pada akun ${data['username']}, lalu ketuk '
              'Kirim Ulang Undangan.$fotoGagal',
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Mengerti'))],
          ),
        );
      } else {
        final teks = undangan != null
            ? 'Akun dibuat. ${undangan['pesan']}'
            : undanganDibatalkan
            ? 'Perubahan akun disimpan. Undangan ke email lama dibatalkan; ketuk Kirim Ulang Undangan.'
            : 'Perubahan akun disimpan.';
        pesan(context, teks + fotoGagal, galat: galatFoto != null);
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiGalat catch (e) {
      if (mounted) pesan(context, e.pesan, galat: true);
    } finally {
      if (mounted) setState(() => _proses = false);
    }
  }

  Future<void> _hapusAkun() async {
    final p = widget.pengguna!;
    final alasan = await showDialog<String>(context: context, builder: (_) => _DialogHapusAkun(p));
    if (alasan == null || !mounted) return;
    setState(() => _proses = true);
    try {
      final r = await SesiScope.of(context).api.hapusPengguna(p['id_pengguna'] as int, alasan);
      if (!mounted) return;
      pesan(context, r['pesan'] as String);
      Navigator.pop(context, true);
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
        title: const Text('Buang perubahan?'),
        content: const Text('Isian dan foto yang belum disimpan akan hilang.'),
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

  Widget _bagianUndangan() {
    final sisa = sisaDetik(_kirimUlangPada);
    return Kartu(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const JudulKartu('Menunggu Aktivasi', ikon: Icons.mark_email_unread_outlined),
          const SizedBox(height: 6),
          Text(
            'Undangan berisi kode aktivasi dikirim ke ${_awal('email').isEmpty ? 'email akun' : _awal('email')}. '
            'Pengguna membuat kata sandinya sendiri; kode berlaku 72 jam.',
            style: const TextStyle(fontSize: 13, color: Warna.body, height: 1.4),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _mengirimUndangan || _proses || sisa > 0 ? null : _kirimUlangUndangan,
            icon: _mengirimUndangan
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Warna.brand700),
                  )
                : const Icon(Icons.send_outlined),
            label: Text(sisa > 0 ? 'Kirim ulang dalam ${menitDetik(sisa)}' : 'Kirim Ulang Undangan'),
          ),
          if (_email.text != _awal('email'))
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Simpan perubahan email terlebih dahulu agar undangan dikirim ke email baru.',
                style: TextStyle(fontSize: 12, color: Warna.bodyLemah),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    InputDecoration isian(String petunjuk, [String? bantuan]) =>
        InputDecoration(hintText: petunjuk, helperText: bantuan, helperMaxLines: 3);
    final pratinjau = _fotoIsi != null
        ? MemoryImage(_fotoIsi!)
        : _hapusFoto || _baru
        ? null
        : fotoAkun(context, widget.pengguna!);
    final adaFoto = pratinjau != null;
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
                KepalaSub(_baru ? 'Tambah Akun' : 'Ubah Akun'),
                JudulHalaman(
                  _baru ? 'Tambah Akun' : 'Ubah Akun',
                  _baru
                      ? 'Akun dibuat oleh admin; pengguna mengaktifkannya lewat email undangan.'
                      : 'Ubah data akun ${_awal('username')}.',
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Avatar(
                            fmt.inisial(_nama.text.trim().isEmpty ? '?' : _nama.text.trim()),
                            ukuran: 64,
                            foto: pratinjau,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_keteranganFoto, style: const TextStyle(fontSize: 13, color: Warna.bodyLemah)),
                                const SizedBox(height: 6),
                                Tooltip(
                                  message: 'Kamera atau galeri. JPG atau PNG, paling besar 2 MB.',
                                  child: OutlinedButton.icon(
                                    onPressed: _proses ? null : _menuFoto,
                                    icon: const Icon(Icons.photo_camera_outlined),
                                    label: Text(adaFoto ? 'Ubah foto' : 'Tambah foto'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      IsianBerlabel(
                        'Nama',
                        wajib: true,
                        child: TextFormField(
                          controller: _nama,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          maxLength: 100,
                          decoration: isian('Nama lengkap pegawai beserta gelar').copyWith(counterText: ''),
                          validator: (v) => (v ?? '').trim().isEmpty ? 'Nama wajib diisi.' : null,
                        ),
                      ),
                      const SizedBox(height: 14),
                      IsianBerlabel(
                        'Username',
                        wajib: true,
                        child: TextFormField(
                          controller: _username,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          decoration: isian(
                            'Misalnya siti.aminah',
                            'Dipakai untuk masuk. Huruf kecil, angka, titik, atau garis bawah; 3 sampai 50 karakter.',
                          ),
                          validator: (v) {
                            final t = (v ?? '').trim().toLowerCase();
                            if (t.isEmpty) return 'Username wajib diisi.';
                            return RegExp(r'^[a-z0-9._]{3,50}$').hasMatch(t) ? null : 'Format username tidak valid.';
                          },
                        ),
                      ),
                      const SizedBox(height: 14),
                      IsianBerlabel(
                        'Username pegawai SiLAKES',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextFormField(
                              controller: _akunSilakes,
                              autocorrect: false,
                              textInputAction: TextInputAction.next,
                              onChanged: _ubahAkunSilakes,
                              onFieldSubmitted: (_) => _cariPegawai(),
                              decoration:
                                  isian(
                                    'Misalnya nama@labkesmas',
                                    'Opsional. Email dan foto pegawai diambil dari SiLAKES (baca saja); email langsung '
                                        'terisi di bawah.',
                                  ).copyWith(
                                    suffixIcon: IconButton(
                                      tooltip: 'Ambil email dari SiLAKES',
                                      onPressed: _mencariSilakes ? null : _cariPegawai,
                                      icon: const Icon(Icons.manage_search),
                                    ),
                                  ),
                              validator: (v) {
                                final t = (v ?? '').trim().toLowerCase();
                                return t.isEmpty || RegExp(r'^[a-z0-9._@-]{3,60}$').hasMatch(t)
                                    ? null
                                    : 'Format username SiLAKES tidak valid.';
                              },
                            ),
                            _barisInfoSilakes(),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      IsianBerlabel(
                        'Email',
                        wajib: true,
                        child: TextFormField(
                          controller: _email,
                          // Email yang terverifikasi saat aktivasi akun tidak dapat diubah admin.
                          enabled: !_emailTerverifikasi,
                          // Isian nonaktif tetap terbaca jelas (kontras teks biasa), karena isinya informasi penting.
                          style: const TextStyle(color: Warna.body),
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          decoration:
                              isian(
                                'Email pegawai, misalnya nama@gmail.com',
                                _emailTerverifikasi
                                    ? 'Email terverifikasi saat aktivasi akun, sehingga tidak dapat diubah.'
                                    : 'Undangan aktivasi dan kode OTP dikirim ke email ini. Terisi otomatis bila username '
                                          'pegawai SiLAKES diisi.',
                              ).copyWith(
                                helperStyle: _emailTerverifikasi ? const TextStyle(color: Warna.amanTeks) : null,
                                suffixIcon: _emailTerverifikasi
                                    ? const Tooltip(
                                        message: 'Email terverifikasi',
                                        child: Icon(Icons.verified_outlined, color: Warna.amanTeks),
                                      )
                                    : null,
                              ),
                          validator: (v) {
                            if (_emailTerverifikasi) return null;
                            final t = (v ?? '').trim();
                            if (t.isEmpty) return 'Email wajib diisi.';
                            return _polaEmail.hasMatch(t) ? null : 'Format email tidak valid.';
                          },
                        ),
                      ),
                      const SizedBox(height: 18),
                      const LabelIsian('Peran', wajib: true),
                      const SizedBox(height: 2),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'petugas', label: Text('Petugas')),
                          ButtonSegment(value: 'admin', label: Text('Admin')),
                        ],
                        selected: {_peran},
                        showSelectedIcon: false,
                        style: SegmentedButton.styleFrom(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
                          selectedBackgroundColor: Warna.brand50,
                          selectedForegroundColor: Warna.brand700,
                          foregroundColor: Warna.body,
                          backgroundColor: Warna.permukaan,
                          side: const BorderSide(color: Warna.garis),
                          minimumSize: const Size.fromHeight(44),
                        ),
                        onSelectionChanged: _akunSendiri ? null : (s) => setState(() => _peran = s.first),
                      ),
                      if (_akunSendiri)
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Text(
                            'Peran akun Anda sendiri tidak dapat diubah, agar menu admin tidak terkunci.',
                            style: TextStyle(fontSize: 12, color: Warna.bodyLemah),
                          ),
                        ),
                      const SizedBox(height: 16),
                      if (_baru)
                        const KotakInfo(
                          'Admin tidak mengisi kata sandi. Setelah akun disimpan, email undangan berisi '
                          'username dan kode aktivasi dikirim ke email akun. Kode berlaku 72 jam, dan pengguna membuat '
                          'kata sandinya sendiri.',
                          ikon: Icons.mark_email_read_outlined,
                        )
                      else if (_menungguAktivasi)
                        _bagianUndangan(),
                      const SizedBox(height: 12),
                      BarisReset(
                        onReset: _proses || !_berubah ? null : _reset,
                        keteranganReset: _baru
                            ? 'Kosongkan semua isian dan foto'
                            : 'Kembalikan isian dan foto ke data tersimpan',
                      ),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: _proses || (!_baru && !_berubah) ? null : _simpan,
                        child: _proses
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                              )
                            : Text(_baru ? 'Simpan dan Kirim Undangan' : 'Simpan Perubahan'),
                      ),
                      if (_dapatDihubungi) ...[
                        const SizedBox(height: 24),
                        const Divider(color: Warna.garis),
                        const SizedBox(height: 8),
                        const Text('Hubungi petugas', style: TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        const Text(
                          'Kirim pesan atau teguran ke petugas ini. Pesan masuk ke lonceng dan notifikasi ponselnya, '
                          'dan petugas dapat membalasnya.',
                          style: TextStyle(fontSize: 13, color: Warna.bodyLemah),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _proses ? null : _hubungi,
                          icon: const Icon(Icons.mail_outline),
                          label: const Text('Kirim Pesan ke Petugas'),
                        ),
                      ],
                      if (!_baru && !_akunSendiri) ...[
                        const SizedBox(height: 24),
                        const Divider(color: Warna.garis),
                        const SizedBox(height: 8),
                        const Text(
                          'Hapus akun',
                          style: TextStyle(fontWeight: FontWeight.w600, color: Warna.galatTeks),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Akun hilang dari daftar dan tidak dapat dipakai masuk. Riwayat tindak lanjutnya tetap '
                          'tersimpan dan tetap menyebut nama pengguna ini.',
                          style: TextStyle(fontSize: 13, color: Warna.bodyLemah),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _proses ? null : _hapusAkun,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Warna.galatTeks,
                            side: const BorderSide(color: Warna.galatTeks),
                          ),
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Hapus Akun'),
                        ),
                      ],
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

/// Dialog hapus akun dengan alasan wajib (5 sampai 500 karakter). Mengembalikan alasan, atau null bila batal.
class _DialogHapusAkun extends StatefulWidget {
  const _DialogHapusAkun(this.pengguna);
  final Json pengguna;

  @override
  State<_DialogHapusAkun> createState() => _DialogHapusAkunState();
}

class _DialogHapusAkunState extends State<_DialogHapusAkun> {
  final _alasan = TextEditingController();
  bool _dicoba = false;

  @override
  void dispose() {
    _alasan.dispose();
    super.dispose();
  }

  String? get _galat {
    final n = _alasan.text.trim().length;
    if (n < 5) return 'Alasan wajib diisi, paling sedikit 5 karakter.';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pengguna;
    return AlertDialog(
      icon: const Icon(Icons.delete_outline, size: 36, color: Warna.galatTeks),
      title: Text('Hapus akun ${p['username']}?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${p['nama']} tidak dapat masuk lagi dan hilang dari daftar akun. Data akun diarsipkan beserta alasan, '
              'nama admin, dan waktunya.',
              style: const TextStyle(fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 14),
            IsianBerlabel(
              'Alasan menghapus',
              child: TextField(
                controller: _alasan,
                autofocus: true,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Misalnya: pegawai pindah tugas ke puskesmas lain',
                  errorText: _dicoba ? _galat : null,
                  errorMaxLines: 2,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        TextButton(
          onPressed: () {
            if (_galat != null) {
              setState(() => _dicoba = true);
              return;
            }
            Navigator.pop(context, _alasan.text.trim());
          },
          style: TextButton.styleFrom(foregroundColor: Warna.galatTeks),
          child: const Text('Hapus Akun'),
        ),
      ],
    );
  }
}

class HalamanAmbang extends StatefulWidget {
  const HalamanAmbang({super.key});

  @override
  State<HalamanAmbang> createState() => _HalamanAmbangState();
}

class _HalamanAmbangState extends State<HalamanAmbang> {
  double? _nilai;
  bool _proses = false;

  Future<void> _simpan() async {
    setState(() => _proses = true);
    try {
      await SesiScope.of(context).api.ubahAmbang(double.parse(_nilai!.toStringAsFixed(2)));
      if (!mounted) return;
      pesan(context, 'Ambang disimpan. Nilai baru dipakai pada sinkronisasi berikutnya.');
      Navigator.pop(context);
    } on ApiGalat catch (e) {
      if (mounted) pesan(context, e.pesan, galat: true);
    } finally {
      if (mounted) setState(() => _proses = false);
    }
  }

  Widget _aturan(String kiri, String kanan, bool isi) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      children: [
        Lencana(kiri, isi: isi),
        const SizedBox(width: 8),
        Expanded(child: Text('→ $kanan', style: const TextStyle(fontSize: 14))),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Pemuat<Json>(
          ambil: SesiScope.of(context).api.ambang,
          isi: (context, m, _) {
            final nilai = _nilai ?? (m['ambang'] as num).toDouble();
            // Dibandingkan pada dua desimal, sama dengan nilai yang dikirim ke layanan.
            final berubah = _nilai != null && fmt.peluang(_nilai!) != fmt.peluang(m['ambang'] as num);
            return ListView(
              children: [
                const KepalaSub('Atur Ambang Deteksi'),
                const JudulHalaman('Atur Ambang Deteksi', 'Ambang peluang yang memisahkan status hasil deteksi.'),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Kartu(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const JudulKartu('Model Aktif'),
                            const SizedBox(height: 4),
                            const BarisNilai('Algoritme', 'XGBoost'),
                            BarisNilai('Versi model', '${m['versi']}'),
                            BarisNilai('Ambang saat ini', fmt.peluang(m['ambang'] as num), garis: false),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Kartu(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const LabelIsian(
                              'Nilai Ambang',
                              gaya: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Warna.brand900),
                            ),
                            Center(
                              child: Text(
                                fmt.peluang(nilai),
                                style: const TextStyle(
                                  fontSize: 44,
                                  fontWeight: FontWeight.w700,
                                  color: Warna.brand900,
                                  fontFeatures: angkaTabular,
                                ),
                              ),
                            ),
                            Slider(
                              value: nilai,
                              min: 0,
                              max: 1,
                              divisions: 100,
                              activeColor: Warna.brand700,
                              label: fmt.peluang(nilai),
                              onChanged: (v) => setState(() => _nilai = v),
                            ),
                            const Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('0,00', style: TextStyle(color: Warna.bodyLemah, fontSize: 12)),
                                Text('0,50', style: TextStyle(color: Warna.bodyLemah, fontSize: 12)),
                                Text('1,00', style: TextStyle(color: Warna.bodyLemah, fontSize: 12)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            _aturan('Peluang > ambang', 'Perlu ditinjau', true),
                            _aturan('Peluang ≤ ambang', 'Tidak ada indikasi', false),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      const KotakInfo(
                        'Nilai awal ambang adalah 0,50. Ambang baru digunakan pada sinkronisasi berikutnya.',
                        ikon: Icons.warning_amber_outlined,
                      ),
                      const SizedBox(height: 8),
                      BarisReset(
                        adaWajib: false,
                        // Reset mengembalikan slider ke ambang tersimpan, yaitu nilai sebelum digeser.
                        onReset: _proses || !berubah ? null : () => setState(() => _nilai = null),
                        keteranganReset: 'Kembalikan ke ambang tersimpan ${fmt.peluang(m['ambang'] as num)}',
                      ),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: _proses || !berubah ? null : _simpan,
                        child: _proses
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                              )
                            : const Text('Simpan Ambang'),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

enum _Tahap { menunggu, berjalan, selesai, gagal }

class HalamanSinkronisasi extends StatefulWidget {
  const HalamanSinkronisasi({super.key, required this.kembali});
  final VoidCallback kembali;

  @override
  State<HalamanSinkronisasi> createState() => _HalamanSinkronisasiState();
}

class _HalamanSinkronisasiState extends State<HalamanSinkronisasi> {
  // Tahapan sama dengan alur sinkronisasi pada flowchart sistem admin di BAB III.
  static const _tahapan = [
    ('Membaca surat hasil baru', 'Data SiLAKES dibaca dengan akses baca saja'),
    ('Menyiapkan data profil', 'Konversi nilai, umur, satu baris per surat hasil'),
    ('Menghitung peluang anomali', 'Model XGBoost memproses setiap profil'),
    ('Menghitung nilai SHAP', 'Kontribusi setiap fitur terhadap prediksi'),
    ('Menentukan status', 'Peluang dibandingkan dengan ambang'),
    ('Menyimpan hasil deteksi', 'Hasil dan riwayat sinkronisasi disimpan'),
  ];

  _Tahap _tahap = _Tahap.menunggu;
  Json? _hasil;
  Json? _terakhir;
  double? _ambang;
  String? _galat;
  bool _memuatTerakhir = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _muatTerakhir());
  }

  Future<void> _muatTerakhir() async {
    try {
      final r = await SesiScope.of(context).api.ringkasanAdmin();
      if (!mounted) return;
      setState(() {
        _terakhir = r['sinkronisasi_terakhir'] as Json?;
        _ambang = ((r['model_aktif'] as Json?)?['ambang'] as num?)?.toDouble();
      });
    } on ApiGalat catch (e) {
      if (mounted) setState(() => _galat = e.pesan);
    } finally {
      if (mounted) setState(() => _memuatTerakhir = false);
    }
  }

  Future<void> _mulai() async {
    setState(() {
      _tahap = _Tahap.berjalan;
      _galat = null;
      _hasil = null;
    });
    try {
      final r = await SesiScope.of(context).api.sinkronisasi();
      if (!mounted) return;
      setState(() {
        _hasil = r;
        _tahap = _Tahap.selesai;
      });
      await _muatTerakhir();
    } on ApiGalat catch (e) {
      if (mounted) {
        setState(() {
          _galat = e.pesan;
          _tahap = _Tahap.gagal;
        });
      }
    }
  }

  Widget _status() => switch (_tahap) {
    _Tahap.menunggu => const Text('Menunggu', style: TextStyle(fontSize: 12, color: Warna.bodyLemah)),
    _Tahap.berjalan => const SizedBox(
      width: 16,
      height: 16,
      child: CircularProgressIndicator(strokeWidth: 2, color: Warna.brand700),
    ),
    _Tahap.selesai => const Text(
      'Selesai',
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Warna.amanTeks),
    ),
    _Tahap.gagal => const Text(
      'Gagal',
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Warna.galatTeks),
    ),
  };

  @override
  Widget build(BuildContext context) {
    final h = _hasil;
    final t = _terakhir;
    return ListView(
      children: [
        KepalaSub('Sinkronisasi Data', kembali: widget.kembali),
        const JudulHalaman('Sinkronisasi Data', 'Surat hasil baru dibaca dari SiLAKES, lalu diproses oleh model.'),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Kartu(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const JudulKartu('Tahapan Proses'),
                    const SizedBox(height: 8),
                    for (final (i, (judul, sub)) in _tahapan.indexed)
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(
                              width: 24,
                              child: Column(
                                children: [
                                  Icon(
                                    _tahap == _Tahap.selesai
                                        ? Icons.radio_button_checked
                                        : Icons.radio_button_unchecked,
                                    size: 20,
                                    color: Warna.brand700,
                                  ),
                                  if (i < _tahapan.length - 1)
                                    Expanded(child: Container(width: 2, color: Warna.brand700)),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(judul, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                                    Text(
                                      i == 4 && _ambang != null
                                          ? 'Peluang dibandingkan dengan ambang ${fmt.peluang(_ambang!)}'
                                          : sub,
                                      style: const TextStyle(fontSize: 12, color: Warna.bodyLemah),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            _status(),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _tahap == _Tahap.berjalan ? null : _mulai,
                icon: const Icon(Icons.sync),
                label: Text(_tahap == _Tahap.berjalan ? 'Sinkronisasi berjalan...' : 'Mulai Sinkronisasi'),
              ),
              if (_tahap == _Tahap.berjalan) ...[
                const SizedBox(height: 6),
                const Text(
                  'Proses dapat berlangsung beberapa menit. Jangan tutup aplikasi.',
                  style: TextStyle(fontSize: 13, color: Warna.bodyLemah),
                ),
              ],
              if (_galat != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Warna.galatLatar, borderRadius: BorderRadius.circular(radius)),
                  child: Text(_galat!, style: const TextStyle(color: Warna.galatTeks)),
                ),
              ],
              if (h != null && h['ada_data_baru'] != true) ...[
                const SizedBox(height: 12),
                const KotakInfo('Tidak ada surat hasil baru sejak sinkronisasi terakhir.'),
              ],
              const SizedBox(height: 12),
              Kartu(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    JudulKartu(
                      'Ringkasan Sinkronisasi',
                      kanan: t == null
                          ? null
                          : const Text(
                              'Berhasil',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Warna.amanTeks),
                            ),
                    ),
                    const SizedBox(height: 4),
                    if (t == null && h == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          _memuatTerakhir
                              ? 'Memuat ringkasan sinkronisasi terakhir...'
                              : 'Belum ada sinkronisasi yang berhasil.',
                          style: const TextStyle(color: Warna.bodyLemah),
                        ),
                      )
                    else if (h != null) ...[
                      // Hasil sinkronisasi yang baru saja dijalankan.
                      BarisNilai('Surat hasil baru', '${h['surat_baru']}'),
                      BarisNilai('Profil diproses', '${h['profil_diproses']}'),
                      BarisNilai('Perlu ditinjau', '${h['perlu_ditinjau']}'),
                      BarisNilai('Tidak ada indikasi', '${h['tidak_ada_indikasi']}'),
                      BarisNilai(
                        'Waktu',
                        rentangWaktu(
                          (h['log'] as Json)['waktu_mulai'] as String?,
                          (h['log'] as Json)['waktu_selesai'] as String?,
                        ),
                        garis: false,
                      ),
                    ] else if (t != null) ...[
                      BarisNilai('Profil diproses', '${t['jumlah_profil']}'),
                      BarisNilai('Perlu ditinjau', '${t['perlu_ditinjau']}'),
                      BarisNilai('Tidak ada indikasi', '${t['tidak_ada_indikasi']}'),
                      BarisNilai(
                        'Waktu',
                        rentangWaktu(t['waktu_mulai'] as String?, t['waktu_selesai'] as String?),
                        garis: false,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

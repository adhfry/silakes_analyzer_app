import 'package:flutter/material.dart';

import '../keamanan.dart';
import '../main.dart';
import '../tema.dart';
import '../widget/isian.dart';
import '../widget/papan_pin.dart';
import '../widget/umum.dart';

/// buat: PIN baru dua kali. ubah: PIN saat ini, lalu PIN baru dua kali. matikan: PIN saat ini, lalu PIN dan sidik
/// jari dihapus.
enum ModePin { buat, ubah, matikan }

enum _Tahap { lama, baru, ulangi }

/// Mengaktifkan, mengubah, atau mematikan PIN dari tab Akun. Mengembalikan true bila selesai.
class HalamanAturPin extends StatefulWidget {
  const HalamanAturPin({super.key, required this.mode});
  final ModePin mode;

  @override
  State<HalamanAturPin> createState() => _HalamanAturPinState();
}

class _HalamanAturPinState extends State<HalamanAturPin> {
  late _Tahap _tahap = widget.mode == ModePin.buat ? _Tahap.baru : _Tahap.lama;
  String _pin = '';
  String? _pinBaru;
  String? _galat;
  bool _proses = false;

  Future<void> _angka(String d) async {
    if (_proses) return;
    setState(() {
      _pin += d;
      _galat = null;
    });
    if (_pin.length < KunciAplikasi.panjangPin) return;
    final pin = _pin;
    final sesi = SesiScope.of(context);
    final id = sesi.pengguna!['id_pengguna'] as int;
    switch (_tahap) {
      case _Tahap.lama:
        setState(() => _proses = true);
        final hasil = await sesi.kunci.periksa(id, pin);
        if (!mounted) return;
        if (!hasil.benar) {
          if (hasil.sisa == 0) {
            Navigator.pop(context, false);
            await sesi.keluarDariKunci(karenaSalah: true);
            return;
          }
          setState(() {
            _proses = false;
            _pin = '';
            _galat = 'PIN saat ini salah. Sisa ${hasil.sisa} percobaan.';
          });
          return;
        }
        if (widget.mode == ModePin.matikan) {
          await sesi.kunci.hapusSemua();
          await sesi.perbaruiKunci();
          if (mounted) Navigator.pop(context, true);
          return;
        }
        setState(() {
          _proses = false;
          _pin = '';
          _tahap = _Tahap.baru;
        });
      case _Tahap.baru:
        final pesan = KunciAplikasi.periksaPinBaru(pin);
        setState(() {
          _pin = '';
          if (pesan != null) {
            _galat = pesan;
          } else {
            _pinBaru = pin;
            _tahap = _Tahap.ulangi;
          }
        });
      case _Tahap.ulangi:
        if (pin != _pinBaru) {
          setState(() {
            _pin = '';
            _pinBaru = null;
            _tahap = _Tahap.baru;
            _galat = 'PIN ulangan tidak sama. Buat PIN baru dari awal.';
          });
          return;
        }
        setState(() => _proses = true);
        await sesi.kunci.aturPin(id, pin);
        await sesi.perbaruiKunci();
        if (mounted) Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final judul = switch (widget.mode) {
      ModePin.buat => 'Aktifkan PIN',
      ModePin.ubah => 'Ubah PIN',
      ModePin.matikan => 'Matikan PIN',
    };
    final (perintah, keterangan) = switch (_tahap) {
      _Tahap.lama => ('Masukkan PIN saat ini', 'Untuk memastikan ini Anda.'),
      _Tahap.baru => ('Buat PIN 6 angka', 'Hindari angka yang sama semua atau berurutan, dan tanggal lahir.'),
      _Tahap.ulangi => ('Ulangi PIN', 'Masukkan PIN yang sama sekali lagi.'),
    };
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          KepalaSub(judul),
          Expanded(
            child: PapanPin(
              nilai: _pin,
              aktif: !_proses,
              onAngka: _angka,
              onHapus: () => setState(() => _pin = _pin.substring(0, _pin.length - 1)),
              onReset: () => setState(() => _pin = ''),
              padding: const EdgeInsets.only(bottom: 12),
              kepala: [JudulHalaman(perintah, keterangan)],
              bawahPenanda: [
                if (_galat != null)
                  Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: KotakPesan(_galat!)),
                if (widget.mode != ModePin.matikan)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Text(
                      'PIN hanya tersimpan di ponsel ini dalam bentuk hash, tidak dikirim ke server. Salah 5 kali '
                      'membuat Anda wajib masuk lagi dengan kata sandi.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Warna.bodyLemah),
                    ),
                  ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

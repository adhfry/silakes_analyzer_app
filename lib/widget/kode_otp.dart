import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tema.dart';
import 'isian.dart';

/// Sisa detik sampai `sampai` (0 bila sudah lewat). Batas waktunya berasal dari server.
int sisaDetik(DateTime? sampai) =>
    sampai == null ? 0 : math.max(0, (sampai.difference(DateTime.now()).inMilliseconds / 1000).ceil());

String menitDetik(int detik) => '${detik ~/ 60}:${(detik % 60).toString().padLeft(2, '0')}';

/// Langkah memasukkan kode OTP, sama untuk lupa kata sandi dan ubah kata sandi: isian 6 angka, sisa masa berlaku
/// dan sisa percobaan, tombol verifikasi, kirim ulang dengan sisa jeda dari server, dan tombol kembali ke isian awal.
class BagianKodeOtp extends StatelessWidget {
  const BagianKodeOtp({
    super.key,
    required this.kode,
    required this.status,
    required this.berlakuSampai,
    required this.kirimUlangPada,
    required this.sisaPercobaan,
    required this.proses,
    required this.galat,
    required this.onVerifikasi,
    required this.onKirimUlang,
    required this.onResetKode,
    required this.labelGanti,
    required this.onGanti,
    this.cobaLagiPada,
  });

  /// Kode berikutnya baru boleh dicoba setelah waktu ini (jeda bertingkat setelah kode salah, dari server).
  final DateTime? cobaLagiPada;

  final TextEditingController kode;
  final String status;
  final DateTime? berlakuSampai;
  final DateTime? kirimUlangPada;
  final int sisaPercobaan;
  final bool proses;
  final String? galat;
  final VoidCallback onVerifikasi;
  final VoidCallback onKirimUlang;
  final VoidCallback onResetKode;
  final String labelGanti;
  final VoidCallback onGanti;

  @override
  Widget build(BuildContext context) {
    final berlaku = sisaDetik(berlakuSampai);
    final jeda = sisaDetik(kirimUlangPada);
    final cobaLagi = sisaDetik(cobaLagiPada);
    final dapatDipakai = status == 'aktif' && berlaku > 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      IsianBerlabel(
        'Kode OTP',
        wajib: true,
        child: TextFormField(
          controller: kode,
          enabled: dapatDipakai,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
          autofillHints: const [AutofillHints.oneTimeCode],
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.w600, fontFeatures: angkaTabular),
          onFieldSubmitted: (_) => onVerifikasi(),
          decoration: const InputDecoration(
            hintText: '6 angka dari email',
            hintStyle: TextStyle(fontSize: 16, letterSpacing: 0, fontWeight: FontWeight.w400),
          ),
          validator: (v) => RegExp(r'^\d{6}$').hasMatch(v ?? '') ? null : 'Kode OTP berupa 6 angka.',
        ),
      ),
      const SizedBox(height: 10),
      Text(
        dapatDipakai
            ? 'Kode berlaku ${menitDetik(berlaku)} lagi. Sisa percobaan $sisaPercobaan.'
            : status == 'hangus'
                ? 'Kode sudah tidak berlaku karena salah 5 kali. Minta kode baru.'
                : 'Kode sudah kedaluwarsa. Minta kode baru.',
        style: TextStyle(fontSize: 13, color: dapatDipakai ? Warna.bodyLemah : Warna.galatTeks),
      ),
      if (galat != null) ...[const SizedBox(height: 14), KotakPesan(galat!)],
      const SizedBox(height: 8),
      BarisReset(onReset: proses || kode.text.isEmpty ? null : onResetKode, keteranganReset: 'Kosongkan kode'),
      const SizedBox(height: 8),
      FilledButton(
        onPressed: proses || !dapatDipakai || cobaLagi > 0 ? null : onVerifikasi,
        child: proses
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
            : Text(dapatDipakai && cobaLagi > 0 ? 'Coba lagi dalam ${menitDetik(cobaLagi)}' : 'Verifikasi Kode'),
      ),
      const SizedBox(height: 10),
      OutlinedButton(
        onPressed: proses || jeda > 0 ? null : onKirimUlang,
        child: Text(jeda > 0 ? 'Kirim ulang kode dalam ${menitDetik(jeda)}' : 'Kirim ulang kode'),
      ),
      const SizedBox(height: 4),
      TextButton(
        onPressed: proses ? null : onGanti,
        style: TextButton.styleFrom(minimumSize: const Size.fromHeight(44)),
        child: Text(labelGanti),
      ),
    ]);
  }
}

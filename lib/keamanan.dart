import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';

/// Sidik jari atau biometrik lain milik perangkat. Diganti tiruan pada uji widget.
abstract class Biometrik {
  /// Perangkat mendukung biometrik dan sudah ada sidik jari yang terdaftar.
  Future<bool> tersedia();

  /// Menampilkan dialog sidik jari sistem. Mengembalikan true bila berhasil.
  Future<bool> autentikasi(String alasan);
}

class BiometrikPerangkat implements Biometrik {
  final _auth = LocalAuthentication();

  @override
  Future<bool> tersedia() async {
    try {
      return await _auth.isDeviceSupported() && (await _auth.getAvailableBiometrics()).isNotEmpty;
    } on Exception {
      // PlatformException, LocalAuthException, atau plugin yang tidak tersedia: anggap tidak didukung.
      return false;
    }
  }

  @override
  Future<bool> autentikasi(String alasan) async {
    try {
      // biometricOnly: cadangannya PIN aplikasi, bukan kunci layar ponsel.
      return await _auth.authenticate(
        localizedReason: alasan,
        biometricOnly: true,
        persistAcrossBackgrounding: true,
        authMessages: const [
          AndroidAuthMessages(
            signInTitle: 'SiLAKES Analyzer',
            signInHint: 'Sentuh sensor sidik jari',
            cancelButton: 'Pakai PIN',
          ),
        ],
      );
    } on Exception {
      // Dibatalkan, terlalu banyak percobaan, atau tidak tersedia: pengguna tetap dapat memakai PIN.
      return false;
    }
  }
}

/// Hasil memeriksa PIN: benar, atau salah dengan sisa percobaan (0 berarti PIN dan biometrik sudah dihapus).
typedef HasilPin = ({bool benar, int sisa});

/// PIN 6 angka dan sidik jari untuk membuka aplikasi tanpa mengetik kata sandi.
///
/// Mekanisme mengikuti PinService aplikasi Matrix: PIN disimpan sebagai hash SHA-256 bergaram ID pengguna, dan
/// salah 5 kali menghapus sesi sehingga pengguna wajib masuk dengan kata sandi. Bedanya: garam juga memuat bilangan
/// acak per perangkat, dan hitungan PIN salah disimpan di penyimpanan aman, sehingga tidak kembali ke nol saat
/// aplikasi ditutup lalu dibuka lagi.
class KunciAplikasi {
  KunciAplikasi({Biometrik? biometrik}) : biometrik = biometrik ?? BiometrikPerangkat();

  final Biometrik biometrik;
  final _aman = const FlutterSecureStorage();

  static const maksSalah = 5;
  static const panjangPin = 6;
  /// Aplikasi terkunci lagi bila berada di latar belakang lebih lama dari ini.
  static const kunciUlangSetelah = Duration(minutes: 1);

  static const _kunciHash = 'pin_hash';
  static const _kunciGaram = 'pin_garam';
  static const _kunciPemilik = 'pin_id_pengguna';
  static const _kunciSalah = 'pin_salah';
  static const _kunciBiometrik = 'biometrik_aktif';

  String _hash(String garam, int idPengguna, String pin) =>
      sha256.convert(utf8.encode('silakes-analyzer:pin:v1:$garam:$idPengguna:$pin')).toString();

  /// Pesan galat untuk PIN baru, atau null bila boleh dipakai.
  static String? periksaPinBaru(String pin) {
    if (!RegExp(r'^\d{6}$').hasMatch(pin)) return 'PIN berupa 6 angka.';
    if (RegExp(r'^(\d)\1{5}$').hasMatch(pin)) return 'PIN tidak boleh 6 angka yang sama.';
    if ('0123456789'.contains(pin) || '9876543210'.contains(pin)) return 'PIN tidak boleh angka berurutan.';
    return null;
  }

  Future<bool> pinAktif() async => (await _aman.read(key: _kunciHash))?.isNotEmpty ?? false;

  Future<bool> biometrikAktif() async => await pinAktif() && await _aman.read(key: _kunciBiometrik) == '1';

  /// PIN di perangkat ini dibuat oleh akun `idPengguna`.
  Future<bool> milik(int idPengguna) async => await _aman.read(key: _kunciPemilik) == '$idPengguna';

  Future<int> sisaPercobaan() async => maksSalah - (int.tryParse(await _aman.read(key: _kunciSalah) ?? '') ?? 0);

  Future<void> aturPin(int idPengguna, String pin) async {
    final acak = Random.secure();
    final garam = base64Url.encode(List<int>.generate(16, (_) => acak.nextInt(256)));
    await _aman.write(key: _kunciGaram, value: garam);
    await _aman.write(key: _kunciHash, value: _hash(garam, idPengguna, pin));
    await _aman.write(key: _kunciPemilik, value: '$idPengguna');
    await _aman.write(key: _kunciSalah, value: '0');
  }

  /// Memeriksa PIN. Salah ke-5 menghapus PIN dan biometrik; pemanggil lalu mengakhiri sesi.
  Future<HasilPin> periksa(int idPengguna, String pin) async {
    final garam = await _aman.read(key: _kunciGaram) ?? '';
    if (await _aman.read(key: _kunciHash) == _hash(garam, idPengguna, pin) && await milik(idPengguna)) {
      await _aman.write(key: _kunciSalah, value: '0');
      return (benar: true, sisa: maksSalah);
    }
    final salah = maksSalah - await sisaPercobaan() + 1;
    if (salah >= maksSalah) {
      await hapusSemua();
      return (benar: false, sisa: 0);
    }
    await _aman.write(key: _kunciSalah, value: '$salah');
    return (benar: false, sisa: maksSalah - salah);
  }

  /// Sidik jari hanya dapat diaktifkan bila PIN sudah aktif.
  Future<void> aturBiometrik(bool aktif) async {
    if (aktif && !await pinAktif()) throw StateError('Aktifkan PIN terlebih dahulu.');
    await _aman.write(key: _kunciBiometrik, value: aktif ? '1' : '0');
  }

  Future<void> hapusSemua() async {
    for (final k in [_kunciHash, _kunciGaram, _kunciPemilik, _kunciSalah, _kunciBiometrik]) {
      await _aman.delete(key: k);
    }
  }
}

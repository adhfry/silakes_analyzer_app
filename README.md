# SiLAKES Analyzer (aplikasi Android)

**Unduh APK terbaru:** [silakes-analyzer.apk](https://github.com/adhfry/silakes_analyzer_app/releases/latest/download/silakes-analyzer.apk) (Android 7.0 ke atas; daftar rilis di [halaman Releases](https://github.com/adhfry/silakes_analyzer_app/releases)).

Aplikasi Flutter ini dipakai oleh dua peran:

- petugas laboratorium, yang meninjau hasil deteksi dan mencatat tindak lanjut;
- admin, yang mengelola akun, ambang deteksi, dan sinkronisasi.

Semua data berasal dari layanan Flask di `sistem/api`. Tata letak setiap halaman mengikuti *wireframe* pada subbab Desain *User Interface* BAB III, dan arah visual mengikuti `DESIGN.md`, yaitu warna, huruf, dan logo yang dipakai SiLAKES. Aplikasi tidak memuat fungsi di luar batasan masalah skripsi.

## Menjalankan

```bash
D:/flutter/bin/flutter pub get
D:/flutter/bin/flutter build apk --release                                   # produksi
D:/flutter/bin/flutter run -d emulator-5554 --dart-define=API_URL=http://10.0.2.2:5000   # uji lokal
```

- Alamat layanan bawaan adalah layanan produksi, `https://analyzer.silakes.labkesdasumenep.id`. Untuk pengujian, alamat ditimpa saat aplikasi dibangun melalui `--dart-define=API_URL`. Halaman masuk tidak memiliki pengaturan alamat server, karena fungsi itu tidak termasuk rancangan.
- `10.0.2.2` adalah alamat laptop dilihat dari dalam emulator Android.
- Token JWT disimpan di penyimpanan aman Android (`flutter_secure_storage`). Keluar akun menghapus token itu.
- Build rilis hanya memakai HTTPS. HTTP tanpa enkripsi (`usesCleartextTraffic`) hanya diizinkan pada build debug dan profile (`android/app/src/debug`, `android/app/src/profile`) untuk pengujian ke layanan lokal.
- Build rilis ditandatangani kunci dari `android/key.properties` (berisi `storeFile`, `storePassword`, `keyAlias`, `keyPassword`). Berkas itu dan berkas `.jks` tidak masuk repo. Tanpa `key.properties`, build rilis memakai kunci debug.
- `android/gradle.properties` memuat `kotlin.incremental=false`. Pengaturan ini mencegah galat cache Kotlin di Windows saat proyek (drive D:) dan cache paket (drive C:) berada di drive berbeda.

Emulator yang dipakai: `matrix_pixel`, profil Pixel 7, Android 15 (API 35), 1080 × 2400 piksel, 420 dpi, RAM 3 GB.

## Halaman

| Peran | Halaman |
|---|---|
| Umum | Splash (logo, nama, subjudul, indikator memuat), Izin Aplikasi (notifikasi wajib sebelum halaman masuk; tanpa tombol lewati, Buka Pengaturan bila ditolak, diperiksa lagi setiap aplikasi kembali ke depan), Masuk (ikon mata untuk melihat/menyembunyikan kata sandi, hak cipta skripsi di bagian bawah), Akun (foto pegawai SiLAKES, nama, username, peran, Ubah Profil untuk foto, nama, dan email dalam satu form dengan OTP ke email baru, ubah kata sandi dengan tautan Lupa kata sandi saat ini, PIN dengan papan angka selebar layar, keluar) |
| Petugas dan admin (T12) | Lonceng di kepala halaman utama dengan jumlah belum dibaca, pusat notifikasi dua kelompok (Perlu tindakan dan Informasi) dengan tanda belum dibaca dan Tandai semua dibaca; Layanan Pelanggan dari tombol mengambang Butuh Bantuan? di tab Akun petugas (titik merah berkedip selama ada tiket berstatus Diproses; admin membuka kotak tiket dari kartu menu Tiket Layanan Pelanggan): daftar tiket dengan pil status dan jumlah pesan belum dibaca, form tiket (kategori, judul, pesan), obrolan dua arah realtime lewat WebSocket dengan status Terkirim dan Dilihat, ubah dan tarik pesan sebelum dilihat (tekan lama), status tiket oleh admin; notifikasi FCM saat aplikasi di latar belakang, yang bila diketuk membuka tiketnya. Konfigurasi Firebase di `android/app/google-services.json` (tidak di repositori) |
| Petugas dan admin | Dashboard Analitik dari kartu menu Beranda (angka utama perlu ditinjau dari profil diperiksa, meteran pola WBIT dan pengenceran serta tindak lanjut per keputusan yang dapat diketuk untuk menyaring, periode 7, 30, 90 hari, semua data, atau pilih tanggal, filter lanjutan status, pola, keputusan, dan petugas, tren batang harian, mingguan, atau bulanan dengan tooltip dan tampilan tabel, riwayat kejadian berhalaman dengan nama pasien, unduh laporan PDF sesuai filter lewat dialog bagikan) |
| Petugas | Beranda (ringkasan status dan tiga profil perlu ditinjau terbaru), Hasil Deteksi (cari, cip status dengan jumlah, urutan peluang, rentang tanggal), Detail (identitas, lingkaran peluang terhadap ambang, tabel No/Parameter/Hasil/Satuan/Rujukan/Ket), Penjelasan SHAP (batang kontribusi delapan fitur dan penjumlahan nilai dasar sampai peluang), Catat Tindak Lanjut (tiga pilihan keputusan dan catatan) |
| Admin | Beranda (model aktif, ambang, sinkronisasi terakhir, menu), Kelola Akun (pil peran dengan jumlah tebal, cari dengan jeda ketik, paginasi 10 per halaman, unduh Excel atau PDF sesuai filter lewat dialog bagikan Android, aktif/nonaktif, lencana Menunggu aktivasi dan email terverifikasi), Form Akun (foto dari kamera atau galeri, username pegawai SiLAKES yang mengisi email otomatis, email wajib dan terkunci bila terverifikasi, tanpa kata sandi: akun baru menerima email undangan, kirim ulang undangan dengan hitung mundur, hapus akun dengan alasan wajib, konfirmasi buang perubahan), Aktivasi Akun dari halaman masuk (username dan kode undangan dengan jeda kode salah 10, 30, 60, 120 detik lalu 5 menit, lalu kata sandi buatan sendiri), Atur Ambang (0 sampai 1, aturan peluang > ambang), Sinkronisasi (enam tahap dan ringkasan hasil) |

Akun tidak dibuat lewat website SiLAKES. Admin pertama dibuat di server (`flask buat-admin`), lalu admin membuat akun petugas di aplikasi (menu Pengguna, Tambah Akun) dan mengisi username pegawai SiLAKES agar foto pegawai terambil. Petugas yang lupa kata sandi meminta admin meresetnya di form ubah akun.

Setiap halaman data memiliki kondisi memuat, kosong, dan galat. Setiap kondisi menyebut penyebabnya dan tindakan berikutnya.

## Logo dan splash

- Logo memakai lambang Kabupaten Sumenep (`assets/images/logo.png`). Berkas ini sama dengan `public/logo/Sumenep-logo.png` yang dipakai SiLAKES pada halaman hasil (`reviewHasil.vue` dan `viewPDFHasil.vue`).
- Ikon peluncur, ikon adaptif, dan splash Android 12 ke atas (`values-v31`) memakai lambang yang sama dengan latar putih.
- Splash Flutter menunggu bingkai pertama tergambar, lalu tampil paling sedikit 1,2 detik sambil memuat sesi. Tanpa penantian ini, splash hampir tidak terlihat saat aplikasi dibuka dari keadaan mati (temuan uji nomor 6 pada BAB IV).

## Pengujian

| Jenis | Perintah | Hasil terakhir |
|---|---|---|
| Analisis statis | `flutter analyze` | tidak ada temuan |
| Uji widget | `flutter test` | 89 lulus: `kunci_test.dart` 16 (PIN, layar kunci, sidik jari, papan PIN dengan Reset dan Hapus), `pengguna_test.dart` 15 (kelola akun, undangan, aktivasi), `masuk_lupa_sandi_test.dart` 12 (Ingat saya, lupa kata sandi, OTP), `tiket_test.dart` 11 (tiket, obrolan, lonceng), `akun_test.dart` 10 (tab Akun, Ubah Profil dengan foto, nama, dan email, ubah kata sandi dengan tautan lupa kata sandi, aturan kata sandi di bawah konfirmasi), `isian_test.dart` 8 (bintang wajib, Reset, isian bertingkat yang digulir utuh ke atas papan ketik), `dashboard_test.dart` 7, `izin_bantuan_test.dart` 7 (gerbang izin notifikasi, tombol Butuh Bantuan hanya di tab Akun petugas, titik merah berkedip dan diam bila animasi dimatikan, SnackBar tidak menutupi tombol, logout saat Firebase tidak terjangkau), dan `widget_test.dart` 3 |
| Lupa kata sandi dan Ingat saya di emulator | Layanan lokal dengan `EMAIL_MODE=berkas`, alat baca kode `python test_driver/kotak_surat.py <FOLDER_KOTAK_SURAT>` (port 5098), lalu `flutter drive --driver=test_driver/integration_test.dart --target=integration_test/masuk_lupa_sandi_test.dart -d emulator-5554 --dart-define=API_URL=http://10.0.2.2:5000 --dart-define=USER_UJI=... --dart-define=SANDI_UJI=... --dart-define=SANDI_UJI_BARU=...` | Tujuh langkah: minta kode, kode salah, halaman dibuka ulang tanpa email baru, kode benar dan kata sandi baru, kata sandi lama ditolak, Ingat saya bertahan setelah aplikasi dibuka ulang, tanpa Ingat saya sesi berakhir; 8 tangkapan layar `build/uji_emulator/t7_*.png` |
| Tab Akun di emulator | Layanan lokal seperti baris sebelumnya (dengan `FOLDER_FOTO` di luar `instance/foto`), lalu `flutter drive ... --target=integration_test/akun_test.dart` dengan dart-define yang sama | Unggah foto dari perangkat, ubah kata sandi dengan OTP, token baru bertahan setelah aplikasi dibuka ulang, hapus foto, lupa kata sandi dari Akun; 7 tangkapan layar `build/uji_emulator/t8_*.png`. Pemilih foto sistem (galeri) diperiksa terpisah dengan adb |
| Tampilan isian di emulator | `flutter drive --driver=test_driver/integration_test.dart --target=integration_test/tampilan_isian_test.dart -d emulator-5554` | Form dipasang dengan API tiruan, tanpa server; 12 tangkapan layar `build/uji_emulator/t6_*.png` |
| Black box di emulator | `flutter drive --driver=test_driver/integration_test.dart --target=integration_test/black_box_test.dart -d emulator-5554 --dart-define=API_URL=http://10.0.2.2:5000 --dart-define=SANDI_PETUGAS=... --dart-define=SANDI_PETUGAS_BARU=... --dart-define=SANDI_ADMIN=...` | 41 dari 41 skenario sesuai (P01 sampai P25, A01 sampai A16), 28 November 2026 pukul 17.51.43 sampai 17.58.20 WIB. Aplikasi dicopot lebih dulu oleh `bukti_pengujian/uji_resmi.sh` sehingga gerbang izin tampil; izin diberikan lewat `GET /izinkan-notifikasi` pada kotak surat uji (adb `pm grant`), karena dialog izin sistem berada di luar jangkauan integration_test. Layanan harus memakai `EMAIL_MODE=berkas` dan `python test_driver/kotak_surat.py <FOLDER_KOTAK_SURAT>` harus berjalan, karena kode undangan dan OTP dibaca dari kotak surat berkas. Sebelumnya 26 dari 26 (11 November 2026) |

- Skenario black box sama dengan Tabel Rencana Pengujian di BAB III dan Tabel Hasil Pengujian di BAB IV. Urutannya mengikuti cara akun dibuat: halaman login (P01 sampai P05), admin Ahda Firly Barori membuat akun petugas Itsna Jazilah, A.Md.Ak. (A01 sampai A04), petugas memakai akun itu (P06 sampai P14), lalu admin menguji reset kata sandi dan menu lain (A05 sampai A12).
- Basis data uji dibuat baru oleh `bukti_pengujian/siapkan_basis_data_uji.sh` sebelum setiap uji resmi.
- Kata sandi uji diberikan lewat `--dart-define` dan tidak disimpan di repositori. Log yang dilampirkan sudah disamarkan.
- Seluruh uji resmi dan pengumpulan bukti dijalankan oleh `bukti_pengujian/uji_resmi.sh`. Hasilnya:
  - `hasil_black_box_emulator.txt`;
  - `log_flutter_drive.txt`;
  - `log_flutter_analyze.txt`;
  - `log_flutter_test.txt`;
  - `log_kegiatan_uji.txt` (urutan kegiatan beserta waktunya);
  - 46 tangkapan layar di `bukti_pengujian/layar_emulator/`, dengan keterangan di `daftar_tangkapan_layar.tsv`.
- Kontras WCAG semua pasangan teks dan latar memenuhi AA:
  - status perlu ditinjau 6,37;
  - status tidak ada indikasi 4,84;
  - galat 6,68;
  - teks keterangan 6,92;
  - teks putih di atas biru SiLAKES 9,34.

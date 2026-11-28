# DESIGN.md: SiLAKES Analyzer (aplikasi Android petugas laboratorium)

Arah visual ditetapkan penulis pada 6 November 2026: **mengikuti warna SiLAKES**. Isi berkas ini adalah data yang dibaca dari konfigurasi frontend SiLAKES produksi (`tailwind.config.ts` dan kelas status di `src/`), bukan selera agen.

## Identitas

- **Nama aplikasi:** SiLAKES Analyzer. Nama ini sesuai *wireframe* splash dan masuk pada BAB III.
- **Logo:** lambang Kabupaten Sumenep, ditetapkan penulis pada 11 November 2026. Berkasnya diambil dari `public/logo/Sumenep-logo.png` milik SiLAKES, yaitu logo yang dicetak SiLAKES pada halaman hasil (`reviewHasil.vue`, `viewPDFHasil.vue`). Logo `logo-sm` dan `logo-dark` di SiLAKES tidak dipakai karena masih logo bawaan templat Tailwick. Lambang tidak digambar ulang atau diberi efek; ia tampil di atas latar putih pada splash, halaman masuk, ikon peluncur, dan splash Android 12.
- **Pengguna:**
  - petugas laboratorium (ATLM), yang meninjau hasil deteksi;
  - admin, yang mengelola akun, ambang, dan sinkronisasi.
- **Kepribadian:** alat kerja harian yang tenang dan tegas. Petugas membuka aplikasi untuk satu keputusan: profil mana yang perlu ditinjau lebih dulu.

## Palet (dari SiLAKES)

| Token | Nilai | Sumber SiLAKES | Dipakai untuk |
|---|---|---|---|
| brand-700 | `#224097` | `brand.700`, komentar "Biru tua SiLAKES" | Warna utama: bilah atas, tombol utama, tautan |
| brand-900 | `#1B2F63` | `brand.900` | Teks judul di atas latar terang |
| brand-50 | `#EEF2FB` | `brand.50` | Latar baris terpilih |
| body | `#1E293B` | `body` = slate-800 | Teks isi |
| body-bg | `#F1F5F9` | `body-bg` = slate-100 | Latar halaman |
| permukaan | `#FFFFFF` | `body-bordered` = white | Latar kartu dan daftar |
| perlu ditinjau | teks `#92400E` di atas `#FEF3C7` | kelas status *pending*: amber | Status deteksi "Perlu ditinjau" (satu-satunya aksen peringatan) |
| tidak ada indikasi | teks `#047857` di atas `#D1FAE5` | kelas status *approved*: emerald | Status "Tidak ada indikasi" |
| galat | teks `#9F1239` di atas `#FFE4E6` | kelas status *rejected*: rose | Pesan galat dan validasi |

Kontras setiap pasangan teks dan latar diperiksa dengan rumus WCAG sebelum aplikasi diserahkan.

## Tipografi

- **Public Sans**, huruf yang dipakai SiLAKES (`fontFamily.public`).
- Petugas sudah membaca angka hasil di SiLAKES dengan huruf ini, sehingga tampilan aplikasi terasa berasal dari sistem yang sama.
- Angka hasil pemeriksaan memakai angka tabular agar kolom nilai sejajar.

## Dial

`Dial: ENERGY 1 / RHYTHM 1 / MOTION 1`

**Design Read:** aplikasi kerja peninjauan hasil laboratorium untuk petugas laboratorium, dalam bahasa visual SiLAKES (biru tua `#224097`, Public Sans, latar slate-100).

**Alasan:** aplikasi dibuka berulang kali dalam jam kerja. Konsistensi dan kecepatan membaca lebih penting daripada kejutan visual. Gerak dibatasi pada transisi bawaan navigasi dan umpan balik sentuh.

## Motif identitas

Setiap profil ditampilkan sebagai **baris hasil dengan peluang anomali di kanan**. Angka peluangnya besar dan tabular, berlatar warna status. Motif ini dipakai di daftar, detail, dan beranda, sehingga petugas selalu menemukan angka keputusan di tempat yang sama.

## Pola halaman (dari *wireframe* BAB III)

- **Kepala halaman utama:** bilah berisi logo, nama aplikasi, dan pintasan ke Akun. Dipakai pada Beranda petugas, Hasil Deteksi, dan Beranda admin.
- **Kepala halaman turunan:** tombol kembali (tooltip "Kembali") dan judul halaman. Dipakai pada Detail, Penjelasan SHAP, Catat Tindak Lanjut, dan halaman admin yang dibuka dari menu.
- **Navigasi bawah:** petugas memiliki Beranda, Hasil Deteksi, dan Akun; admin memiliki Beranda, Pengguna, Sinkronisasi, dan Akun. Atur Ambang dibuka dari kartu menu di Beranda admin.
- **Tombol aksi di Detail:** "Penjelasan SHAP" dan "Catat Tindak Lanjut" bersebelahan dengan lebar sama. Tombol Catat Tindak Lanjut hanya muncul untuk petugas.
- **Hak cipta:** bagian bawah halaman masuk memuat identitas skripsi (nama, NIM, program studi, fakultas, universitas). Halaman masuk tidak memuat kotak informasi lain.

## Aturan komponen

- **Sudut:** radius 8 dp untuk kartu dan bidang masukan; tombol memakai radius yang sama. Tidak ada bentuk pil, kecuali lencana status yang memang menandai keadaan dan pil filter.
- **Bayangan:** tidak dipakai pada daftar. Kartu dipisahkan dengan latar putih di atas slate-100.
- **Ikon:** hanya ikon Material yang maknanya langsung (kembali, cari, keluar, sinkron). Tidak ada ikon dekoratif.
- **Kondisi tampilan:** setiap halaman data memiliki kondisi kosong, memuat, dan galat, beserta penyebab dan tindakan berikutnya.
- **Avatar akun:** foto akun (dari data pegawai SiLAKES atau diunggah pengguna) dalam lingkaran berbingkai biru; selama foto dimuat atau bila akun belum memiliki foto, inisial nama yang tampil.
- **Foto akun di tab Akun:** tombol "Tambah foto" atau "Ubah foto" membuka lembar bawah berisi kamera, galeri, dan hapus foto (merah, dengan konfirmasi). Keterangan batas berkas tampil di lembar itu.
- **Layar kunci dan papan PIN:** logo, sapaan nama, 6 titik penanda (terisi biru `#224097`, kosong bergaris `#64748B`, kontras 4,76), papan angka 72 x 60 dp, tombol sidik jari di kiri bawah bila aktif, dan "Lupa PIN? Masuk dengan kata sandi". Angka PIN tidak pernah ditampilkan. Pesan PIN salah tampil sebagai galat beserta sisa percobaan; peringatan PIN salah 5 kali tampil merah di halaman masuk.
- **Dashboard Analitik:** disusun dari keputusan petugas, bukan kerangka dashboard bawaan. Urutannya: angka utama "N profil perlu ditinjau" (48 sp) dengan konteks "dari M profil diperiksa (x%)", lalu meteran pola, meteran tindak lanjut, tren, dan riwayat. Meteran berupa daftar baris (nama, jumlah tebal, persen, batang satu warna brand-700 di atas slate-200, ujung membulat), dan setiap baris dapat diketuk untuk menyaring; baris terpilih berlatar brand-50 dan bergaris brand-700. "Belum ditindaklanjuti" memakai warna status perlu ditinjau `#92400E` beserta ikon jam, tidak hanya warna. Filter aktif tampil sebagai cip yang dapat dihapus. Tidak ada angka delta atau perbandingan periode, karena tidak ada pembanding yang disepakati.
- **Grafik tren:** satu seri batang (jumlah kejadian per periode) berwarna brand-700, garis bantu horizontal slate-200, label sumbu bawah dijarangkan menjadi sekitar enam label, judul berupa pertanyaan yang dijawab grafik ("Profil perlu ditinjau per hari"), tooltip saat batang diketuk ("12 Nov / 3 kejadian dari 14 profil diperiksa"), dan tombol "Lihat sebagai tabel" untuk angka persis dan pembaca layar. Diperiksa dan kejadian tidak digambar pada dua sumbu.
- **Nama pasien:** tampil di riwayat dashboard dan laporan PDF. Bila nama belum dibaca dari SiLAKES, judul baris memakai kode pasien samaran ("Pasien 2C3E-29"), dan satu keterangan di atas daftar menjelaskannya; nama tidak pernah dikarang. Kotak info terkunci di bawah dashboard mengingatkan bahwa laporan memuat data pasien.
- **Lonceng:** ikon lonceng brand-700 di kepala halaman utama, dengan lencana jumlah belum dibaca berlatar `#9F1239` (angka, bukan hanya warna; tooltip menyebut jumlahnya). Pusat notifikasi memakai pil kelompok "Perlu tindakan (n)" dan "Informasi (n)". Notifikasi belum dibaca berlatar brand-50, bergaris brand-700, berjudul tebal, dan bertitik biru di kanan; titik itu menandai keadaan nyata dan tidak berkedip. Waktu ditulis relatif ("baru saja", "3 menit lalu").
- **Obrolan tiket:** pesan sendiri di kanan berlatar brand-700 dengan teks putih, pesan pihak lain di kiri berlatar putih bergaris dengan nama pengirim di atasnya; sudut gelembung 14 dp dengan satu sudut 4 dp ke arah pengirim. Di bawah pesan sendiri: jam, "diubah" bila diubah, dan "Terkirim" (centang abu-abu) atau "Dilihat 10.21" (centang ganda hijau `#047857`). Pesan yang dapat diubah diberi petunjuk "Tekan lama untuk mengubah atau menarik"; menunya lembar bawah, dan tarik pesan selalu dikonfirmasi. Pesan ditarik tampil miring abu-abu dengan ikon larangan. Daftar terbalik sehingga pesan terbaru selalu dekat bilah ketik. Tiket Selesai mengganti bilah ketik dengan keterangan.
- **Status tiket:** Baru berupa lencana terisi biru (perlu diambil admin), Diproses lencana bergaris, Selesai lencana bergaris dengan tanda centang. Warna status deteksi (perlu ditinjau, tidak ada indikasi) tidak dipakai untuk tiket.
- **Notifikasi perangkat:** kanal Android "Tiket dan pemberitahuan" (prioritas tinggi), ikon kecil lonceng putih satu warna, warna aksen brand-700.
- **Pil filter:** `PilFilter` (`lib/widget/umum.dart`), misalnya "Semua Peran **(14)**": label berbobot 500 dan jumlah dalam kurung berbobot 800. Pil dipilih berlatar biru `#224097` dengan teks putih. Pil membungkus ke baris berikutnya (`Wrap`), tidak digulir ke samping, sehingga tidak ada pil yang terpotong. Dipakai pada Kelola Akun dan Hasil Deteksi.
- **Tombol bergaris nonaktif:** garisnya ikut pudar ke `#64748B` (kontras 4,34 di atas slate-100), agar tidak terbaca sebagai tombol aktif.
- **Hitung mundur jeda kode salah:** tombol periksa kode nonaktif dengan teks "Coba lagi dalam 0:10"; jedanya berasal dari server (10, 30, 60, 120 detik, lalu 5 menit). Langkah membuat kata sandi tidak memakai hitung mundur.
- **Isian terkunci:** email yang terverifikasi tampil nonaktif dengan ikon terverifikasi hijau, teks email tetap berwarna teks biasa, dan keterangan hijau `#047857` (kontras 5,01 di atas slate-100). Isian nonaktif tidak dibiarkan pudar bila isinya informasi penting.
- **Hapus akun:** bagian terpisah di bawah tombol simpan, berjudul merah, dengan tombol bergaris merah. Dialognya meminta alasan wajib (5 sampai 500 karakter) dan menjelaskan bahwa akun diarsipkan.
- **Daftar di dalam kartu:** ListTile di dalam kartu dibungkus Material transparan agar efek sentuh terlihat.
- **Kolom kata sandi:** selalu memiliki ikon mata (tooltip "Tampilkan kata sandi" / "Sembunyikan kata sandi"), di halaman masuk, lupa kata sandi, ubah kata sandi, dan aktivasi akun. Form akun admin tidak memiliki isian kata sandi.
- **Pesan galat form:** sesudah percobaan simpan pertama, pesan diperbarui setiap kali isian diubah, sehingga pesan lama tidak tertinggal.
- **Label isian:** di atas isian (`IsianBerlabel`, `lib/widget/isian.dart`), bukan di dalam bingkai isian. Isian wajib diberi bintang merah `#9F1239` (kontras 8,02 di atas putih dan 7,32 di atas slate-100). Seluruh baris label dapat diketuk untuk menampilkan tooltip "Wajib diisi", dengan tinggi sasaran ketuk minimal 32 dp. Label tidak diletakkan di dalam bingkai karena di sana ketukan diterima area ketik dan tooltip tidak muncul.
- **Placeholder:** setiap isian teks memiliki placeholder yang menjelaskan isi yang diharapkan sesuai konteks, misalnya "Nama lengkap pegawai beserta gelar" atau contoh format "Misalnya nama@labkesmas". Isian opsional menyebut "Opsional". Placeholder tidak berisi data contoh yang tampak seperti data asli. Placeholder harus tampil utuh di layar 1080 piksel; bila terpotong, dipendekkan.
- **Kotak pesan form:** galat dan informasi memakai `KotakPesan` dengan ikon dan teks, tidak hanya warna (galat `#9F1239` di atas `#FFE4E6`, kontras 6,68; informasi `#047857` di atas `#D1FAE5`, kontras 4,84).
- **Hitung mundur OTP:** sisa waktu berasal dari server dalam detik dan diambil ulang saat halaman dibuka lagi atau aplikasi kembali ke latar depan. Tombol kirim ulang menampilkan sisa jeda, misalnya "Kirim ulang kode dalam 0:42".
- **Baris bawah form:** keterangan "* wajib diisi" di kiri dan tombol Reset di kanan (`BarisReset`), tepat di atas tombol kirim. Reset nonaktif selama isian belum berubah. Form baru dikosongkan; form ubah kembali ke data tersimpan; Atur Ambang kembali ke ambang tersimpan.
- **Data contoh:** tidak ada. Semua angka berasal dari layanan Flask.

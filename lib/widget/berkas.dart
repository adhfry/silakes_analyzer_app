import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Membagikan berkas unduhan lewat dialog bagikan Android (simpan ke Files, kirim ke WhatsApp, email, dan lainnya).
/// Diganti tiruan pada uji widget.
typedef PembagiBerkas = Future<void> Function(List<int> isi, String nama);

/// Berkas ditulis ke folder sementara aplikasi lalu diserahkan ke dialog bagikan sistem. Folder sementara dibersihkan
/// sistem, sehingga daftar akun tidak menumpuk di ponsel.
Future<void> bagikanBerkas(List<int> isi, String nama) async {
  final folder = await getTemporaryDirectory();
  final berkas = File('${folder.path}${Platform.pathSeparator}$nama');
  await berkas.writeAsBytes(isi, flush: true);
  await SharePlus.instance.share(ShareParams(files: [XFile(berkas.path)], title: nama, subject: nama));
}

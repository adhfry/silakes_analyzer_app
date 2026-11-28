import 'package:flutter/material.dart';

import '../tema.dart';

const _gayaLabel = TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Warna.body);

/// Label isian form. Isian wajib diberi bintang merah. Seluruh baris label dapat diketuk untuk menampilkan
/// tooltip "Wajib diisi" (tinggi minimal 32 dp, sehingga sasaran ketuk tidak hanya selebar bintang).
/// Pembaca layar membacakan "<label>, wajib diisi".
///
/// Label diletakkan di atas isian, bukan di dalam InputDecoration, karena di dalam isian ketukan diterima
/// area ketik dan tooltip tidak pernah muncul.
class LabelIsian extends StatelessWidget {
  const LabelIsian(this.teks, {super.key, this.wajib = false, this.gaya = _gayaLabel});
  final String teks;
  final bool wajib;
  final TextStyle gaya;

  @override
  Widget build(BuildContext context) {
    if (!wajib) return Text(teks, style: gaya);
    return Semantics(
      label: '$teks, wajib diisi',
      excludeSemantics: true,
      child: Tooltip(
        message: 'Wajib diisi',
        triggerMode: TooltipTriggerMode.tap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(child: Text(teks, style: gaya)),
            Padding(
              padding: const EdgeInsets.only(left: 4, right: 8),
              child: Text('*', style: gaya.copyWith(color: Warna.galatTeks, fontWeight: FontWeight.w700)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Label di atas isian, dipakai semua form agar letak bintang wajib sama.
class IsianBerlabel extends StatelessWidget {
  const IsianBerlabel(this.label, {super.key, required this.child, this.wajib = false});
  final String label;
  final bool wajib;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: EdgeInsets.only(bottom: wajib ? 2 : 8),
          child: LabelIsian(label, wajib: wajib),
        ),
      ),
      // Wadah semantik sendiri: tanpa ini, isian tunggal di dalam ListView digabung ke simpul item daftar,
      // sehingga kotak fokus TalkBack menutupi seluruh isi halaman, bukan hanya isian.
      Semantics(container: true, child: child),
    ]).tampakUtuh();
  }
}

extension TampakUtuhX on Widget {
  Widget tampakUtuh() => TampakUtuh(child: this);
}

/// Saat isian di dalamnya fokus, seluruh widget ini (label, kotak isian, penghitung karakter, dan pesan galat di
/// bawahnya) digulir ke atas papan ketik. Bawaan Flutter (scrollPadding) hanya menjaga kursor tetap terlihat,
/// sehingga bagian bawah isian bertingkat beberapa baris dapat tertutup papan ketik.
class TampakUtuh extends StatefulWidget {
  const TampakUtuh({super.key, required this.child});
  final Widget child;

  @override
  State<TampakUtuh> createState() => _TampakUtuhState();
}

class _TampakUtuhState extends State<TampakUtuh> with WidgetsBindingObserver {
  bool _fokus = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Papan ketik muncul bertahap dan mengubah ukuran jendela pada setiap bingkai. Isian halaman tidak melihatnya
  // lewat MediaQuery karena Scaffold menghapus viewInsets dari isinya, sehingga yang didengar perubahan jendela.
  @override
  void didChangeMetrics() {
    if (_fokus) _tampakkan(Duration.zero);
  }

  void _tampakkan(Duration durasi) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_fokus) return;
      Scrollable.ensureVisible(context, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd, duration: durasi);
    });
  }

  @override
  Widget build(BuildContext context) => Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (fokus) {
          _fokus = fokus;
          if (fokus) _tampakkan(const Duration(milliseconds: 150));
        },
        child: widget.child,
      );
}

/// Kotak pesan di dalam form. Galat memakai warna galat dan ikon, sehingga tidak hanya dibedakan oleh warna;
/// pesan informasi memakai warna aman.
class KotakPesan extends StatelessWidget {
  const KotakPesan(this.pesan, {super.key, this.galat = true});
  final String pesan;
  final bool galat;

  @override
  Widget build(BuildContext context) {
    final warna = galat ? Warna.galatTeks : Warna.amanTeks;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: galat ? Warna.galatLatar : Warna.amanLatar, borderRadius: BorderRadius.circular(radius)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(galat ? Icons.error_outline : Icons.check_circle_outline, size: 20, color: warna),
          const SizedBox(width: 10),
          Expanded(child: Text(pesan, style: TextStyle(color: warna, height: 1.35))),
        ]),
      ),
    );
  }
}

/// Baris di bawah setiap form: keterangan "* wajib diisi" di kiri dan tombol Reset di kanan.
/// `onReset` null berarti isian belum diubah, sehingga tombol nonaktif.
class BarisReset extends StatelessWidget {
  const BarisReset({super.key, required this.onReset, required this.keteranganReset, this.adaWajib = true});
  final VoidCallback? onReset;
  final String keteranganReset;
  final bool adaWajib;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Expanded(
        child: adaWajib
            ? const Text.rich(
                TextSpan(children: [
                  TextSpan(text: '*', style: TextStyle(color: Warna.galatTeks, fontWeight: FontWeight.w700)),
                  TextSpan(text: ' wajib diisi'),
                ]),
                style: TextStyle(fontSize: 13, color: Warna.bodyLemah),
              )
            : const SizedBox.shrink(),
      ),
      Tooltip(
        message: keteranganReset,
        child: TextButton.icon(
          onPressed: onReset,
          style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
          icon: const Icon(Icons.restart_alt, size: 20),
          label: const Text('Reset'),
        ),
      ),
    ]);
  }
}

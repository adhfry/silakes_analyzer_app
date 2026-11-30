import 'package:flutter/material.dart';

import '../tema.dart';

/// Bilah ketik di bawah halaman (komentar issue dan balasan pesan admin). `konteks` menampilkan baris
/// "Membalas ..." beserta tombol batal; `onBatal` menghapus konteks tersebut.
class BilahKetik extends StatelessWidget {
  const BilahKetik({
    super.key,
    required this.isi,
    required this.petunjuk,
    required this.mengirim,
    required this.onKirim,
    required this.onUbah,
    this.konteks,
    this.onBatal,
    this.tooltipKirim = 'Kirim',
    this.ikonKonteks = Icons.reply,
    this.tooltipBatal = 'Batal membalas',
    this.ikonKirim = Icons.send,
  });

  final TextEditingController isi;
  final String petunjuk;
  final bool mengirim;
  final VoidCallback onKirim;
  final VoidCallback onUbah;
  final String? konteks;
  final VoidCallback? onBatal;
  final String tooltipKirim;
  final IconData ikonKonteks;
  final String tooltipBatal;
  final IconData ikonKirim;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: Warna.permukaan,
      border: Border(top: BorderSide(color: Warna.garis)),
    ),
    padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
    child: SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (konteks != null)
            Row(
              children: [
                Icon(ikonKonteks, size: 18, color: Warna.brand700),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    konteks!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: Warna.brand700),
                  ),
                ),
                IconButton(tooltip: tooltipBatal, onPressed: onBatal, icon: const Icon(Icons.close)),
              ],
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: isi,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: 2000,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => onUbah(),
                  decoration: InputDecoration(hintText: petunjuk, counterText: ''),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                tooltip: tooltipKirim,
                onPressed: mengirim || isi.text.trim().isEmpty ? null : onKirim,
                style: IconButton.styleFrom(backgroundColor: Warna.brand700, minimumSize: const Size(48, 48)),
                icon: mengirim
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                      )
                    : Icon(ikonKirim, color: Colors.white),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

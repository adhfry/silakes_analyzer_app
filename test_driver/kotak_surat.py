"""Alat uji integration_test (masuk_lupa_sandi_test.dart dan black_box_test.dart): membacakan kode OTP atau kode
aktivasi terakhir dari kotak surat berkas
layanan (EMAIL_MODE=berkas) kepada uji di emulator.

    python test_driver/kotak_surat.py <FOLDER_KOTAK_SURAT layanan>

GET /kode   -> kode 6 angka pada email terakhir
GET /jumlah -> jumlah email di kotak surat
GET /izinkan-notifikasi -> memberi izin notifikasi ke aplikasi di emulator (adb pm grant), pengganti pengguna yang
                           menyalakan notifikasi di pengaturan Android
Hanya mendengarkan 127.0.0.1 (emulator menjangkaunya lewat 10.0.2.2). Bukan bagian aplikasi.
"""
import os
import re
import subprocess
import sys
from email import policy
from email.parser import BytesParser
from http.server import BaseHTTPRequestHandler, HTTPServer

KOTAK = sys.argv[1]
ADB = os.environ.get('ADB', os.path.join(os.environ.get('LOCALAPPDATA', ''), 'Android', 'Sdk', 'platform-tools', 'adb.exe'))
PAKET = 'id.ac.uniba.silakes_analyzer'


def surat():
    if not os.path.isdir(KOTAK):
        return []
    hasil = []
    for nama in sorted(os.listdir(KOTAK)):
        with open(os.path.join(KOTAK, nama), 'rb') as f:
            hasil.append(BytesParser(policy=policy.default).parse(f).get_content())
    return hasil


class Penangan(BaseHTTPRequestHandler):
    def do_GET(self):
        daftar = surat()
        if self.path == '/jumlah':
            isi = str(len(daftar))
        elif self.path == '/izinkan-notifikasi':
            r = subprocess.run([ADB, 'shell', 'pm', 'grant', PAKET, 'android.permission.POST_NOTIFICATIONS'],
                               capture_output=True)
            isi = 'ok' if r.returncode == 0 else ''
        elif self.path == '/kode' and daftar:
            # Kode OTP tertulis sendiri pada satu baris; kode undangan tertulis sebagai "Kode aktivasi: 123456".
            m = re.search(r'^\s+(?:Kode aktivasi:\s*)?(\d{6})\s*$', daftar[-1], re.M)
            isi = m.group(1) if m else ''
        else:
            isi = ''
        self.send_response(200 if isi else 404)
        self.send_header('Content-Type', 'text/plain')
        self.end_headers()
        self.wfile.write(isi.encode())

    def log_message(self, *a):
        pass


HTTPServer(('127.0.0.1', 5098), Penangan).serve_forever()

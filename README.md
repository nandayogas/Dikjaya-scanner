# DIKJAYA SCANNER PRO (Flutter + ELM327 Bluetooth)

Scanner diagnostik OBD-II via adaptor ELM327 Bluetooth klasik.
Semua data berasal dari komunikasi nyata adapter/ECU. Tidak ada simulasi,
data dummy, atau nilai buatan di kode produksi (`lib/`).

## Status koneksi (sengaja dipisah)
1. Bluetooth Connected
2. Adapter Responding (ATZ dijawab ELM327)
3. ECU Communication Established (0100 dijawab ECU)
4. ECU Not Responding

## Cakupan yang diimplementasikan
- OBD-II standar (SAE J1979): DTC Mode 03/07/0A, MIL & jumlah DTC (0101),
  Freeze Frame (Mode 02), Live Data (Mode 01), Clear DTC (Mode 04).
- Clear DTC: konfirmasi pengguna, syarat mesin mati (RPM 0 bila terbaca),
  respons ECU ditampilkan, scan ulang, "terverifikasi" hanya bila ECU ack
  (0x44) DAN scan ulang tidak menemukan kode tersimpan.
- Terminal: log TX/RX/timeout/error nyata. Mode 04/14/dll diblokir dari
  ketikan bebas.

## TIDAK diimplementasikan (jujur)
- Honda PGM-FI, Yamaha FI, Kawasaki FI: protokol proprietari belum
  terdokumentasi/divalidasi. Tercantum "BELUM ADA" di Pengaturan.
- Pembacaan VIN / identifikasi kendaraan (Mode 09). Aplikasi tidak
  menampilkan info kendaraan apa pun.
- Banyak ECU motor tidak menjawab OBD-II. Kompatibilitas motor tertentu
  belum diuji dan tidak diklaim.

## Database referensi DTC
`lib/data/dtc_reference.dart`: kamus kode generik SAE J2012. Itu referensi,
bukan hasil scan. Isinya ringkasan oleh pengembang dan WAJIB diverifikasi
terhadap dokumen standar sebelum rilis. Kode di luar kamus tampil
"tidak ada di database referensi" (tidak menebak).

## Pengujian
`flutter test`. Fixture di `test/` diturunkan dari spesifikasi (bukan
rekaman kendaraan). Tambahkan rekaman nyata dari tab Terminal ke
`test/fixtures/`. Fixture tidak pernah masuk ke aplikasi produksi.

## Build otomatis (GitHub Actions)
Push ke GitHub; workflow menjalankan analyze, test, lalu build APK
(artifact: dikjaya-scanner-apk).

### Tanda tangan tetap
Secrets: KEYSTORE_BASE64, KEYSTORE_PASSWORD, KEY_ALIAS (Settings > Secrets
and variables > Actions). Simpan keystore asli; bila hilang, pembaruan tidak
bisa diinstal di atas versi lama.

### Rilis versi baru
1. Naikkan `version` di pubspec.yaml (angka setelah + harus naik).
2. `git tag v0.2.0 && git push origin v0.2.0`
3. Workflow membuat Release berisi DIKJAYA-Scanner.apk. Aplikasi mengecek
   Release terbaru lewat Pengaturan > Cek pembaruan (repo harus publik).

## Catatan pemakaian
Pasangkan ELM327 dulu di pengaturan Bluetooth HP (PIN 1234/0000).

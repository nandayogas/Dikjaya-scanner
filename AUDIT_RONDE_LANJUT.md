# Audit lanjutan DIKJAYA SCANNER PRO

## Status verifikasi (JUJUR)
- Lingkungan pengerjaan TIDAK memiliki Flutter/Dart SDK, jadi `flutter pub get`,
  `flutter analyze`, `flutter test`, dan build APK BELUM dijalankan.
- Perubahan di bawah diperiksa dengan membaca kode dan pemeriksaan
  keseimbangan kurung. Wajib dijalankan ulang di mesin Anda sebelum rilis.

## File yang diubah
1. lib/core/elm/elm_adapter.dart
2. lib/ui/connect_page.dart
3. lib/app/app_state.dart
4. .github/workflows/build-apk.yml

## Bug yang diperbaiki
| # | Temuan | Dampak | Perbaikan |
|---|--------|--------|-----------|
| 1 | Perintah yang timeout bisa menerima balasan terlambatnya sebagai jawaban perintah berikutnya | Data ECU salah dikaitkan ke perintah lain (risiko data keliru) | Status `_stale`: setelah timeout, perintah berikutnya menunggu tanda '>' lebih dulu (maks 1,5 detik); balasan terlambat dibuang dan dicatat di log |
| 2 | `close()` tidak menyelesaikan perintah yang sedang menunggu | Perintah tetap menggantung sampai timeout penuh setelah Disconnect | Perintah pending diselesaikan dengan status disconnected |
| 3 | `reconnect()` berhenti setelah percobaan pertama bila adapter sudah ada tetapi ATZ gagal, padahal kode menyatakan "maks. 2 percobaan" | Perilaku tidak sesuai dokumentasi | Sambung ulang hanya dianggap berhasil bila adapter Bluetooth sudah ada |
| 4 | Izin Bluetooth yang ditolak tidak ditangani; aplikasi tetap mencoba memindai | Pengguna tidak tahu penyebab kegagalan | Pesan jelas bila izin Bluetooth ditolak; lokasi tidak memblokir perangkat yang sudah dipasangkan |
| 5 | `setState` bisa dipanggil setelah halaman ditutup (saat dialog izin masih terbuka) | Potensi exception "setState after dispose" | Pengecekan `mounted` di seluruh jalur asinkron |
| 6 | Manifest meminta ACCESS_FINE_LOCATION untuk semua versi Android, dan BLUETOOTH_SCAN tanpa `neverForLocation` | Izin lokasi tidak perlu di Android 12+ (melanggar "jangan minta izin yang tidak diperlukan") | Lokasi dibatasi `maxSdkVersion=30`; BLUETOOTH_SCAN diberi `neverForLocation` |

## Temuan yang BELUM diperbaiki (perlu diverifikasi)
- `bluetooth_transport.dart`: `(_conn as dynamic).close()` ditelan oleh `catch (_)`.
  Jika metode `close` tidak ada di versi package yang dipakai, socket tidak pernah
  ditutup dan tidak ada yang tahu. Periksa API `flutter_blue_classic` yang terpasang
  dan ganti dengan pemanggilan yang tipenya jelas.
- `bluetooth_transport.dart`: `_conn.input ?? Stream.empty()`. Bila `input` null,
  stream langsung selesai, dan aplikasi akan menganggap koneksi putus tepat setelah
  tersambung. Pastikan `input` tidak pernah null pada versi package yang dipakai.
- `connect()` memakai `.timeout(25 s)`. Jika koneksi selesai setelah timeout,
  koneksi itu bocor karena tidak ditutup.
- `pubspec.yaml` memakai `flutter_blue_classic: any` (dan beberapa paket lain).
  Tidak ada `pubspec.lock` di repositori, sehingga build tidak bisa direproduksi
  dan rilis paket baru bisa memutus build. Commit `pubspec.lock` setelah
  `flutter pub get` pertama kali di mesin Anda.
- minSdk/targetSdk tidak diatur di repositori karena folder `android/` dibuat ulang
  oleh `flutter create` setiap build. Target Android 8 (minSdk 26) harus ditetapkan
  di workflow dan diverifikasi.
- Workflow menjalankan `flutter analyze --no-fatal-infos --no-fatal-warnings`,
  sehingga warning tidak menggagalkan build. Pertimbangkan `--fatal-warnings`
  setelah kode bersih.
- `parser`: cabang `_hdr` (baris 3 digit dianggap jumlah byte) benar untuk
  multi-frame CAN dengan header OFF, tetapi belum diuji dengan rekaman nyata.
- Test: perintah yang sengaja tidak dijawab kini menambah jeda 1,5 detik
  pada perintah berikutnya. Jika test menjadi lambat, sesuaikan fixture.

## Yang sudah benar (dibaca dan diverifikasi dari kode)
- Parser DTC (Mode 03/07/0A) dan penanganan byte jumlah DTC pada CAN.
- Freeze Frame (Mode 02): indeks frame dan DTC.
- Status MIL dan jumlah DTC dari Mode 01 PID 01.
- Clear DTC: hanya dikirim bila ECU sudah tersambung, memeriksa respons 0x44,
  dan melakukan pemindaian ulang sebelum menyatakan "terverifikasi".
- Tidak ditemukan data acak, dummy, atau simulasi di `lib/`.
- Tombol Connect, Disconnect, Periksa ECU, dan Sambung ulang terhubung ke aksi nyata.

## Yang belum dikerjakan dari daftar prompt
- Rebuild UI premium (halaman Freeze Frame dan Info Adapter, animasi, responsif).
- Arsitektur modular per merek motor: protokol Honda/Yamaha/Kawasaki sengaja
  tidak diklaim karena belum terdokumentasi dan belum diuji.
- Pembacaan VIN (Mode 09) belum ada.

## Pengujian yang wajib dilakukan dengan ECU nyata
1. Koneksi ELM327 Bluetooth Classic di Android 8, 11, 12+, dan 15.
2. Bluetooth dimatikan saat aplikasi berjalan; putus saat Mode 03 sedang dibaca.
3. Izin ditolak lalu diizinkan dari pengaturan.
4. Clear DTC pada motor nyata dengan mesin mati.
5. Freeze Frame pada motor yang menyimpan data.
6. Rekaman balasan dari tab Terminal disimpan ke test/fixtures/.

## Perintah verifikasi yang harus dijalankan
    flutter pub get
    flutter analyze
    flutter test
    flutter build apk --release

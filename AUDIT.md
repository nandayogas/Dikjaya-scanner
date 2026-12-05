# Audit source lama (DIKJAYA Scanner 0.1.0)

| # | Temuan | Lokasi lama | Dampak | Perbaikan |
|---|--------|-------------|--------|-----------|
| 1 | Timeout/ERROR/NO DATA dikembalikan sebagai string biasa lalu di-parse | elm327.dart `send` | Timeout pada Mode 03 -> daftar kode kosong -> UI menulis "Tidak ada kode error terbaca" (klaim bebas kode PALSU) | `ElmResultKind`; hanya balasan 43 yang valid yang dihitung; timeout = error |
| 2 | Pindah ke dashboard setelah ATZ.. tanpa memeriksa balasan | main.dart `_connect` | Tampak "terhubung" padahal adapter/ECU diam | 4 status terpisah; ECU dianggap terjalin hanya bila 0100 dijawab valid |
| 3 | Clear DTC kirim `04` lalu `_codes = null` | `_clear` | Tidak ada cek respons 0x44, tidak ada scan ulang, tampilan berubah tanpa bukti | Alur: syarat RPM, kirim tanpa retry, validasi 0x44/7F, scan ulang, status "terverifikasi" hanya bila terbukti |
| 4 | Parser DTC memotong 4 hex per potongan setelah `43` untuk semua protokol | `Obd.parseDtc` | Pada CAN ada byte jumlah DTC -> kode salah terbaca | Deteksi protokol (ATDPN); byte jumlah dibuang pada CAN; multi-frame (`0:`/`1:`) dirakit |
| 5 | Hanya Mode 03 | `DtcTab` | Tidak ada pending/permanen/freeze frame | Mode 03/07/0A + Mode 02 |
| 6 | Kamus kode merek (Honda/Yamaha/Kawasaki) ditampilkan di bawah hasil scan | dtc_db.dart + `DtcTab` | Isi tidak terverifikasi (README mengakuinya) dan tampak seperti hasil diagnosa | Dihapus dari produksi; hanya referensi generik SAE J2012 dengan sumber & tingkat validitas |
| 7 | Dropdown merek mengesankan Honda/Yamaha/Kawasaki didukung, padahal hanya ATSP 3/4/5 | ConnectPage | Klaim kompatibilitas tidak teruji | Registri protokol: hanya OBD-II "TERSEDIA", lainnya "BELUM ADA" |
| 8 | Polling semua PID tanpa memeriksa PID yang didukung | `_loop` | Beban adapter, 3 s timeout per PID tak didukung | Baca bitmask 0100/0120/..; hanya PID didukung yang di-poll |
| 9 | `_toggle` tanpa token | `LiveTab` | Start-Stop-Start cepat menjalankan loop ganda | Token run; satu loop aktif |
| 10 | Tegangan memakai PID 0x42 diberi label modul | `_pids` | PID 0x42 tidak selalu ada; bukan tegangan aki | ATRV (diukur adapter) diberi label jelas + 0x42 terpisah |
| 11 | Tidak ada timestamp, min/maks/rata-rata, grafik, status per parameter | LiveTab | Fitur diminta tidak ada | Ditambahkan, berdasarkan sampel nyata saja; N/A bila tidak ada |
| 12 | Busy-wait `while (_pending != null)` | `send` | Boros, rawan balapan | Antrean future serial |
| 13 | Putus Bluetooth hanya set `connected=false` | Elm327 | UI tidak tahu, perintah menggantung | Status `disconnected`, pending dibatalkan, sambung ulang terkontrol |
| 14 | Terminal bebas kirim apa saja | TerminalTab | Mode 04/ATPP bisa terkirim tanpa konfirmasi | `CommandGuard` |
| 15 | Workflow `rm -rf test` | build-apk.yml | Folder test akan terhapus saat build | test dicadangkan; ditambah analyze + test |

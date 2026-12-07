# GrokClone — Flutter APK + Pterodactyl API Server

Project Android menggunakan Flutter/Dart dan API proxy Node.js untuk DeepSeek.

## A. Siapkan API Server Pterodactyl

1. Buat server baru di Pterodactyl dengan egg Node.js (Node 18 atau lebih baru).
2. Alokasikan port di **Network → Allocations**. Catat port yang dialokasikan.
3. Upload isi folder `api-server` ke root server Pterodactyl.
4. Atur startup command: `npm start`.
5. Tambahkan startup/environment variables:
   - `DEEPSEEK_API_KEY` = API key DeepSeek milikmu.
   - `API_ACCESS_TOKEN` = token acak panjang untuk melindungi endpoint API.
6. `SERVER_PORT` adalah built-in environment variable yang otomatis disediakan Pterodactyl untuk primary allocation; jangan membuat variable custom bernama `SERVER_PORT` karena nama ini reserved.
7. Start server. Log harus menunjukkan `ONLINE 0.0.0.0:<port>`.
8. Tes `http://IP-ATAU-DOMAIN:PORT/health`. Respons harus memuat `"ok":true` dan `"port":PORT`.

**Penting tentang Pterodactyl:** port yang dipakai proses harus sama dengan allocation yang ditetapkan panel. Server hanya membaca built-in `SERVER_PORT` dari Pterodactyl. Dokumentasi Pterodactyl menyatakan `SERVER_PORT` adalah primary allocation port yang otomatis tersedia di container. Jika variabel itu tidak ada atau invalid, proses sengaja berhenti; tidak ada fallback `PORT` atau port statis.

## B. Hubungkan APK ke API Server

1. Install APK.
2. Buka Pengaturan → API Server Pterodactyl.
3. Isi URL lengkap dengan port allocation, misalnya `http://domain-kamu:12345`.
4. URL API yang sudah diisi sebagai default APK: `http://alfa-store-officials.alfamarket2.my.id:3748`. Masukkan `API_ACCESS_TOKEN` yang sama dengan environment server.
5. Pilih model dan tekan **Tes Koneksi**.
6. Simpan jika health check berhasil dan port cocok.

APK selalu memanggil `/health` terlebih dahulu. Jika nomor port URL APK tidak sama dengan port yang dilaporkan server, permintaan AI dibatalkan.

Gunakan HTTPS reverse proxy/domain jika aplikasi dipakai di jaringan publik. HTTP diaktifkan pada Android manifest untuk memudahkan tes; koneksi HTTP tidak terenkripsi.

## C. Build APK melalui GitHub

1. Upload semua isi project ini ke root repository GitHub.
2. Buka Actions → Build GrokClone APK → Run workflow.
3. Download artifact `GrokClone-release` setelah workflow sukses.

Workflow membuat folder Android, memasang dependency, menerapkan label/cleartext policy, membuat launcher icon dari gambar yang diberikan, lalu build APK release.

## D. Fitur yang tersedia pada source ini

- Flutter UI berbasis Dart; tidak ada halaman HTML buatan.
- Chat DeepSeek melalui API server.
- Riwayat percakapan lokal.
- Upload teks dan gambar ke prompt AI (dukungan vision tergantung model/provider DeepSeek).
- Workspace lokal, buat project, buat file, edit dan simpan file teks.
- Pemeriksaan koneksi dan validasi port APK terhadap port server.
- API key DeepSeek hanya berada di environment Pterodactyl.
- Access token opsional untuk melindungi API server.

## E. Batasan yang perlu diketahui

- Editor file saat ini mengedit file teks lokal; belum menjalankan/compile project.
- File binary seperti PDF/Office belum diekstrak menjadi teks secara penuh.
- Edit gambar pixel-level/generate gambar memerlukan provider image editing terpisah; DeepSeek chat proxy ini bukan mesin edit gambar.
- Untuk deployment publik, gunakan HTTPS, access token kuat, rate limit, dan batasi CORS sesuai domain aplikasi bila diperlukan.

Rujukan port: [Dokumentasi resmi Pterodactyl — Egg Variables](https://docs.pterodactyl.io/v2/guides/egg-creation/egg-variables).

# 5IVEINDO

Aplikasi pendamping iPhone untuk komunitas GTA V IOS Indonesia. Versi 0.4.0 memakai orientasi landscape dan berjalan di iOS 16.3 atau lebih baru. Aplikasi menyalin alamat server komunitas, memeriksa manifest paket RP, meminta konfirmasi sebelum mengunduh, serta menyediakan ZIP yang sudah diperiksa ukuran dan SHA-256 di aplikasi File.

## Pasang IPA

`5IVEINDO-unsigned.ipa` perlu ditandatangani dengan metode pemasangan IPA yang mendukung perangkatmu. Jika SideStore sudah dipasang dan dikonfigurasi, buka **My Apps**, tekan **+**, lalu pilih IPA dari File. Penyiapan awal SideStore membutuhkan komputer. Profil pengujian Apple Personal Team umumnya kedaluwarsa setelah tujuh hari dan perlu diperbarui.

Aplikasi ini memakai alamat yang terlihat di pengaturan server komunitas GTA, yaitu `id-jkt01.altare.global:25982`. Buka **Cara Main → Siapkan sesi GTA**, salin alamatnya, lalu buka launcher GTA dan masuk melalui **GTA Online → Server Komunitas**. Pembukaan otomatis memerlukan tautan yang benar-benar ditangani oleh launcher. HUD, bank dalam game, dan pemasangan mod langsung memerlukan integrasi tersendiri dengan launcher atau skrip game.

## Launcher 5IVEINDO

- **Whitelist** menampilkan ucapan terima kasih dan pilihan dukungan Bagibagi. Konfirmasi akses dilakukan oleh admin komunitas.
- **Shop** berisi pratinjau 59 kendaraan dan senjata dari DLC GTA Online. Harga masih `(-)`. Kategori Limited dan Special adalah pengelompokan pratinjau 5IVEINDO.
- **Gacha** menampilkan pratinjau peti hadiah.
- **Maps** menyediakan skema offline dengan zoom, geser, dan muat gambar peta dari perangkat. **Cara Main** menyediakan langkah persiapan sesi 5IVEINDO.
- **Settings** menyimpan username, nama tampilan, dan avatar secara lokal. Kunci aplikasi opsional menggunakan autentikasi perangkat.

## Hubungkan paket komunitas

1. Unggah ZIP paket yang boleh didistribusikan ke endpoint HTTPS yang bisa dibaca oleh pemain.
2. Buat manifest berdasarkan [examples/manifest.json](examples/manifest.json). Isi `version`, `filename` (nama ZIP), `url` (URL HTTPS langsung), `sizeBytes` (ukuran sebenarnya), dan `sha256` (digest heksadesimal ZIP). Contoh menggunakan nilai dummy. Ukuran maksimum paket yang diterima yaitu 512 MiB.
3. Unggah manifest ke HTTPS. Tempel URL manifest di **Settings → Atur manifest**. Gunakan **Siapkan sesi GTA** untuk memeriksa paket. Setelah konfirmasi, aplikasi menyimpan ZIP terverifikasi ke **File → Di iPhone Saya → 5IVEINDO → Paket RP**, di folder sesuai versi.
4. Saat merilis paket berbeda, perbarui versi dan nilai manifest. Aplikasi memeriksa hash paket yang sudah ada sebelum melewati unduhan ulang.

## Build ulang dengan GitHub Actions

Simpan isi folder ini di root repository GitHub, termasuk `.github/workflows/build-ipa.yml`. Workflow memakai runner macOS standar dan iPhoneOS SDK. Dari iPhone, buka repository di Safari, masuk ke **Actions → Build iPhone IPA → Run workflow**, lalu unduh artefak **5IVEINDO-unsigned** dari halaman run. Ekstrak ZIP artefak untuk mengambil IPA. Untuk repository publik, runner standar gratis. Repository privat memakai kuota akun.

Build lokal melalui Apple SDK menjalankan `bash scripts/build-ipa.sh` pada macOS. Build silang Linux memakai `ZIG_BIN=/path/to/zig bash scripts/build-ipa.sh` dengan Zig 0.15.2. Build silang memakai sistem iOS yang sudah ada di perangkat saat runtime. Pemeriksa paket memastikan format ZIP, metadata dan executable Mach-O arm64 untuk perangkat iOS.

## Dashboard

Lihat [dashboard/README.md](dashboard/README.md). Isi variabel repository GitHub `FIVEINDO_STATS_URL` sebelum build untuk mengarahkan pencatatan aplikasi ke endpoint HTTPS publik yang sesuai.

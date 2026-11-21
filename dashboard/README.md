# 5IVEINDO Whitelist

Dashboard dan API pada Worker dengan binding Cloudflare D1 bernama `DB`. Jalankan migrasi `drizzle/0000_whitelist.sql` sebelum menerima data. Atur `BAGIBAGI_WEBHOOK_TOKEN` sebagai secret di server, lalu masukkan URL `/webhooks/bagibagi` ke konfigurasi Custom Webhook Bagibagi. Jangan memasukkan token ke source atau IPA.

Untuk membangun IPA yang tersambung, isi `FIVEINDO_STATS_URL` dengan origin HTTPS yang dapat dijangkau aplikasi tanpa autentikasi dashboard. Publikasi Sites yang privat memerlukan autentikasi dan tidak cocok sebagai ingress dari aplikasi atau Bagibagi. Pada deployment terpisah, izinkan POST untuk dua jalur ingress dan batasi akses ke dashboard sesuai kebutuhan.

Whitelist menghitung satu klik pertama per UUID pemasangan. UUID asli tidak disimpan server. Ini bukan daftar akses yang disetujui admin. Klik Donasi menyalin kode yang harus ditempel pemain di kolom pesan Bagibagi. Webhook harus bertanda tangan valid, merujuk kode yang terdaftar, dan memiliki ID transaksi unik. Donasi di luar alur ini tidak ditambahkan.

Untuk deploy ke Cloudflare, salin `wrangler.example.toml` menjadi `wrangler.toml`, buat D1, lalu masukkan ID D1 pada konfigurasi. Jalankan `npx wrangler d1 migrations apply DB --remote`, `npx wrangler secret put BAGIBAGI_WEBHOOK_TOKEN`, dan `npx wrangler deploy`. API publik menghitung pemasangan aplikasi, sehingga angka tidak layak dijadikan daftar akses resmi.

# Butterfly Prototype — Godot 4 (Stage 1 Android Build)

Paket proyek **Godot 4.3** siap ekspor ke `.apk` menggunakan **GitHub Actions** (tanpa perlu buka laptop / install Android Studio).

## Apa yang Sudah Ada di Tahap 1
- **Palet exact PRD:** Black `#08080A`, Cobalt Blue `#1246FF`, White `#F5F3EE`, Deep Navy `#081A66`, Signal Red `#E6192E`.
- **Title Screen** diagonal khas *Butterfly Prototype* + transisi retak (*Tap to Start*).
- **Kontrol Android Landscape + Gamepad + Keyboard:**
  - Floating joystick (bawah kiri)
  - Dodge dengan *invulnerability frames* & pip shard di samping Yuna
  - Auto-attack (*Cobalt Shard*)
  - **Calculation** (tap Yuna → waktu melambat 20%, garis prediksi jalur musuh biru, radial menu 6 bilah)
  - **Time Stop** (`STOP`) & **Rewind 3 detik aman** (`REWIND`) + **Paradox meter**
  - **Absolute Isolation** (`ULT`)
- **Pause Menu + Debug Jump Minute** (`13:00`, `26:00`, `40:00`) & auto-pause saat ganti aplikasi.
- **Persistent Save (`user://butterfly_save.cfg`)** untuk `best_score` & `currency` (Shards).
- **Results Screen** (`TIMELINE BROKEN` / `LOOP AGAIN`).

## Cara Build Jadi `.apk` dari HP (Tanpa Laptop)
1. Ekstrak file `.zip` ini di HP (atau langsung upload isi foldernya ke repository **GitHub** baru kamu).
2. Pastikan file tersembunyi `.github/workflows/build-android.yml` ikut terunggah.
3. Buka repository kamu di browser HP → masuk tab **Actions**.
4. Pilih workflow **Build Android APK (Godot 4.3)** → tekan **Run workflow**.
5. Tunggu sekitar 3–6 menit sampai tanda centang hijau muncul.
6. Klik hasil *run* tersebut → scroll ke **Artifacts** → unduh **`ButterflyPrototype-APK`**.
7. Ekstrak `.zip`-nya lalu install **`ButterflyPrototype.apk`** di HP Android kamu!

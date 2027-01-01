{{-- Isi halaman ini harus sama dengan perilaku kode. Perbarui jika data yang
     disimpan, izin Android, atau layanan pihak ketiga berubah. --}}
@extends('layouts.legal')

@section('title', 'Kebijakan Privasi — Salima')
@section('heading', 'Kebijakan Privasi')
@section('effective', '1 Januari 2027')

@section('body')

<p>
    Kebijakan ini menjelaskan data yang dipakai aplikasi Android Salima dan situs
    <a href="{{ route('landing.home') }}">{{ parse_url(route('landing.home'), PHP_URL_HOST) }}</a>,
    yang dikelola oleh pengembang Salima. Pertanyaan dapat dikirim ke
    <a href="mailto:{{ $email }}">{{ $email }}</a>.
</p>

<h2>Ringkasnya</h2>
<ul>
    <li>Salima dapat dipakai tanpa akun. Masuk dengan Google bersifat opsional.</li>
    <li>Salima tidak menampilkan iklan, tidak memakai layanan analitik, dan tidak menjual data Anda.</li>
    <li>Lokasi Anda diolah di HP dan koordinatnya tidak dikirim ke server Salima.</li>
</ul>

<h2>Data dari akun Google</h2>
<p>
    Jika Anda masuk dengan Google, server Salima menerima token login dari Google,
    lalu menyimpan tiga hal: nomor pengenal akun Google, nama, dan alamat email Anda.
    Token login itu sendiri tidak disimpan. Salima tidak meminta akses ke Gmail,
    Google Drive, kontak, atau data Google lainnya.
</p>
<p>
    Mulai versi 1.0.0-beta.12, aplikasi juga mengambil foto profil Google Anda dari
    server Google saat Anda masuk, untuk ditampilkan di menu bawah dan halaman
    Profil. Foto itu hanya disimpan di HP, tidak disimpan di server Salima, dan
    terhapus dari HP saat Anda keluar atau menghapus akun.
</p>
<p>
    Pengenal akun dipakai untuk mengenali Anda saat masuk kembali. Nama dan email
    dipakai untuk menampilkan akun yang sedang dipakai di halaman Profil. Data ini
    tidak dipakai untuk iklan dan tidak diberikan kepada pihak lain, selain
    penyedia hosting tempat server Salima berjalan.
</p>

<h2>Data lain di server Salima</h2>
<ul>
    <li>
        <strong>Bookmark dan terakhir dibaca:</strong> nomor surah, ayat, halaman,
        dan waktu perubahannya, supaya bisa dibuka di HP lain. Bookmark yang Anda
        hapus tetap tercatat dengan tanda terhapus, supaya tidak muncul lagi dari
        HP lain.
    </li>
    <li>
        <strong>Progress Mengaji</strong> (mulai versi 1.0.0-beta.15): halaman
        mushaf yang dibaca beserta tanggalnya, ayat yang Anda tandai hafal
        beserta tanggalnya, tanggal terakhir surah diulang, dan target harian
        Anda, supaya bisa dibuka di HP lain. Halaman mushaf yang terbuka selama
        20 detik dicatat otomatis. Tanda yang Anda batalkan tetap tercatat
        sebagai batal, supaya tidak muncul lagi dari HP lain.
    </li>
    <li>
        <strong>Akun tamu:</strong> jika Anda tidak masuk dengan Google, aplikasi
        membuat akun tanpa nama dan email untuk menyimpan bookmark, terakhir
        dibaca, dan progres mengaji. Saat Anda masuk dengan Google, datanya ikut pindah ke akun itu.
    </li>
    <li>
        <strong>Sesi masuk:</strong> token yang disimpan dalam bentuk teracak, dan
        waktu terakhir dipakai.
    </li>
    <li>
        <strong>Catatan teknis:</strong> server dapat mencatat alamat IP, waktu,
        jenis perangkat, dan alamat yang diminta, termasuk kata yang Anda cari di
        pencarian ayat. Alamat IP juga dipakai sementara untuk membatasi
        permintaan yang berlebihan. Catatan kesalahan aplikasi dihapus otomatis
        setelah sekitar 14 hari. Lama penyimpanan catatan akses mengikuti
        pengaturan penyedia hosting.
    </li>
</ul>

<h2>Data yang tetap di HP</h2>
<ul>
    <li>
        <strong>Lokasi:</strong> dengan izin Anda, perkiraan lokasi dipakai untuk
        menentukan kabupaten/kota jadwal salat dan menghitung arah kiblat.
        Perhitungannya dilakukan di HP. Yang disimpan di HP hanya kabupaten/kotanya.
        Anda dapat mencabut izin ini kapan saja di pengaturan Android.
    </li>
    <li><strong>Sensor:</strong> kompas HP dibaca untuk layar kiblat dan tidak disimpan.</li>
    <li>
        <strong>Pengaturan dan unduhan:</strong> pilihan qari, terjemahan, pengingat
        salat, hitungan tasbih, halaman yang pernah dibuka, dan murottal yang diunduh.
    </li>
</ul>
<p>
    Jika pencadangan Android aktif, sebagian data aplikasi di HP dapat ikut
    dicadangkan ke akun Google Anda oleh Android.
</p>

<h2>Layanan pihak lain</h2>
<p>
    Aplikasi mengambil beberapa konten langsung dari layanan berikut. Seperti
    kunjungan ke situs web, layanan itu dapat melihat alamat IP HP Anda. Nama,
    email, bookmark, dan progres mengaji Anda tidak dikirim ke sana.
</p>
<ul>
    <li><strong>MyQuran</strong> (api.myquran.com): jadwal salat, dan tanggal hijriah pada versi sebelum 1.0.0-beta.12. Aplikasi mengirim kode kabupaten/kota dan tanggal.</li>
    <li><strong>Quran Foundation</strong>: berkas murottal dan font mushaf.</li>
    <li><strong>GitHub</strong>: berkas suara terjemahan.</li>
    <li><strong>Google</strong>: proses masuk akun, dan penentuan lokasi oleh Android, sesuai <a href="https://policies.google.com/privacy?hl=id">Kebijakan Privasi Google</a>.</li>
</ul>

<h2>Keamanan</h2>
<p>
    Aplikasi berkomunikasi dengan server Salima melalui HTTPS. Token masuk di HP
    disimpan di penyimpanan terenkripsi Android. Salima tidak pernah menerima kata
    sandi Google Anda.
</p>

<h2 id="hapus-akun">Penyimpanan dan penghapusan data</h2>
<p>
    Data akun, bookmark, terakhir dibaca, dan progres mengaji disimpan sampai Anda
    menghapus akun. Keluar dari akun menghapus bookmark, terakhir dibaca, dan
    progres mengaji dari HP, tetapi tidak menghapusnya dari server.
</p>
<p>
    Mulai versi 1.0.0-beta.11, Anda dapat menghapus akun sendiri di aplikasi: buka
    <strong>Profil</strong>, lalu pilih <strong>Hapus akun</strong>, atau
    <strong>Hapus data tamu</strong> jika tidak masuk dengan Google. Akun, sesi
    masuk, bookmark, terakhir dibaca, dan progres mengaji langsung dihapus dari server dan dari HP
    itu, dan tidak dapat dikembalikan.
</p>
<p>
    HP lain yang memakai akun yang sama ikut keluar. Bookmark, terakhir dibaca, dan
    progres mengaji yang sudah tersimpan di HP itu tetap ada di sana sebagai data tamu, sampai Anda
    menghapusnya di HP itu juga.
</p>
<p>
    Jika tidak dapat membuka aplikasi, kirim email ke
    <a href="mailto:{{ $email }}?subject=Hapus%20akun%20Salima">{{ $email }}</a>
    dari alamat Google yang Anda pakai untuk masuk. Lewat alamat yang sama, Anda
    juga dapat meminta salinan atau perbaikan data. Akun tamu hanya dapat dihapus
    dari aplikasi, karena tidak memuat nama atau email yang dapat kami kenali.
</p>
<p>
    Anda juga dapat mencabut akses Salima di
    <a href="https://myaccount.google.com/connections">pengaturan akun Google</a>.
    Ini tidak menghapus data yang sudah tersimpan di server Salima.
</p>

<h2>Situs ini</h2>
<p>
    Situs ini hanya memakai cookie teknis untuk sesi kunjungan, yang berakhir
    setelah sekitar dua jam. Tidak ada cookie iklan atau pelacakan.
</p>

<h2>Perubahan</h2>
<p>
    Jika cara Salima memakai data berubah, halaman ini diperbarui beserta tanggal
    berlakunya.
</p>

@endsection

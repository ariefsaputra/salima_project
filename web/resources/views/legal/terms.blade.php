@extends('layouts.legal')

@section('title', 'Ketentuan Penggunaan — Salima')
@section('heading', 'Ketentuan Penggunaan')
@section('effective', '1 Januari 2027')

@section('body')

<p>Ketentuan ini berlaku saat Anda memakai aplikasi Android dan situs Salima.</p>

<h2>Layanan</h2>
<p>
    Salima membantu Anda membaca Al-Quran dan tafsir, mendengarkan murottal, melihat
    jadwal salat dan arah kiblat, serta membaca dzikir dan doa. Aplikasi ini masih
    dalam tahap beta, jadi fiturnya dapat berubah atau sesekali tidak tersedia.
</p>

<h2>Ketepatan informasi</h2>
<p>
    Jadwal salat, tanggal hijriah, dan arah kiblat bergantung pada sumber data,
    lokasi, dan sensor HP Anda. Bandingkan dengan jadwal atau ketetapan setempat
    jika ada perbedaan. Tafsir dan terjemahan ditampilkan dari sumbernya dan bukan
    pengganti bimbingan ulama.
</p>

<h2>Konten</h2>
<p>
    Teks Al-Quran, terjemahan, tafsir, murottal, dan konten lain tetap milik
    pemegang haknya masing-masing. Sumbernya tercantum di menu Tentang Aplikasi.
</p>

<h2>Pemakaian yang wajar</h2>
<p>
    Jangan mengganggu layanan, mencoba membuka data pengguna lain, atau mengambil
    konten secara massal dari server Salima.
</p>

<h2>Akun dan privasi</h2>
<p>
    Akun bersifat opsional. Cara Salima memakai data dan cara menghapus akun
    dijelaskan di <a href="{{ route('legal.privacy') }}">Kebijakan Privasi</a>.
</p>

<h2>Perubahan dan kontak</h2>
<p>
    Jika ketentuan ini berubah, halaman ini diperbarui beserta tanggal berlakunya.
    Pertanyaan dapat dikirim ke <a href="mailto:{{ $email }}">{{ $email }}</a>.
</p>

@endsection

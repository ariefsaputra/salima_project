
@extends('layouts.landing')

@section('title', 'Salima — Teman Baik dalam Kehidupan Muslim')

@section('content')

<header class="mx-auto flex max-w-7xl items-center justify-between px-6 py-6">
    <a href="/" class="text-3xl font-bold tracking-tight text-[#174E40]">
        salima
    </a>

    <nav class="hidden items-center gap-8 text-sm md:flex">
        <a href="#fitur" class="hover:text-[#174E40]">Fitur</a>
        <a href="#tentang" class="hover:text-[#174E40]">Tentang</a>
        <a href="#kontak" class="hover:text-[#174E40]">Kontak</a>
    </nav>
</header>

<main>

    <section class="mx-auto max-w-7xl px-6 py-24 text-center md:py-36">

        <p class="mb-6 text-sm font-semibold tracking-[0.2em] text-[#174E40]">
            TEMAN BAIK DALAM KEHIDUPAN MUSLIM
        </p>

        <h1 class="mx-auto max-w-4xl text-4xl font-bold leading-tight md:text-7xl">
            Menemani setiap langkah
            <span class="text-[#174E40]">kebaikan.</span>
        </h1>

        <p class="mx-auto mt-7 max-w-2xl text-base leading-8 text-[#78847C] md:text-lg">
            Satu ruang untuk mendekatkan diri kepada Allah,
            menjaga ibadah, dan menjalani kehidupan Muslim
            dengan lebih baik.
        </p>

        <div class="mt-10 flex flex-wrap justify-center gap-4">
            <a href="#fitur"
               class="rounded-full bg-[#174E40] px-8 py-4 text-sm
                      font-semibold text-white transition hover:bg-[#103B30]">
                Kenali Salima
            </a>

            <a href="#tentang"
               class="rounded-full border border-[#174E40] px-8 py-4
                      text-sm font-semibold text-[#174E40]">
                Tentang Kami
            </a>
        </div>

    </section>

    <section id="fitur" class="bg-white px-6 py-24">

        <div class="mx-auto max-w-7xl">

            <div class="mx-auto max-w-2xl text-center">
                <p class="text-sm font-semibold tracking-widest text-[#174E40]">
                    FITUR SALIMA
                </p>

                <h2 class="mt-4 text-3xl font-bold md:text-4xl">
                    Satu aplikasi, banyak kebaikan.
                </h2>

                <p class="mt-5 leading-8 text-[#78847C]">
                    Membantu menjaga rutinitas ibadah dan menemani
                    perjalanan kebaikan dalam kehidupan sehari-hari.
                </p>
            </div>

            <div class="mt-16 grid gap-6 sm:grid-cols-2 lg:grid-cols-4">

                @foreach ([
                    ['Al-Quran', 'Mushaf 604 halaman, terjemahan Indonesia, murottal, bookmark, dan pencarian ayat.'],
                    ['Waktu Shalat', 'Jadwal shalat sesuai kota Anda, pengingat sebelum waktunya, dan arah kiblat.'],
                    ['Tafsir', 'Penjelasan ayat dari beberapa kitab tafsir, termasuk yang berbahasa Indonesia.'],
                    ['Dzikir dan Doa', 'Dzikir dan doa dari hadis sahih dan Al-Quran, serta tasbih digital.'],
                ] as $feature)

                    <article class="rounded-2xl border border-[#E5E5DC] bg-[#F7F5EE] p-7">
                        <div class="mb-6 flex h-12 w-12 items-center justify-center
                                    rounded-xl bg-[#174E40] text-white">
                            <span class="text-lg">✦</span>
                        </div>

                        <h3 class="text-lg font-bold text-[#174E40]">
                            {{ $feature[0] }}
                        </h3>

                        <p class="mt-3 text-sm leading-7 text-[#78847C]">
                            {{ $feature[1] }}
                        </p>
                    </article>

                @endforeach

            </div>

        </div>

    </section>

    <section id="tentang" class="px-6 py-24 text-center">

        <div class="mx-auto max-w-3xl">
            <p class="text-sm font-semibold tracking-widest text-[#174E40]">
                TENTANG SALIMA
            </p>

            <h2 class="mt-5 text-3xl font-bold md:text-4xl">
                Kebaikan dimulai dari langkah kecil.
            </h2>

            <p class="mt-6 leading-8 text-[#78847C]">
                Salima hadir sebagai teman dalam perjalanan kehidupan
                Muslim, membantu menjadikan ibadah dan kebaikan
                sebagai bagian dari keseharian.
            </p>

            <p class="mt-6 leading-8 text-[#78847C]">
                Salima adalah aplikasi Android yang dapat dipakai tanpa akun.
                Masuk dengan Google bersifat opsional, supaya bookmark dan
                bacaan terakhir bisa dibuka lagi saat berganti HP. Lihat
                <a href="{{ route('legal.privacy') }}" class="font-semibold text-[#174E40] underline">Kebijakan Privasi</a>.
            </p>
        </div>

    </section>

</main>

@include('partials.footer')

@endsection

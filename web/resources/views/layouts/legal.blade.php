@extends('layouts.landing')

@section('content')

<header class="mx-auto max-w-3xl px-6 py-6">
    <a href="{{ route('landing.home') }}" class="text-3xl font-bold tracking-tight text-[#174E40]">
        salima
    </a>
</header>

<main class="mx-auto max-w-3xl px-6 pb-20 pt-6 leading-8
             [&_a]:text-[#174E40] [&_a]:underline [&_a]:break-words
             [&_h2]:mt-12 [&_h2]:text-xl [&_h2]:font-bold [&_h2]:text-[#174E40]
             [&_li]:mt-2 [&_p]:mt-4 [&_ul]:mt-4 [&_ul]:list-disc [&_ul]:pl-6">

    <h1 class="text-3xl font-bold leading-tight md:text-4xl">@yield('heading')</h1>
    <p class="text-sm text-[#78847C]">Berlaku sejak @yield('effective')</p>

    @yield('body')

</main>

@include('partials.footer')

@endsection

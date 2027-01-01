<footer id="kontak" class="border-t border-[#E5E5DC] px-6 py-10">

    <div class="mx-auto flex max-w-7xl flex-col justify-between gap-4
                md:flex-row md:items-center">

        <div>
            <div class="text-2xl font-bold text-[#174E40]">salima</div>
            <p class="mt-1 text-sm text-[#78847C]">
                Teman Baik dalam Kehidupan Muslim.
            </p>
        </div>

        <nav class="flex flex-wrap gap-x-6 gap-y-2 text-sm text-[#174E40]">
            <a href="{{ route('legal.privacy') }}" class="hover:underline">Kebijakan Privasi</a>
            <a href="{{ route('legal.terms') }}" class="hover:underline">Ketentuan Penggunaan</a>
            @if ($email = config('services.salima.contact_email'))
                <a href="mailto:{{ $email }}" class="hover:underline">{{ $email }}</a>
            @endif
        </nav>

        <p class="text-sm text-[#78847C]">
            &copy; {{ date('Y') }} Salima. All rights reserved.
        </p>

    </div>

</footer>

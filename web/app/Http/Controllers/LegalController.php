<?php

namespace App\Http\Controllers;

use Illuminate\Contracts\View\View;

class LegalController extends Controller
{
    public function privacy(): View
    {
        return $this->page('legal.privacy');
    }

    public function terms(): View
    {
        return $this->page('legal.terms');
    }

    /**
     * Kebijakan tanpa alamat kontak tidak memenuhi syarat Google, jadi halaman
     * ini baru dibuka setelah alamatnya diisi.
     */
    private function page(string $view): View
    {
        $email = config('services.salima.contact_email');
        abort_if(blank($email), 503);

        return view($view, ['email' => $email]);
    }
}

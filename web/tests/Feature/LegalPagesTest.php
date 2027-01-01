<?php

namespace Tests\Feature;

use Tests\TestCase;

class LegalPagesTest extends TestCase
{
    protected function setUp(): void
    {
        parent::setUp();
        $this->withoutVite();
        config(['services.salima.contact_email' => 'kontak@example.com']);
    }

    public function test_home_links_to_the_legal_pages(): void
    {
        $this->get('/')
            ->assertOk()
            ->assertSee('href="'.route('legal.privacy').'"', false)
            ->assertSee('href="'.route('legal.terms').'"', false);
    }

    public function test_legal_pages_show_the_contact_address(): void
    {
        foreach (['/privasi' => 'Kebijakan Privasi', '/ketentuan' => 'Ketentuan Penggunaan'] as $path => $heading) {
            $this->get($path)
                ->assertOk()
                ->assertSee($heading)
                ->assertSee('mailto:kontak@example.com', false);
        }
    }

    public function test_legal_pages_stay_closed_without_a_contact_address(): void
    {
        config(['services.salima.contact_email' => null]);

        $this->get('/')->assertOk();
        $this->get('/privasi')->assertStatus(503);
        $this->get('/ketentuan')->assertStatus(503);
    }
}

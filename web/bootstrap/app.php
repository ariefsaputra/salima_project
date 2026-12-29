<?php

use Illuminate\Auth\AuthenticationException;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Exceptions\HttpResponseException;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\HttpExceptionInterface;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware): void {
        // API tidak punya halaman login; jawab 401 tanpa redirect.
        $middleware->redirectGuestsTo(fn () => null);
    })
    ->withExceptions(function (Exceptions $exceptions): void {
        $exceptions->shouldRenderJsonWhen(
            fn (Request $request) => $request->is('api/*') || $request->expectsJson(),
        );

        // Semua error API memakai bentuk { success: false, message, errors? }.
        $exceptions->render(function (Throwable $error, Request $request) {
            if (! $request->is('api/*') || $error instanceof HttpResponseException) {
                return null;
            }

            if ($error instanceof ValidationException) {
                return response()->json([
                    'success' => false,
                    'message' => $error->getMessage(),
                    'errors' => $error->errors(),
                ], $error->status);
            }

            if ($error instanceof AuthenticationException) {
                return response()->json([
                    'success' => false,
                    'message' => 'Token tidak ada atau tidak berlaku.',
                ], 401);
            }

            if ($error instanceof HttpExceptionInterface) {
                $status = $error->getStatusCode();

                return response()->json([
                    'success' => false,
                    'message' => match ($status) {
                        404 => 'Data tidak ditemukan.',
                        405 => 'Metode request tidak didukung.',
                        429 => 'Terlalu banyak permintaan. Coba lagi nanti.',
                        503 => 'Layanan sedang dalam pemeliharaan.',
                        default => 'Permintaan tidak dapat diproses.',
                    },
                ], $status, $error->getHeaders());
            }

            // Saat debug, biarkan Laravel menampilkan detail error.
            return config('app.debug') ? null : response()->json([
                'success' => false,
                'message' => 'Terjadi kesalahan pada server.',
            ], 500);
        });
    })->create();

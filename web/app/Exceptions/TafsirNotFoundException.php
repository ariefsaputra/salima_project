<?php

namespace App\Exceptions;

use RuntimeException;

/**
 * Kitab atau tafsir ayat yang diminta tidak ada. Pesannya aman untuk klien.
 */
class TafsirNotFoundException extends RuntimeException {}

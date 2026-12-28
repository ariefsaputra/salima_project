<?php

namespace App\Exceptions;

use RuntimeException;

/**
 * Qari atau audio yang diminta tidak ada. Pesannya aman untuk klien.
 */
class AudioNotFoundException extends RuntimeException {}

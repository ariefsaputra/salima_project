<?php

namespace App\Exceptions;

use RuntimeException;

/**
 * Token login Google palsu, kedaluwarsa, atau ditujukan ke aplikasi lain.
 */
class InvalidGoogleTokenException extends RuntimeException {}

<?php

declare(strict_types=1);

namespace QaSmoke\Negative;

final class BadTypes
{
    public function brokenSum(int $a, int $b): int
    {
        return $a + 'not-an-integer' + $b;
    }
}

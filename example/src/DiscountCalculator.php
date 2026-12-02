<?php

declare(strict_types=1);

namespace QaSmoke;

use InvalidArgumentException;

final class DiscountCalculator
{
    public function applyDiscount(int $amountCents, int $percent): int
    {
        if ($amountCents < 0) {
            throw new InvalidArgumentException('amountCents must be non-negative');
        }
        if ($percent < 0 || $percent > 100) {
            throw new InvalidArgumentException('percent must be between 0 and 100');
        }

        return intdiv($amountCents * (100 - $percent), 100);
    }

    public function formatEuro(int $amountCents): string
    {
        if ($amountCents < 0) {
            throw new InvalidArgumentException('amountCents must be non-negative');
        }
        $units = intdiv($amountCents, 100);
        $cents = $amountCents % 100;

        return sprintf('%d.%02d EUR', $units, $cents);
    }
}

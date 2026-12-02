<?php

declare(strict_types=1);

namespace QaSmoke\Tests;

use InvalidArgumentException;
use PHPUnit\Framework\TestCase;
use QaSmoke\DiscountCalculator;

final class DiscountCalculatorTest extends TestCase
{
    public function testApplyDiscountNominalAndBoundaries(): void
    {
        $calc = new DiscountCalculator();
        self::assertSame(1000, $calc->applyDiscount(1000, 0));
        self::assertSame(850, $calc->applyDiscount(1000, 15));
        self::assertSame(0, $calc->applyDiscount(1000, 100));
        self::assertSame('8.50 EUR', $calc->formatEuro(850));
    }

    public function testApplyDiscountRejectsNegativeAmount(): void
    {
        $calc = new DiscountCalculator();
        $this->expectException(InvalidArgumentException::class);
        $calc->applyDiscount(-1, 10);
    }

    public function testApplyDiscountRejectsOutOfRangePercent(): void
    {
        $calc = new DiscountCalculator();
        $this->expectException(InvalidArgumentException::class);
        $calc->applyDiscount(100, 101);
    }

    public function testFormatEuroRejectsNegativeAmount(): void
    {
        $calc = new DiscountCalculator();
        $this->expectException(InvalidArgumentException::class);
        $calc->formatEuro(-5);
    }
}

<?php

declare(strict_types=1);

namespace QaSmoke\Tests;

use PDO;
use PHPUnit\Framework\TestCase;

final class RuntimeExtensionsTest extends TestCase
{
    public function testAllDeclaredExtensionsAreLoaded(): void
    {
        $required = [
            'bcmath',
            'curl',
            'gd',
            'intl',
            'mbstring',
            'pcntl',
            'pcov',
            'PDO',
            'pdo_pgsql',
            'pgsql',
            'pdo_sqlite',
            'sqlite3',
            'redis',
            'sockets',
            'dom',
            'SimpleXML',
            'xmlreader',
            'xmlwriter',
            'zip',
            'Zend OPcache',
        ];

        foreach ($required as $ext) {
            self::assertTrue(extension_loaded($ext), sprintf('Missing PHP extension: %s', $ext));
        }
    }

    public function testSqlitePdoAndGdRuntimeWorkOffline(): void
    {
        $pdo = new PDO('sqlite::memory:');
        $pdo->exec('CREATE TABLE items (id INTEGER PRIMARY KEY, label TEXT NOT NULL)');
        $stmt = $pdo->prepare('INSERT INTO items (label) VALUES (:label)');
        $stmt->execute([':label' => 'qa-11x']);
        $count = (int) $pdo->query('SELECT COUNT(*) FROM items')->fetchColumn();
        self::assertSame(1, $count);

        $img = imagecreatetruecolor(16, 16);
        self::assertNotFalse($img);
        self::assertSame(16, imagesx($img));
    }

    public function testHardenedPhpIniAndQa11xIniRegression(): void
    {
        self::assertNotSame('1', (string) ini_get('expose_php'));
        self::assertNotSame('1', (string) ini_get('display_errors'));
        self::assertSame('1', (string) ini_get('session.use_strict_mode'));
        self::assertSame('1', (string) ini_get('session.cookie_httponly'));
        self::assertSame('1', (string) ini_get('session.cookie_secure'));
        self::assertSame('1', (string) ini_get('pcov.enabled'));
        self::assertSame('2G', (string) ini_get('memory_limit'));
    }
}

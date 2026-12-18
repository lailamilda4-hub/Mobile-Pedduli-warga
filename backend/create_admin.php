<?php
declare(strict_types=1);

if (PHP_SAPI !== 'cli') {
    http_response_code(404);
    exit;
}

$host = getenv('PEDULIWARGA_DB_HOST') ?: '127.0.0.1';
$port = getenv('PEDULIWARGA_DB_PORT') ?: '3306';
$name = getenv('PEDULIWARGA_DB_NAME') ?: 'peduliwarga';
$user = getenv('PEDULIWARGA_DB_USER') ?: 'root';
$password = getenv('PEDULIWARGA_DB_PASSWORD') ?: '';

try {
    $pdo = new PDO(
        "mysql:host=$host;port=$port;dbname=$name;charset=utf8mb4",
        $user,
        $password,
        [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]
    );
    $fullName = trim((string) readline('Nama admin: '));
    $email = strtolower(trim((string) readline('Email admin: ')));
    $adminPassword = (string) readline('Password admin (min. 8 karakter): ');
    if ($fullName === '' || mb_strlen($fullName) > 120
        || !filter_var($email, FILTER_VALIDATE_EMAIL)
        || strlen($adminPassword) < 8) {
        fwrite(STDERR, "Data tidak valid; akun admin tidak dibuat.\n");
        exit(1);
    }
    $statement = $pdo->prepare(
        'INSERT INTO users (name, email, password_hash, role)
         VALUES (?, ?, ?, "Admin")'
    );
    $statement->execute([$fullName, $email, password_hash($adminPassword, PASSWORD_DEFAULT)]);
    fwrite(STDOUT, "Akun admin berhasil dibuat.\n");
} catch (PDOException $error) {
    fwrite(STDERR, "Akun admin gagal dibuat: " . $error->getMessage() . "\n");
    exit(1);
}

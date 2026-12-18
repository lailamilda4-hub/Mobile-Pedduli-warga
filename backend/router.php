<?php
declare(strict_types=1);

$path = parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH);
$path = is_string($path) ? $path : '/';

if ($path === '/api' || str_starts_with($path, '/api/')) {
    require __DIR__ . '/public/index.php';
    return;
}

$webRoot = realpath(__DIR__ . '/../build/web');
if ($webRoot !== false) {
    $file = realpath(
        $webRoot . DIRECTORY_SEPARATOR
            . ltrim(str_replace('/', DIRECTORY_SEPARATOR, $path), '\\/')
    );
    $webRootPrefix = rtrim($webRoot, '\\/') . DIRECTORY_SEPARATOR;

    if ($file !== false
        && is_file($file)
        && str_starts_with(strtolower($file), strtolower($webRootPrefix))) {
        $contentTypes = [
            'css' => 'text/css; charset=utf-8',
            'html' => 'text/html; charset=utf-8',
            'ico' => 'image/x-icon',
            'jpeg' => 'image/jpeg',
            'jpg' => 'image/jpeg',
            'js' => 'text/javascript; charset=utf-8',
            'json' => 'application/json; charset=utf-8',
            'mjs' => 'text/javascript; charset=utf-8',
            'otf' => 'font/otf',
            'png' => 'image/png',
            'svg' => 'image/svg+xml',
            'ttf' => 'font/ttf',
            'wasm' => 'application/wasm',
            'webp' => 'image/webp',
            'woff' => 'font/woff',
            'woff2' => 'font/woff2',
        ];
        $extension = strtolower(pathinfo($file, PATHINFO_EXTENSION));
        header('Content-Type: ' . ($contentTypes[$extension] ?? 'application/octet-stream'));
        header('Content-Length: ' . (string) filesize($file));
        if (($_SERVER['REQUEST_METHOD'] ?? 'GET') !== 'HEAD') {
            readfile($file);
        }
        return;
    }

    $index = $webRoot . DIRECTORY_SEPARATOR . 'index.html';
    if (is_file($index) && pathinfo($path, PATHINFO_EXTENSION) === '') {
        http_response_code(200);
        header('Content-Type: text/html; charset=utf-8');
        if (($_SERVER['REQUEST_METHOD'] ?? 'GET') !== 'HEAD') {
            header('Content-Length: ' . (string) filesize($index));
            readfile($index);
        }
        return;
    }
}

require __DIR__ . '/public/index.php';

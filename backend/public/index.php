<?php
declare(strict_types=1);

header('Content-Type: application/json; charset=utf-8');
$origin = $_SERVER['HTTP_ORIGIN'] ?? '';
$allowedOrigins = array_filter(array_map(
    'trim',
    explode(',', getenv('PEDULIWARGA_ALLOWED_ORIGINS') ?: 'http://localhost:5000,http://127.0.0.1:5000,http://localhost:8000,http://127.0.0.1:8000')
));
if ($origin !== '') {
    $isLocalOrigin = preg_match(
        '/^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/i',
        $origin
    ) === 1;
    $forwardedOriginMatches = false;
    $remoteAddress = $_SERVER['REMOTE_ADDR'] ?? '';
    if (in_array($remoteAddress, ['127.0.0.1', '::1', '::ffff:127.0.0.1'], true)) {
        $forwardedHosts = array_filter(array_map(
            'trim',
            explode(',', $_SERVER['HTTP_X_FORWARDED_HOST'] ?? $_SERVER['HTTP_HOST'] ?? '')
        ));
        $forwardedProtocols = array_filter(array_map(
            'trim',
            explode(',', $_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '')
        ));

        foreach ($forwardedProtocols as $protocol) {
            if (!in_array(strtolower($protocol), ['http', 'https'], true)) {
                continue;
            }
            foreach ($forwardedHosts as $host) {
                if (strcasecmp($origin, strtolower($protocol) . '://' . $host) === 0) {
                    $forwardedOriginMatches = true;
                    break 2;
                }
            }
        }
    }

    if (!$isLocalOrigin
        && !$forwardedOriginMatches
        && !in_array($origin, $allowedOrigins, true)) {
        pw_respond(403, ['error' => 'Origin tidak diizinkan.']);
    }
    header("Access-Control-Allow-Origin: $origin");
    header('Vary: Origin');
}
header('Access-Control-Allow-Methods: GET, POST, PATCH, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, Authorization');
header('Access-Control-Expose-Headers: Content-Type');

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') {
    http_response_code(204);
    exit;
}

try {
    $method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
    $path = parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH);
    $path = preg_replace('#^/api#', '', is_string($path) ? $path : '/');

    if ($method === 'GET' && $path === '/health') {
        pw_database();
        pw_respond(200, ['data' => ['status' => 'ok', 'database' => 'connected']]);
    }
    $pdo = pw_database();

    if ($method === 'POST' && $path === '/auth/register') {
        $input = pw_request_data();
        $name = pw_required_string($input, 'name', 120);
        $email = strtolower(pw_required_string($input, 'email', 190));
        $phone = pw_optional_string($input, 'phone', 30);
        $password = pw_required_string($input, 'password', 200);
        if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
            pw_respond(422, ['error' => 'Format email tidak valid.']);
        }
        if (strlen($password) < 8) {
            pw_respond(422, ['error' => 'Password minimal 8 karakter.']);
        }
        $statement = $pdo->prepare(
            'INSERT INTO users (name, email, phone, password_hash, role)
             VALUES (?, ?, ?, ?, "Warga")'
        );
        try {
            $statement->execute([$name, $email, $phone, password_hash($password, PASSWORD_DEFAULT)]);
        } catch (PDOException $error) {
            if ($error->getCode() === '23000') {
                pw_respond(409, ['error' => 'Email sudah terdaftar.']);
            }
            throw $error;
        }
        $user = pw_user($pdo, (int) $pdo->lastInsertId());
        pw_respond(201, ['data' => pw_issue_token($pdo, $user)]);
    }

    if ($method === 'POST' && $path === '/auth/login') {
        $input = pw_request_data();
        $email = strtolower(pw_required_string($input, 'email', 190));
        $password = pw_required_string($input, 'password', 200);
        $statement = $pdo->prepare(
            'SELECT id, password_hash, is_active FROM users WHERE email = ?'
        );
        $statement->execute([$email]);
        $record = $statement->fetch();
        if ($record === false || !(bool) $record['is_active']
            || !password_verify($password, $record['password_hash'])) {
            pw_respond(401, ['error' => 'Email atau password tidak benar.']);
        }
        $user = pw_user($pdo, (int) $record['id']);
        pw_respond(200, ['data' => pw_issue_token($pdo, $user)]);
    }

    if ($method === 'POST' && $path === '/auth/logout') {
        $auth = pw_authenticate($pdo);
        $statement = $pdo->prepare('DELETE FROM api_tokens WHERE id = ?');
        $statement->execute([$auth['token_id']]);
        pw_respond(200, ['data' => ['status' => 'ok']]);
    }

    if ($method === 'GET' && $path === '/auth/me') {
        $auth = pw_authenticate($pdo);
        pw_respond(200, ['data' => ['user' => $auth['user']]]);
    }

    if (preg_match('#^/complaints(?:/|$)#', $path)) {
        $auth = pw_authenticate($pdo);
        $user = $auth['user'];
        $isAdmin = $user['role'] === 'Admin';

        if ($method === 'GET' && $path === '/complaints') {
            $sql = 'SELECT c.id, c.reporter_name, c.title, c.category, c.location,
                           c.description, c.status, c.response, c.created_at,
                           c.photo_path, c.completion_photo_path
                    FROM complaints c';
            $params = [];
            if (!$isAdmin) {
                $sql .= ' WHERE c.reporter_id = ?';
                $params[] = $user['id'];
            }
            $sql .= ' ORDER BY c.created_at DESC, c.id DESC';
            $statement = $pdo->prepare($sql);
            $statement->execute($params);
            pw_respond(200, ['data' => pw_attach_history($pdo, $statement->fetchAll())]);
        }

        if ($method === 'POST' && $path === '/complaints') {
            if ($user['role'] !== 'Warga') {
                pw_respond(403, ['error' => 'Hanya akun warga yang dapat membuat pengaduan.']);
            }
            $input = pw_request_data();
            $fields = [
                'title' => 160,
                'category' => 80,
                'location' => 200,
                'description' => 10000,
            ];
            $values = [];
            foreach ($fields as $field => $maxLength) {
                $values[$field] = pw_required_string($input, $field, $maxLength);
            }
            $photo = pw_save_photo($_FILES['photo'] ?? null);
            try {
                $pdo->beginTransaction();
                $insert = $pdo->prepare(
                    'INSERT INTO complaints
                     (reporter_id, reporter_name, title, category, location, description,
                      status, response, photo_path)
                     VALUES (?, ?, ?, ?, ?, ?, "Menunggu", "", ?)'
                );
                $insert->execute([
                    $user['id'], $user['name'], $values['title'], $values['category'],
                    $values['location'], $values['description'], $photo,
                ]);
                $id = (int) $pdo->lastInsertId();
                $history = $pdo->prepare(
                    'INSERT INTO complaint_status_history (complaint_id, status, note, changed_by)
                     VALUES (?, "Menunggu", "Laporan diterima.", ?)'
                );
                $history->execute([$id, $user['id']]);
                $pdo->commit();
            } catch (Throwable $error) {
                if ($pdo->inTransaction()) {
                    $pdo->rollBack();
                }
                if ($photo !== null) {
                    pw_remove_photo($photo);
                }
                throw $error;
            }
            pw_respond(201, ['data' => pw_fetch_complaint($pdo, $id)]);
        }

        if (preg_match('#^/complaints/([1-9]\d*)$#', $path, $matches)
            && $method === 'GET') {
            $complaint = pw_fetch_complaint($pdo, (int) $matches[1]);
            if ($complaint === null) {
                pw_respond(404, ['error' => 'Pengaduan tidak ditemukan.']);
            }
            pw_authorize_complaint($complaint, $user, $isAdmin);
            pw_respond(200, ['data' => $complaint]);
        }

        if (preg_match(
            '#^/complaints/([1-9]\d*)/(photo|completion-photo)$#',
            $path,
            $matches
        )
            && $method === 'GET') {
            $complaint = pw_fetch_complaint($pdo, (int) $matches[1]);
            if ($complaint === null) {
                pw_respond(404, ['error' => 'Pengaduan tidak ditemukan.']);
            }
            pw_authorize_complaint($complaint, $user, $isAdmin);
            $photoColumn = $matches[2] === 'photo'
                ? 'photo_path'
                : 'completion_photo_path';
            $photoQuery = $pdo->prepare(
                "SELECT $photoColumn FROM complaints WHERE id = ?"
            );
            $photoQuery->execute([(int) $matches[1]]);
            $photoPath = $photoQuery->fetchColumn();
            $file = $photoPath === null
                ? false
                : realpath(pw_upload_directory() . DIRECTORY_SEPARATOR . $photoPath);
            $root = realpath(pw_upload_directory());
            if ($file === false || $root === false
                || !str_starts_with($file, $root . DIRECTORY_SEPARATOR)
                || !is_file($file)) {
                pw_respond(404, ['error' => 'Foto bukti tidak ditemukan.']);
            }
            $mime = (new finfo(FILEINFO_MIME_TYPE))->file($file);
            if (!in_array($mime, ['image/jpeg', 'image/png', 'image/webp'], true)) {
                pw_respond(415, ['error' => 'Format foto tidak didukung.']);
            }
            header_remove('Content-Type');
            header("Content-Type: $mime");
            header('Content-Length: ' . filesize($file));
            header('Cache-Control: private, no-store');
            readfile($file);
            exit;
        }

        if (preg_match('#^/complaints/([1-9]\d*)/status$#', $path, $matches)
            && in_array($method, ['PATCH', 'POST'], true)) {
            if (!$isAdmin) {
                pw_respond(403, ['error' => 'Hanya admin yang dapat mengubah status laporan.']);
            }
            $input = $method === 'POST' ? $_POST : pw_request_data();
            $status = $input['status'] ?? null;
            $note = $input['response'] ?? '';
            if (!is_string($status)
                || !in_array($status, ['Menunggu', 'Diproses', 'Selesai'], true)) {
                pw_respond(422, ['error' => 'Status pengaduan tidak valid.']);
            }
            if (!is_string($note) || mb_strlen($note) > 2000) {
                pw_respond(422, ['error' => 'Catatan maksimal 2000 karakter.']);
            }
            $id = (int) $matches[1];
            if (pw_fetch_complaint($pdo, $id) === null) {
                pw_respond(404, ['error' => 'Pengaduan tidak ditemukan.']);
            }
            $completionUpload = $method === 'POST'
                ? ($_FILES['completion_photo'] ?? null)
                : null;
            $hasCompletionUpload = is_array($completionUpload)
                && ($completionUpload['error'] ?? UPLOAD_ERR_NO_FILE) !== UPLOAD_ERR_NO_FILE;
            if ($status !== 'Selesai' && $hasCompletionUpload) {
                pw_respond(422, ['error' => 'Foto bukti hanya dapat disertakan saat status Selesai.']);
            }
            $photoQuery = $pdo->prepare(
                'SELECT completion_photo_path FROM complaints WHERE id = ?'
            );
            $photoQuery->execute([$id]);
            $oldCompletionPhoto = $photoQuery->fetchColumn();
            $newCompletionPhoto = $status === 'Selesai'
                ? pw_save_photo($completionUpload)
                : null;
            $completionPhotoPath = $status === 'Selesai'
                ? ($newCompletionPhoto ?? $oldCompletionPhoto)
                : null;

            try {
                $pdo->beginTransaction();
                $update = $pdo->prepare(
                    'UPDATE complaints
                     SET status = ?, response = ?, completion_photo_path = ?
                     WHERE id = ?'
                );
                $update->execute([$status, trim($note), $completionPhotoPath, $id]);
                $history = $pdo->prepare(
                    'INSERT INTO complaint_status_history (complaint_id, status, note, changed_by)
                     VALUES (?, ?, ?, ?)'
                );
                $history->execute([$id, $status, trim($note), $user['id']]);
                $pdo->commit();
            } catch (Throwable $error) {
                if ($pdo->inTransaction()) {
                    $pdo->rollBack();
                }
                pw_remove_photo($newCompletionPhoto);
                throw $error;
            }
            if ($oldCompletionPhoto !== false
                && ($status !== 'Selesai' || $newCompletionPhoto !== null)) {
                pw_remove_photo($oldCompletionPhoto);
            }
            pw_respond(200, ['data' => pw_fetch_complaint($pdo, $id)]);
        }
        header('Allow: GET, POST, PATCH, OPTIONS');
        pw_respond(405, ['error' => 'Metode atau rute pengaduan tidak didukung.']);
    }

    if ($method === 'GET' && $path === '/admin/users') {
        $user = pw_authenticate($pdo)['user'];
        pw_require_admin($user);
        $rows = $pdo->query(
            'SELECT id, name, email, phone, role, is_active, created_at
             FROM users ORDER BY created_at DESC, id DESC'
        )->fetchAll();
        foreach ($rows as &$row) {
            $row['id'] = (int) $row['id'];
            $row['is_active'] = (bool) $row['is_active'];
        }
        unset($row);
        pw_respond(200, ['data' => $rows]);
    }

    if ($method === 'POST' && $path === '/admin/users') {
        $user = pw_authenticate($pdo)['user'];
        pw_require_admin($user);
        $input = pw_request_data();
        $name = pw_required_string($input, 'name', 120);
        $email = strtolower(pw_required_string($input, 'email', 190));
        $phone = pw_optional_string($input, 'phone', 30);
        $password = pw_required_string($input, 'password', 200);
        $role = $input['role'] ?? null;
        if (!filter_var($email, FILTER_VALIDATE_EMAIL)
            || !in_array($role, ['Warga', 'Admin'], true)
            || strlen($password) < 8) {
            pw_respond(422, ['error' => 'Data akun tidak valid; password minimal 8 karakter dan peran harus Warga atau Admin.']);
        }
        try {
            $statement = $pdo->prepare(
                'INSERT INTO users (name, email, phone, password_hash, role)
                 VALUES (?, ?, ?, ?, ?)'
            );
            $statement->execute([$name, $email, $phone, password_hash($password, PASSWORD_DEFAULT), $role]);
        } catch (PDOException $error) {
            if ($error->getCode() === '23000') {
                pw_respond(409, ['error' => 'Email sudah digunakan.']);
            }
            throw $error;
        }
        $id = (int) $pdo->lastInsertId();
        $statement = $pdo->prepare(
            'SELECT id, name, email, phone, role, is_active, created_at FROM users WHERE id = ?'
        );
        $statement->execute([$id]);
        $created = $statement->fetch();
        $created['id'] = (int) $created['id'];
        $created['is_active'] = (bool) $created['is_active'];
        pw_respond(201, ['data' => $created]);
    }

    if (preg_match('#^/admin/users/([1-9]\d*)$#', $path, $matches)
        && $method === 'PATCH') {
        $user = pw_authenticate($pdo)['user'];
        pw_require_admin($user);
        $id = (int) $matches[1];
        $input = pw_request_data();
        $role = $input['role'] ?? null;
        $isActive = $input['is_active'] ?? null;
        if (!in_array($role, ['Warga', 'Admin'], true) || !is_bool($isActive)) {
            pw_respond(422, ['error' => 'Peran atau status akun tidak valid.']);
        }
        $statement = $pdo->prepare('SELECT role FROM users WHERE id = ?');
        $statement->execute([$id]);
        $target = $statement->fetch();
        if ($target === false) {
            pw_respond(404, ['error' => 'Akun tidak ditemukan.']);
        }
        if ($id === $user['id']) {
            pw_respond(403, ['error' => 'Akun yang sedang digunakan tidak dapat diubah di sini.']);
        }
        if ($target['role'] === 'Admin'
            && ($role !== 'Admin' || !$isActive)) {
            $statement = $pdo->prepare(
                'SELECT COUNT(*) FROM users
                 WHERE role = "Admin" AND is_active = 1 AND id <> ?'
            );
            $statement->execute([$id]);
            if ((int) $statement->fetchColumn() === 0) {
                pw_respond(409, ['error' => 'Tidak dapat menonaktifkan atau menurunkan peran admin terakhir.']);
            }
        }
        $statement = $pdo->prepare(
            'UPDATE users SET role = ?, is_active = ? WHERE id = ?'
        );
        $statement->execute([$role, $isActive ? 1 : 0, $id]);
        if (!$isActive) {
            $statement = $pdo->prepare('DELETE FROM api_tokens WHERE user_id = ?');
            $statement->execute([$id]);
        }
        $statement = $pdo->prepare(
            'SELECT id, name, email, phone, role, is_active, created_at FROM users WHERE id = ?'
        );
        $statement->execute([$id]);
        $updated = $statement->fetch();
        $updated['id'] = (int) $updated['id'];
        $updated['is_active'] = (bool) $updated['is_active'];
        pw_respond(200, ['data' => $updated]);
    }

    pw_respond(404, ['error' => 'Rute API tidak ditemukan.']);
} catch (Throwable $error) {
    if (isset($pdo) && $pdo instanceof PDO && $pdo->inTransaction()) {
        $pdo->rollBack();
    }
    error_log((string) $error);
    pw_respond(
        $error instanceof PDOException ? 503 : 500,
        ['error' => $error instanceof PDOException
            ? 'Database MySQL tidak dapat diakses. Periksa konfigurasi dan layanan MySQL.'
            : 'Terjadi kesalahan pada server.']
    );
}

function pw_database(): PDO
{
    $host = getenv('PEDULIWARGA_DB_HOST') ?: '127.0.0.1';
    $port = getenv('PEDULIWARGA_DB_PORT') ?: '3306';
    $name = getenv('PEDULIWARGA_DB_NAME') ?: 'peduliwarga';
    $user = getenv('PEDULIWARGA_DB_USER') ?: 'root';
    $password = getenv('PEDULIWARGA_DB_PASSWORD') ?: '';
    return new PDO(
        "mysql:host=$host;port=$port;dbname=$name;charset=utf8mb4",
        $user,
        $password,
        [
            PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES => false,
        ]
    );
}

function pw_request_data(): array
{
    if (str_starts_with($_SERVER['CONTENT_TYPE'] ?? '', 'multipart/form-data')) {
        return $_POST;
    }
    $payload = json_decode(file_get_contents('php://input') ?: '', true);
    if (!is_array($payload)) {
        pw_respond(400, ['error' => 'Isi permintaan harus berupa JSON yang valid.']);
    }
    return $payload;
}

function pw_required_string(array $input, string $field, int $maxLength): string
{
    $value = $input[$field] ?? null;
    if (!is_string($value) || trim($value) === '') {
        pw_respond(422, ['error' => "$field wajib diisi."]);
    }
    $value = trim($value);
    if (mb_strlen($value) > $maxLength) {
        pw_respond(422, ['error' => "$field melebihi batas $maxLength karakter."]);
    }
    return $value;
}

function pw_optional_string(array $input, string $field, int $maxLength): ?string
{
    $value = trim((string) ($input[$field] ?? ''));
    if (mb_strlen($value) > $maxLength) {
        pw_respond(422, ['error' => "$field melebihi batas $maxLength karakter."]);
    }
    return $value === '' ? null : $value;
}

function pw_authenticate(PDO $pdo): array
{
    $header = $_SERVER['HTTP_AUTHORIZATION'] ?? '';
    if (!preg_match('/^Bearer ([A-Za-z0-9_-]{40,})$/', $header, $matches)) {
        pw_respond(401, ['error' => 'Silakan masuk terlebih dahulu.']);
    }
    $statement = $pdo->prepare(
        'SELECT t.id AS token_id, u.id, u.name, u.email, u.phone, u.role
         FROM api_tokens t JOIN users u ON u.id = t.user_id
         WHERE t.token_hash = ? AND t.expires_at > CURRENT_TIMESTAMP AND u.is_active = 1'
    );
    $statement->execute([hash('sha256', $matches[1])]);
    $record = $statement->fetch();
    if ($record === false) {
        pw_respond(401, ['error' => 'Sesi tidak valid atau telah kedaluwarsa. Silakan masuk kembali.']);
    }
    $tokenId = (int) $record['token_id'];
    unset($record['token_id']);
    foreach (['id'] as $field) {
        $record[$field] = (int) $record[$field];
    }
    return ['token_id' => $tokenId, 'user' => $record];
}

function pw_issue_token(PDO $pdo, array $user): array
{
    $token = rtrim(strtr(base64_encode(random_bytes(48)), '+/', '-_'), '=');
    $statement = $pdo->prepare(
        'INSERT INTO api_tokens (user_id, token_hash, expires_at)
         VALUES (?, ?, DATE_ADD(CURRENT_TIMESTAMP, INTERVAL 30 DAY))'
    );
    $statement->execute([$user['id'], hash('sha256', $token)]);
    return ['token' => $token, 'user' => $user];
}

function pw_user(PDO $pdo, int $id): array
{
    $statement = $pdo->prepare(
        'SELECT id, name, email, phone, role FROM users WHERE id = ? AND is_active = 1'
    );
    $statement->execute([$id]);
    $user = $statement->fetch();
    if ($user === false) {
        pw_respond(404, ['error' => 'Akun tidak ditemukan.']);
    }
    $user['id'] = (int) $user['id'];
    return $user;
}

function pw_require_admin(array $user): void
{
    if ($user['role'] !== 'Admin') {
        pw_respond(403, ['error' => 'Akses hanya untuk admin.']);
    }
}

function pw_upload_directory(): string
{
    $directory = getenv('PEDULIWARGA_UPLOAD_DIR') ?: dirname(__DIR__) . DIRECTORY_SEPARATOR . 'storage' . DIRECTORY_SEPARATOR . 'complaints';
    if (!is_dir($directory) && !mkdir($directory, 0700, true) && !is_dir($directory)) {
        throw new RuntimeException('Direktori penyimpanan foto tidak dapat dibuat.');
    }
    return $directory;
}

function pw_save_photo(mixed $upload): ?string
{
    if ($upload === null || ($upload['error'] ?? UPLOAD_ERR_NO_FILE) === UPLOAD_ERR_NO_FILE) {
        return null;
    }
    if (!is_array($upload) || ($upload['error'] ?? UPLOAD_ERR_NO_FILE) !== UPLOAD_ERR_OK) {
        pw_respond(422, ['error' => 'Foto gagal diunggah.']);
    }
    if (($upload['size'] ?? 0) > 5 * 1024 * 1024) {
        pw_respond(422, ['error' => 'Ukuran foto maksimal 5 MB.']);
    }
    $mime = (new finfo(FILEINFO_MIME_TYPE))->file($upload['tmp_name']);
    $extensions = ['image/jpeg' => 'jpg', 'image/png' => 'png', 'image/webp' => 'webp'];
    if (!isset($extensions[$mime])) {
        pw_respond(422, ['error' => 'Foto harus berformat JPG, PNG, atau WEBP.']);
    }
    $name = bin2hex(random_bytes(24)) . '.' . $extensions[$mime];
    if (!move_uploaded_file($upload['tmp_name'], pw_upload_directory() . DIRECTORY_SEPARATOR . $name)) {
        throw new RuntimeException('Foto tidak dapat disimpan di server.');
    }
    return $name;
}

function pw_remove_photo(?string $photoPath): void
{
    if ($photoPath === null || $photoPath === '') {
        return;
    }

    $directory = pw_upload_directory();
    $root = realpath($directory);
    $file = realpath($directory . DIRECTORY_SEPARATOR . $photoPath);
    if ($file === false || $root === false
        || !str_starts_with($file, rtrim($root, '\\/') . DIRECTORY_SEPARATOR)
        || !is_file($file)) {
        return;
    }
    if (!unlink($file)) {
        error_log("Unable to remove uploaded photo: $file");
    }
}

function pw_authorize_complaint(array $complaint, array $user, bool $isAdmin): void
{
    if (!$isAdmin && (int) $complaint['reporter_id'] !== $user['id']) {
        pw_respond(404, ['error' => 'Pengaduan tidak ditemukan.']);
    }
}

function pw_attach_history(PDO $pdo, array $rows): array
{
    if ($rows === []) {
        return [];
    }
    $ids = array_map(static fn(array $row): int => (int) $row['id'], $rows);
    $placeholders = implode(',', array_fill(0, count($ids), '?'));
    $statement = $pdo->prepare(
        "SELECT complaint_id, status, note, created_at
         FROM complaint_status_history
         WHERE complaint_id IN ($placeholders)
         ORDER BY created_at ASC, id ASC"
    );
    $statement->execute($ids);
    $histories = [];
    foreach ($statement->fetchAll() as $item) {
        $histories[(int) $item['complaint_id']][] = [
            'status' => $item['status'],
            'note' => $item['note'],
            'created_at' => $item['created_at'],
        ];
    }
    foreach ($rows as &$row) {
        $row['id'] = (int) $row['id'];
        $row['reporter_id'] = isset($row['reporter_id']) ? (int) $row['reporter_id'] : null;
        $row['has_photo'] = $row['photo_path'] !== null;
        $row['has_completion_photo'] = $row['completion_photo_path'] !== null;
        unset($row['photo_path'], $row['completion_photo_path']);
        $row['history'] = $histories[$row['id']] ?? [];
    }
    unset($row);
    return $rows;
}

function pw_fetch_complaint(PDO $pdo, int $id): ?array
{
    $statement = $pdo->prepare(
        'SELECT id, reporter_id, reporter_name, title, category, location, description,
                status, response, created_at, photo_path, completion_photo_path
         FROM complaints WHERE id = ?'
    );
    $statement->execute([$id]);
    $row = $statement->fetch();
    if ($row === false) {
        return null;
    }
    return pw_attach_history($pdo, [$row])[0];
}

function pw_respond(int $status, array $payload): never
{
    http_response_code($status);
    echo json_encode($payload, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

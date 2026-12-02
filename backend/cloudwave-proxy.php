<?php
/**
 * DFISH LIVE - CloudWave API proxy
 *
 * Deploy this file on an HTTPS PHP 8.1+ host. Configure the environment
 * variable CLOUDWAVE_API_KEY on the server. Never put that key in Flutter,
 * GitHub's Dart defines, JavaScript, or a public repository.
 *
 * Supported query actions:
 *   ?action=catalog&type=movie|series&page=1&limit=24
 *   ?action=search&q=title
 *   ?action=movie&id=123
 *   ?action=series&id=123
 *   ?action=episode&id=123&season=1&episode=2
 */
declare(strict_types=1);

header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store');

function respond(int $status, array $body): never
{
    http_response_code($status);
    echo json_encode($body, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function valid_id(string $value): bool
{
    return $value !== '' && strlen($value) <= 80 && preg_match('/^[A-Za-z0-9_-]+$/', $value) === 1;
}

function utf8_length(string $value): int
{
    if (function_exists('mb_strlen')) return mb_strlen($value, 'UTF-8');
    $count = preg_match_all('/./us', $value, $matches);
    return $count === false ? strlen($value) : $count;
}

function rate_limit(): void
{
    $identity = (string)($_SERVER['REMOTE_ADDR'] ?? 'unknown');
    $file = rtrim(sys_get_temp_dir(), DIRECTORY_SEPARATOR) . DIRECTORY_SEPARATOR . 'dfish-cw-rate-' . hash('sha256', $identity) . '.json';
    $handle = @fopen($file, 'c+');
    if ($handle === false) {
        // Fail closed if the host cannot safely maintain the limiter.
        respond(503, ['error' => 'rate_limiter_unavailable', 'message' => 'تعذر التحقق من حد الطلبات.']);
    }

    flock($handle, LOCK_EX);
    $raw = stream_get_contents($handle);
    $timestamps = json_decode($raw ?: '[]', true);
    if (!is_array($timestamps)) $timestamps = [];
    $now = time();
    $timestamps = array_values(array_filter($timestamps, static fn($time) => is_int($time) && $time > $now - 60));
    if (count($timestamps) >= 60) {
        flock($handle, LOCK_UN);
        fclose($handle);
        respond(429, ['error' => 'proxy_rate_limited', 'message' => 'تم تجاوز حد الطلبات المؤقت. حاول بعد دقيقة.']);
    }
    $timestamps[] = $now;
    rewind($handle);
    ftruncate($handle, 0);
    fwrite($handle, json_encode($timestamps));
    fflush($handle);
    flock($handle, LOCK_UN);
    fclose($handle);
}

if (($_SERVER['REQUEST_METHOD'] ?? 'GET') !== 'GET') {
    header('Allow: GET');
    respond(405, ['error' => 'method_not_allowed', 'message' => 'يسمح بطلبات GET فقط.']);
}

$apiKey = trim((string)getenv('CLOUDWAVE_API_KEY'));
if ($apiKey === '') {
    respond(503, ['error' => 'server_not_configured', 'message' => 'لم يتم إعداد مفتاح CloudWave على الخادم.']);
}
if (!function_exists('curl_init')) {
    respond(503, ['error' => 'curl_unavailable', 'message' => 'إضافة PHP cURL غير متاحة على الخادم.']);
}

$action = (string)($_GET['action'] ?? '');
$query = [];
$cacheSeconds = 0;

switch ($action) {
    case 'catalog':
        $type = (string)($_GET['type'] ?? '');
        if (!in_array($type, ['movie', 'series'], true)) {
            respond(400, ['error' => 'invalid_type', 'message' => 'type يجب أن يكون movie أو series.']);
        }
        $page = filter_var($_GET['page'] ?? 1, FILTER_VALIDATE_INT);
        $limit = filter_var($_GET['limit'] ?? 24, FILTER_VALIDATE_INT);
        if ($page === false || $page < 1 || $page > 100000 || $limit === false || $limit < 1 || $limit > 60) {
            respond(400, ['error' => 'invalid_pagination', 'message' => 'بيانات الصفحة أو العدد غير صالحة.']);
        }
        $query = ['type' => $type, 'page' => $page, 'limit' => $limit];
        $path = '/catalog';
        $cacheSeconds = 300;
        break;

    case 'search':
        $term = trim((string)($_GET['q'] ?? ''));
        $termLength = utf8_length($term);
        if ($termLength < 2 || $termLength > 100) {
            respond(400, ['error' => 'invalid_query', 'message' => 'اكتب عبارة بحث بين حرفين و100 حرف.']);
        }
        $query = ['q' => $term];
        $path = '/search';
        $cacheSeconds = 45;
        break;

    case 'movie':
    case 'series':
        $id = (string)($_GET['id'] ?? '');
        if (!valid_id($id)) respond(400, ['error' => 'invalid_id', 'message' => 'معرّف العنوان غير صالح.']);
        $path = '/' . $action . '/' . rawurlencode($id);
        break;

    case 'episode':
        $id = (string)($_GET['id'] ?? '');
        $season = filter_var($_GET['season'] ?? null, FILTER_VALIDATE_INT);
        $episode = filter_var($_GET['episode'] ?? null, FILTER_VALIDATE_INT);
        if (!valid_id($id) || $season === false || $season < 0 || $season > 100 || $episode === false || $episode < 1 || $episode > 500) {
            respond(400, ['error' => 'invalid_episode', 'message' => 'بيانات المسلسل أو الموسم أو الحلقة غير صالحة.']);
        }
        $path = '/series/' . rawurlencode($id) . '/' . $season . '/' . $episode;
        break;

    default:
        respond(400, ['error' => 'unsupported_action', 'message' => 'الإجراء المطلوب غير مدعوم.']);
}

rate_limit();

$cacheFile = '';
if ($cacheSeconds > 0) {
    $cacheKey = hash('sha256', $path . '?' . http_build_query($query));
    $cacheFile = rtrim(sys_get_temp_dir(), DIRECTORY_SEPARATOR) . DIRECTORY_SEPARATOR . 'dfish-cw-cache-' . $cacheKey . '.json';
    if (is_file($cacheFile) && (time() - (int)filemtime($cacheFile)) < $cacheSeconds) {
        header('X-DFISH-Cache: HIT');
        readfile($cacheFile);
        exit;
    }
}

$target = 'https://media.cloudwavee.org/v1' . $path;
if ($query !== []) $target .= '?' . http_build_query($query);

$upstreamHeaders = [];
$curl = curl_init($target);
curl_setopt_array($curl, [
    CURLOPT_RETURNTRANSFER => true,
    CURLOPT_HEADER => false,
    CURLOPT_CONNECTTIMEOUT => 8,
    CURLOPT_TIMEOUT => 25,
    CURLOPT_FOLLOWLOCATION => false,
    CURLOPT_SSL_VERIFYPEER => true,
    CURLOPT_SSL_VERIFYHOST => 2,
    CURLOPT_HTTPHEADER => [
        'Accept: application/json',
        'Authorization: Bearer ' . $apiKey,
        'User-Agent: DFISH-LIVE-Cinema-Proxy/1.0',
    ],
    CURLOPT_HEADERFUNCTION => static function ($handle, string $line) use (&$upstreamHeaders): int {
        $length = strlen($line);
        $parts = explode(':', $line, 2);
        if (count($parts) === 2) {
            $name = strtolower(trim($parts[0]));
            if (in_array($name, ['x-quota-used', 'x-quota-limit'], true)) {
                $upstreamHeaders[$name] = trim($parts[1]);
            }
        }
        return $length;
    },
]);
$body = curl_exec($curl);
$status = (int)curl_getinfo($curl, CURLINFO_HTTP_CODE);
$contentType = (string)curl_getinfo($curl, CURLINFO_CONTENT_TYPE);
curl_close($curl);

if ($body === false) {
    respond(502, ['error' => 'upstream_connection_failed', 'message' => 'تعذر الاتصال بمصدر مكتبة السينما.']);
}
$decoded = json_decode((string)$body, true);
if (!is_array($decoded)) {
    respond(502, ['error' => 'invalid_upstream_response', 'message' => 'أعاد مصدر المكتبة استجابة غير متوقعة.']);
}

http_response_code($status > 0 ? $status : 502);
if ($contentType !== '') header('X-Upstream-Content-Type: ' . preg_replace('/[^A-Za-z0-9\/;=+ ._-]/', '', $contentType));
header('X-DFISH-Cache: MISS');
foreach (['x-quota-used' => 'X-Quota-Used', 'x-quota-limit' => 'X-Quota-Limit'] as $source => $destination) {
    if (isset($upstreamHeaders[$source]) && preg_match('/^[0-9]+$/', $upstreamHeaders[$source])) {
        header($destination . ': ' . $upstreamHeaders[$source]);
    }
}

// Only quota counters are forwarded; authorization and unrelated upstream headers are not.
if ($status >= 200 && $status < 300 && $cacheFile !== '') {
    @file_put_contents($cacheFile, (string)$body, LOCK_EX);
}

echo (string)$body;

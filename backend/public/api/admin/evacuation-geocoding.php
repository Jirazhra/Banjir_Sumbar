<?php
declare(strict_types=1);

require dirname(__DIR__, 2) . '/_response.php';
require dirname(__DIR__, 3) . '/src/admin_auth.php';
require dirname(__DIR__, 3) . '/src/evacuation_geocoding_api.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') {
    header('Allow: POST, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode POST.']);
}
require_admin();
$payload = json_decode((string) file_get_contents('php://input'), true);
if (!is_array($payload)) json_response(400, ['success' => false, 'message' => 'Payload JSON tidak valid.']);
$operation = $payload['operation'] ?? null;
if (!is_string($operation)) json_response(422, ['success' => false, 'message' => 'Jenis pencarian lokasi tidak valid.']);
try {
    $result = evacuation_geocoding_lookup($operation, $payload);
    json_response(200, ['success' => true] + $result);
} catch (InvalidArgumentException $error) {
    json_response(422, ['success' => false, 'message' => $error->getMessage()]);
} catch (EvacuationGeocodingException $error) {
    error_log(sprintf(
        'Admin geocoding failure: reason=%s upstream_http=%s curl_errno=%s',
        $error->reason,
        $error->upstreamStatus === null ? '-' : (string) $error->upstreamStatus,
        $error->curlErrno === null ? '-' : (string) $error->curlErrno,
    ));
    json_response($error->responseStatus(), [
        'success' => false,
        'code' => $error->reason,
        'message' => $error->getMessage(),
    ]);
} catch (Throwable $error) {
    error_log('Admin geocoding failure: reason=internal_error type=' . get_class($error));
    json_response(502, [
        'success' => false,
        'code' => 'internal_error',
        'message' => 'Pencarian alamat gagal. Pin tetap dapat dipilih di peta dan alamat dapat diisi manual.',
    ]);
}

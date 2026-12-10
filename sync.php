<?php
/* SchulApp JPW – Schulserver
 *
 * 1) Klassen-Feed: Lehrkräfte senden ihre freigegebenen Hausaufgaben und Proben (POST, mit Schulschlüssel),
 *    die Schüler-App liest den Feed ihrer Klasse (GET ?k=9a). Keine Schülernamen, keine Konten.
 * 2) Schulmanager-Kalender: GET ?ics=<Abo-Link> reicht den persönlichen Kalender an die Lehrer-App durch (nur schulmanager-online.de).
 * 3) Konten (?acc=…): Anmeldung mit der dienstlichen ByCS-E-Mail (6-stelliger Code oder Link per E-Mail) und
 *    Ablage des Tresors der Lehrkraft. Der Tresor ist bereits auf dem Gerät mit dem Passwort der App-Sperre
 *    verschlüsselt (AES-GCM-256, PBKDF2) – der Server speichert nur diesen unlesbaren Inhalt und kann ihn nicht entschlüsseln.
 *
 * Ablage: Ordner data/ neben dieser Datei (wird automatisch angelegt und gegen Abruf gesperrt).
 * Einstellungen in config.php (nicht im öffentlichen Repository):
 *   $SCHLUESSEL    = 'mindestens-12-Zeichen';            // Schulschlüssel für den Klassen-Feed
 *   $APP_URL       = 'https://…/schulapp/index.html';    // Adresse der Lehrer-App (für den Anmeldelink)
 *   $MAIL_DOMAINS  = ['…'];                              // erlaubte Domain(s) der dienstlichen ByCS-E-Mail
 *   $MAIL_ABSENDER = 'SchulApp JPW <noreply@…>';         // Absender der Anmelde-E-Mails
 * PHP-Einstellungen: post_max_size und upload_max_filesize mindestens 40M (Tresore mit Fotos können groß werden).
 */
$SCHLUESSEL = '';
$APP_URL = '';
$MAIL_DOMAINS = [];
$MAIL_ABSENDER = '';
if (is_file(__DIR__ . '/config.php')) require __DIR__ . '/config.php';
if (strpos($SCHLUESSEL, 'HIER-') === 0 || strlen($SCHLUESSEL) < 12) $SCHLUESSEL = '';
$MAIL_DOMAINS = array_values(array_filter(array_map(fn($d) => strtolower(trim((string)$d)), (array)$MAIL_DOMAINS)));

header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store');
header('X-Content-Type-Options: nosniff');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, X-Schulschluessel, X-Sitzung');
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') { http_response_code(204); exit; }

function antwort($code, $daten) { http_response_code($code); echo json_encode($daten, JSON_UNESCAPED_UNICODE); exit; }
function klasse_ok($k) { return is_string($k) && preg_match('/^[0-9]{1,2}[a-zA-Z]{0,3}$/', $k); }
function datum_ok($d) { return is_string($d) && preg_match('/^\d{4}-\d{2}-\d{2}$/', $d); }
function txt($s, $max) { $s = is_scalar($s) ? trim((string)$s) : ''; $s = preg_replace('/[\x00-\x1F\x7F]/u', ' ', $s); return mb_substr($s, 0, $max); }
function json_lesen($f) { if (!is_file($f)) return null; $j = json_decode(@file_get_contents($f), true); return is_array($j) ? $j : null; }
function json_schreiben($f, $d) { return file_put_contents($f, json_encode($d, JSON_UNESCAPED_UNICODE), LOCK_EX) !== false; }

$DATA = __DIR__ . '/data';
if (!is_dir($DATA)) { @mkdir($DATA, 0750, true); }
if (!is_file($DATA . '/.htaccess')) { @file_put_contents($DATA . '/.htaccess', "Require all denied\nDeny from all\n"); }
if (!is_file($DATA . '/index.html')) { @file_put_contents($DATA . '/index.html', ''); }

$heute = date('Y-m-d');

/* ===================== Konten und Tresore ===================== */
if (isset($_GET['acc'])) konto((string)$_GET['acc']);

function konto($act) {
  global $DATA, $APP_URL, $MAIL_DOMAINS, $MAIL_ABSENDER;
  $K = $DATA . '/_konten';
  foreach (['', '/codes', '/sitzungen', '/tresore'] as $u) if (!is_dir($K . $u)) @mkdir($K . $u, 0750, true);
  $jetzt = time();
  $in = [];
  if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $roh = file_get_contents('php://input', false, null, 0, 40000000);
    $in = json_decode($roh ?: '{}', true);
    if (!is_array($in)) antwort(400, ['fehler' => 'Ungültige Anfrage.']);
  }

  /* --- Code anfordern: E-Mail mit 6-stelligem Code und Anmeldelink --- */
  if ($act === 'login') {
    if ($_SERVER['REQUEST_METHOD'] !== 'POST') antwort(405, ['fehler' => 'Methode nicht erlaubt']);
    $mail = strtolower(trim((string)($in['mail'] ?? '')));
    if (!filter_var($mail, FILTER_VALIDATE_EMAIL)) antwort(400, ['fehler' => 'Bitte eine gültige E-Mail-Adresse eingeben.']);
    if (!$MAIL_DOMAINS) antwort(500, ['fehler' => 'Auf dem Server ist noch keine erlaubte E-Mail-Domain eingetragen (config.php).']);
    if (!in_array(substr(strrchr($mail, '@'), 1), $MAIL_DOMAINS, true)) antwort(403, ['fehler' => 'Anmeldung nur mit der dienstlichen ByCS-E-Mail-Adresse möglich.']);
    if ($APP_URL === '') antwort(500, ['fehler' => 'Auf dem Server ist die Adresse der App noch nicht eingetragen (config.php).']);
    $id = hash('sha256', $mail); $f = "$K/codes/$id.json";
    $alt = json_lesen($f) ?: [];
    $log = array_values(array_filter($alt['log'] ?? [], fn($t) => $t > $jetzt - 3600));
    if ($log && end($log) > $jetzt - 60) antwort(429, ['fehler' => 'Bitte eine Minute warten, bevor ein neuer Code angefordert wird.']);
    if (count($log) >= 10) antwort(429, ['fehler' => 'Zu viele Anfragen. Bitte in einer Stunde erneut versuchen.']);
    $code = (string)random_int(100000, 999999);
    $tok = bin2hex(random_bytes(24));
    $log[] = $jetzt;
    json_schreiben($f, ['code' => password_hash($code, PASSWORD_DEFAULT), 'tok' => hash('sha256', $tok), 'exp' => $jetzt + 900, 'versuche' => 0, 'log' => $log]);
    $link = $APP_URL . '#login=' . rawurlencode($mail) . '.' . $tok;
    $text = "Hallo,\r\n\r\ndein Anmeldecode für die SchulApp JPW lautet:\r\n\r\n    $code\r\n\r\n"
      . "Gib ihn in der SchulApp ein. Er gilt 15 Minuten.\r\n\r\n"
      . "Am Computer kannst du dich auch direkt über diesen Link anmelden:\r\n$link\r\n\r\n"
      . "Wenn du keine Anmeldung angefordert hast, kannst du diese E-Mail ignorieren.\r\n";
    $absender = $MAIL_ABSENDER ?: ('SchulApp JPW <noreply@' . preg_replace('/[^a-z0-9.-]/i', '', $_SERVER['SERVER_NAME'] ?? 'localhost') . '>');
    $kopf = "From: $absender\r\nMIME-Version: 1.0\r\nContent-Type: text/plain; charset=UTF-8\r\nContent-Transfer-Encoding: 8bit\r\n";
    if (!@mail($mail, '=?UTF-8?B?' . base64_encode('Dein Anmeldecode für die SchulApp JPW') . '?=', $text, $kopf))
      antwort(500, ['fehler' => 'Die E-Mail konnte nicht verschickt werden. Bitte die Systembetreuung informieren.']);
    antwort(200, ['ok' => true]);
  }

  /* --- Code oder Link prüfen, Sitzung anlegen --- */
  if ($act === 'verify') {
    if ($_SERVER['REQUEST_METHOD'] !== 'POST') antwort(405, ['fehler' => 'Methode nicht erlaubt']);
    $mail = strtolower(trim((string)($in['mail'] ?? '')));
    $id = hash('sha256', $mail); $f = "$K/codes/$id.json";
    $c = json_lesen($f);
    if (!$c || ($c['exp'] ?? 0) < $jetzt) antwort(400, ['fehler' => 'Der Code ist abgelaufen. Bitte einen neuen anfordern.']);
    $ok = false;
    if (!empty($in['token'])) $ok = hash_equals((string)$c['tok'], hash('sha256', (string)$in['token']));
    elseif (!empty($in['code'])) $ok = password_verify(preg_replace('/\D/', '', (string)$in['code']), (string)$c['code']);
    if (!$ok) {
      $c['versuche'] = ($c['versuche'] ?? 0) + 1;
      if ($c['versuche'] >= 5) $c['exp'] = 0;
      json_schreiben($f, $c);
      antwort(403, ['fehler' => $c['versuche'] >= 5 ? 'Zu viele Fehlversuche. Bitte einen neuen Code anfordern.' : 'Der Code stimmt nicht.']);
    }
    $c['exp'] = 0; $c['code'] = ''; $c['tok'] = ''; json_schreiben($f, $c);   // Code nur einmal gültig, Drossel-Protokoll bleibt
    $s = bin2hex(random_bytes(32));
    json_schreiben("$K/sitzungen/" . hash('sha256', $s) . '.json', ['id' => $id, 'mail' => $mail, 'exp' => $jetzt + 180 * 86400]);
    $m = tresor_meta("$K/tresore/$id");
    antwort(200, ['sess' => $s, 'mail' => $mail, 'rev' => $m['rev'], 'updated' => $m['at'], 'hasVault' => $m['rev'] > 0]);
  }

  /* --- ab hier nur mit gültiger Sitzung --- */
  $s = (string)($_SERVER['HTTP_X_SITZUNG'] ?? '');
  $sf = "$K/sitzungen/" . hash('sha256', $s) . '.json';
  $se = $s !== '' ? json_lesen($sf) : null;
  if (!$se || ($se['exp'] ?? 0) < $jetzt) { if ($se) @unlink($sf); antwort(401, ['fehler' => 'Die Anmeldung ist abgelaufen. Bitte neu anmelden.']); }
  $T = "$K/tresore/" . $se['id'];
  if (!is_dir($T)) @mkdir($T, 0750, true);

  if ($act === 'meta') { $m = tresor_meta($T); antwort(200, ['rev' => $m['rev'], 'updated' => $m['at']]); }

  if ($act === 'vault') { $m = tresor_meta($T); antwort(200, ['rev' => $m['rev'], 'updated' => $m['at'], 'vault' => json_lesen("$T/tresor.json")]); }

  if ($act === 'save') {
    if ($_SERVER['REQUEST_METHOD'] !== 'POST') antwort(405, ['fehler' => 'Methode nicht erlaubt']);
    $v = $in['vault'] ?? null;
    $b64 = fn($x) => is_string($x) && $x !== '' && preg_match('/^[A-Za-z0-9+\/=]+$/', $x);
    if (!is_array($v) || !$b64($v['ct'] ?? null) || !$b64($v['iv'] ?? null) || !$b64($v['salt'] ?? null))
      antwort(400, ['fehler' => 'Es werden nur verschlüsselte Tresore angenommen.']);
    $tresor = ['v' => (int)($v['v'] ?? 1), 'alg' => txt($v['alg'] ?? '', 40), 'kdf' => txt($v['kdf'] ?? '', 40),
      'iter' => (int)($v['iter'] ?? 0), 'salt' => $v['salt'], 'iv' => $v['iv'], 'ct' => $v['ct']];
    $fp = fopen("$T/.sperre", 'c'); flock($fp, LOCK_EX);
    $m = tresor_meta($T);
    if ((int)($in['baseRev'] ?? -1) !== $m['rev']) { flock($fp, LOCK_UN); fclose($fp); antwort(409, ['fehler' => 'Auf dem Server liegt ein neuerer Stand.', 'rev' => $m['rev'], 'updated' => $m['at']]); }
    $neu = ['rev' => $m['rev'] + 1, 'at' => gmdate('Y-m-d\TH:i:s\Z')];
    if (!json_schreiben("$T/tresor.json.neu", $tresor) || !rename("$T/tresor.json.neu", "$T/tresor.json")) { flock($fp, LOCK_UN); fclose($fp); antwort(500, ['fehler' => 'Speichern auf dem Server fehlgeschlagen.']); }
    json_schreiben("$T/meta.json", $neu);
    flock($fp, LOCK_UN); fclose($fp);
    antwort(200, ['rev' => $neu['rev'], 'updated' => $neu['at']]);
  }

  if ($act === 'logout') { @unlink($sf); antwort(200, ['ok' => true]); }

  antwort(400, ['fehler' => 'Unbekannte Aktion']);
}
function tresor_meta($T) { $m = json_lesen("$T/meta.json"); return ['rev' => (int)($m['rev'] ?? 0), 'at' => $m['at'] ?? null]; }

/* ===================== Klassen-Feed und Kalender ===================== */
if ($_SERVER['REQUEST_METHOD'] === 'GET') {
  if (isset($_GET['ping'])) {
    $key = $_SERVER['HTTP_X_SCHULSCHLUESSEL'] ?? '';
    if ($SCHLUESSEL === '' ) antwort(500, ['ok' => false, 'fehler' => 'Auf dem Server ist noch kein Schulschlüssel eingetragen (config.php, mindestens 12 Zeichen).']);
    if (!hash_equals($SCHLUESSEL, $key)) antwort(403, ['ok' => false, 'fehler' => 'Schulschlüssel falsch.']);
    antwort(200, ['ok' => true]);
  }
  /* Schulmanager-Kalender (Abo-Link) für die Lehrer-App durchreichen – nur schulmanager-online.de */
  if (isset($_GET['ics'])) {
    if ($SCHLUESSEL !== '' && !hash_equals($SCHLUESSEL, $_SERVER['HTTP_X_SCHULSCHLUESSEL'] ?? '')) antwort(403, ['fehler' => 'Schulschlüssel falsch.']);
    $u = preg_replace('#^webcal://#i', 'https://', trim((string)$_GET['ics']));
    $p = parse_url($u);
    if (($p['scheme'] ?? '') !== 'https' || !preg_match('/(^|\.)schulmanager-online\.de$/i', $p['host'] ?? ''))
      antwort(400, ['fehler' => 'Nur Kalender-Links von schulmanager-online.de sind erlaubt.']);
    $t = false;
    if (function_exists('curl_init')) {
      $c = curl_init($u);
      curl_setopt_array($c, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 12, CURLOPT_FOLLOWLOCATION => false,
        CURLOPT_PROTOCOLS => CURLPROTO_HTTPS, CURLOPT_USERAGENT => 'SchulApp-JPW', CURLOPT_MAXFILESIZE => 3000000]);
      $t = curl_exec($c); if (curl_getinfo($c, CURLINFO_HTTP_CODE) !== 200) $t = false; curl_close($c);
    } else {
      $ctx = stream_context_create(['http' => ['timeout' => 12, 'follow_location' => 0, 'header' => "User-Agent: SchulApp-JPW\r\n"]]);
      $t = @file_get_contents($u, false, $ctx, 0, 3000000);
    }
    if ($t === false || strpos($t, 'BEGIN:VCALENDAR') === false)
      antwort(502, ['fehler' => 'Der Schulmanager-Kalender konnte nicht geladen werden. Bitte den Abo-Link prüfen.']);
    header('Content-Type: text/calendar; charset=utf-8');
    echo $t; exit;
  }
  $k = $_GET['k'] ?? '';
  if (!klasse_ok($k)) antwort(400, ['fehler' => 'Klasse fehlt']);
  /* Klassencode aus dem QR-Code der Klassenlehrkraft: HMAC-SHA256(Schulschlüssel, "klasse:<k>"), erste 16 Hex-Zeichen */
  if ($SCHLUESSEL !== '') {
    $soll = substr(hash_hmac('sha256', 'klasse:' . $k, $SCHLUESSEL), 0, 16);
    if (!hash_equals($soll, (string)($_GET['c'] ?? ''))) antwort(403, ['fehler' => 'Klassencode fehlt oder falsch. Bitte den QR-Code der Klassenlehrkraft scannen.']);
  }
  $ha = []; $pr = []; $stand = 0;
  foreach (glob($DATA . '/' . $k . '/*.json') ?: [] as $f) {
    $j = json_decode(@file_get_contents($f), true); if (!is_array($j)) continue;
    $t = basename($f, '.json'); $stand = max($stand, filemtime($f));
    foreach ($j['hausaufgaben'] ?? [] as $h) if (($h['faellig'] ?? '') >= $heute) { $h['id'] = $t . '-' . $h['id']; $ha[] = $h; }
    foreach ($j['proben'] ?? [] as $p) if (($p['datum'] ?? '') >= $heute) { $p['id'] = $t . '-' . $p['id']; $pr[] = $p; }
  }
  usort($ha, fn($a, $b) => strcmp($a['faellig'], $b['faellig']));
  usort($pr, fn($a, $b) => strcmp($a['datum'], $b['datum']));
  antwort(200, ['typ' => 'SchulApp-JPW-Klassenfeed', 'version' => 1, 'klasse' => $k,
    'stand' => gmdate('Y-m-d\TH:i:s\Z', $stand ?: time()), 'hausaufgaben' => $ha, 'proben' => $pr]);
}

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
  if ($SCHLUESSEL === '') antwort(500, ['fehler' => 'Auf dem Server ist noch kein Schulschlüssel eingetragen (config.php, mindestens 12 Zeichen).']);
  if (!hash_equals($SCHLUESSEL, $_SERVER['HTTP_X_SCHULSCHLUESSEL'] ?? '')) antwort(403, ['fehler' => 'Schulschlüssel falsch.']);
  $roh = file_get_contents('php://input', false, null, 0, 400000);
  $in = json_decode($roh, true);
  if (!is_array($in) || !isset($in['lehrer']) || !preg_match('/^[a-z0-9]{8,40}$/', $in['lehrer']) || !is_array($in['klassen'] ?? null))
    antwort(400, ['fehler' => 'Ungültige Daten']);
  $lehrer = $in['lehrer']; $gesendet = [];
  foreach ($in['klassen'] as $k => $daten) {
    if (!klasse_ok($k) || !is_array($daten)) continue;
    $ha = []; $pr = [];
    foreach (array_slice($daten['hausaufgaben'] ?? [], 0, 300) as $h) {
      if (!datum_ok($h['faellig'] ?? null) || $h['faellig'] < $heute) continue;
      $ha[] = ['id' => (int)($h['id'] ?? 0), 'klasse' => $k, 'fach' => txt($h['fach'] ?? '', 60), 'aufgabe' => txt($h['aufgabe'] ?? '', 400),
        'hinweis' => txt($h['hinweis'] ?? '', 400), 'faellig' => $h['faellig']];
    }
    foreach (array_slice($daten['proben'] ?? [], 0, 100) as $p) {
      if (!datum_ok($p['datum'] ?? null) || $p['datum'] < $heute) continue;
      $pr[] = ['id' => (int)($p['id'] ?? 0), 'klasse' => $k, 'fach' => txt($p['fach'] ?? '', 60), 'thema' => txt($p['thema'] ?? '', 400),
        'hinweis' => txt($p['hinweis'] ?? '', 400), 'datum' => $p['datum']];
    }
    $ord = $DATA . '/' . $k; if (!is_dir($ord)) @mkdir($ord, 0750, true);
    $datei = $ord . '/' . $lehrer . '.json';
    if (!$ha && !$pr) { if (is_file($datei)) @unlink($datei); }
    else file_put_contents($datei, json_encode(['hausaufgaben' => $ha, 'proben' => $pr], JSON_UNESCAPED_UNICODE), LOCK_EX);
    $gesendet[] = $k;
  }
  /* Klassen, die diese Lehrkraft nicht mehr sendet, aufräumen */
  foreach (glob($DATA . '/*/' . $lehrer . '.json') ?: [] as $f) {
    if (!in_array(basename(dirname($f)), $gesendet, true)) @unlink($f);
  }
  antwort(200, ['ok' => true, 'klassen' => $gesendet]);
}
antwort(405, ['fehler' => 'Methode nicht erlaubt']);

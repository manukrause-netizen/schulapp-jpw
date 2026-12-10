<?php
/* Vorlage für die Einstellungen von sync.php.
 * Kopieren als config.php (neben sync.php) und Werte eintragen.
 * config.php wird NICHT ins Repository hochgeladen (.gitignore).
 */
$SCHLUESSEL    = 'HIER-mindestens-12-Zeichen';      // Schulschlüssel für den Klassen-Feed
$APP_URL       = 'https://example.org/schulapp/index.html'; // Adresse der Lehrer-App (Anmeldelink)
$MAIL_DOMAINS  = ['example.org'];                   // erlaubte Domain(s) der dienstlichen ByCS-E-Mail
$MAIL_ABSENDER = 'SchulApp JPW <noreply@example.org>'; // Absender der Anmelde-E-Mails

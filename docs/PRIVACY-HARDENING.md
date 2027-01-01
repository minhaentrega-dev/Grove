# Privacy hardening (fork)

Fork of [resurrectdev1/Grove](https://github.com/resurrectdev1/Grove) with
privacy fixes from a local audit (2027-01-01). Upstream already had no
network code, no analytics and no `INTERNET` permission in release; these
changes close the remaining local exposure paths:

1. **No Android backup of user data** — `allowBackup="false"` plus
   `data_extraction_rules.xml` / `backup_rules.xml` excluding every domain,
   so habits/relapses/notes never go to Google cloud backup or
   device-to-device transfer.
2. **Removed debug log dump** — `HabitPickerActivity` logged every
   SharedPreferences key with value previews (habit names/dates) to logcat.
   All `Log.*` calls there are gone, and habit names were removed from
   notification `debugPrint`s.
3. **Password-encrypted backup export** — exporting asks for a password
   (min. 8 chars, optional plain export kept). Encrypted format:
   AES-256-CBC + HMAC-SHA256, key stretched with a random salt
   (`lib/services/grove_backup_crypto.dart`). Import detects the envelope
   and asks for the password; wrong password/tampering is rejected by MAC.
   Plain backups from upstream still import.
4. **Notifications hidden on lock screen** — `NotificationVisibility.secret`
   on milestone and daily-reminder notifications.
5. **FLAG_SECURE** on `MainActivity` and `HabitPickerActivity` — blocks
   screenshots, screen recording and recents preview.
6. **Biometric lock on by default** — only when the device actually has a
   lock/biometrics; the gate bypasses itself otherwise so nobody is locked
   out of their own data. Users who explicitly turned it off keep it off.
7. **Widget actions protected by signature permission** — other apps can no
   longer spoof widget broadcasts (e.g. toggle a check-in by guessing a
   widget id).

8. **Encrypted on-device storage** — each habit's JSON in
   SharedPreferences is AES-256-GCM encrypted with a key in the Android
   Keystore (`GroveCrypto.kt`, shared by Dart via method channel and by
   the Kotlin widget providers). Legacy plaintext values migrate
   automatically on first load; if a value cannot be decrypted, saving
   is blocked so unreadable data is never overwritten. The key is not
   bound to user authentication (widgets must decrypt while the app is
   closed), so this protects data at rest — copied prefs files, forensic
   images, leaked backups — not data from someone using the unlocked
   phone. Web storage stays plaintext (no Keystore); use the Android app
   for sensitive data.

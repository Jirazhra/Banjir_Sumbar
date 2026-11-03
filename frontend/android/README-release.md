# Internal Android release

Release APKs are signed with a local keystore. Keep the keystore and
`key.properties` private, back them up securely, and never send their passwords
in chat or commit them to Git.

## Configure signing once

Run these commands in PowerShell from `frontend\android`:

```powershell
Copy-Item key.properties.example key.properties
& "$env:JAVA_HOME\bin\keytool.exe" -genkeypair -v -keystore app/release-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias banjir-sumbar-internal
```

If `JAVA_HOME` is not set, use the `keytool.exe` bundled with Android Studio.
Keytool prompts for passwords and certificate details locally. Do not put
passwords in the command line. Use the same key password as the keystore
password when prompted, then enter both locally in `key.properties`. Preserve
the existing keystore if it is already present; do not generate over it.

Set `storeFile=app/release-upload.jks`, `keyAlias=banjir-sumbar-internal`, and
the two passwords in `key.properties`. Keep this file private. Both the
keystore and properties file are ignored by Git.

## Build for USB testing

From `frontend`:

```powershell
flutter pub get
flutter analyze
flutter build apk --release --dart-define=REPORTS_API_BASE_URL=http://127.0.0.1:8001
```

For a phone connected by USB, start the local PHP backend on port 8001, enable
USB debugging, then run:

```powershell
adb reverse tcp:8001 tcp:8001
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

`adb reverse` makes the phone's `127.0.0.1:8001` reach the development server
on this computer. It must be repeated when the USB debugging session resets.
The app's API address remains configurable at build time through
`REPORTS_API_BASE_URL`. Android cleartext HTTP is enabled for this local
internal-test build; use HTTPS for a hosted deployment.

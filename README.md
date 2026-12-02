# StyleTS · CSS3344 Lab 04

Flutter wardrobe journal derived from the guided lab. The project targets Android
(API 24 and up). Use Flutter 3.47.8+ with Dart 3.13.7+ and a full JDK 17+.
Install Android SDK platforms 35 and 36 if the Android build requests them.

```sh
flutter doctor
flutter pub get
flutter analyze
flutter test -j 1 -r expanded
flutter devices
flutter run -d emulator-5554
```

Replace the device identifier with the one printed by `flutter devices`. On an
Android emulator, enable the back camera in Device Manager. Grant camera permission
when prompted. SQLite uses the native sqflite implementation on Android and FFI for
desktop tests. The camera workflow requires a device supported by the camera plugin.

Create a test account, pick an aesthetic and save at least four outfits taken with
the in-app camera. Toggle light/dark from the wardrobe header. Force-stop and
relaunch the Android app to verify that the preference applies before login.
After login, the same wardrobe should reload. Use a fifth outfit for the delete
test so four remain for evidence.

For a running debug build, pull the SQLite database with the app idle. If the
database is in WAL mode, also pull any `styles.db-wal` sidecar to
`styles_android.db-wal` before opening the database.

```sh
adb exec-out run-as com.example.style_ts cat databases/styles.db > styles_android.db
```

On Windows, use Command Prompt (or `cmd /c`) for the binary redirect. Run this
query in DB Browser for SQLite or Android Studio Database Inspector.

```sql
SELECT u.email, o.title, o.category, length(o.image) AS bytes,
       hex(substr(o.image, 1, 4)) AS start
FROM outfits o JOIN users u ON u.id = o.user_id
ORDER BY o.id;
```

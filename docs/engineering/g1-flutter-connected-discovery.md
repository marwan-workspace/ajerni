# Connected Flutter discovery

Set `AJERNI_API_BASE_URL` at build time to enter the connected guest experience in Flutter. It provides public list and detail, city and purpose filtering, inclusive JOD price bounds, pagination and Arabic and English error states. Listing prices retain the API's exact decimal text. This view omits prototype photos and private listing fields.

```shell
flutter run --dart-define=AJERNI_API_BASE_URL=http://10.0.2.2:3000/api/v1
```

Use `127.0.0.1` for local desktop or the iOS simulator. The Android emulator targets the host through `10.0.2.2`. Plain HTTP is limited to local debug hosts. Release configuration uses HTTPS. Start the local API from the development runbook before launching the app.

An unconfigured app retains the existing prototype flow for fixture tests and design review. Connected guest browse uses a separate public projection and never invokes the prototype authentication or offer flows. Widget and transport tests cover listing selection, private fields, exact JOD values and development URL restrictions. Physical device acceptance remains a separate check.

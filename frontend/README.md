# SmartStroy Flutter

Flutter application scaffold for SmartStroy.

## Run

```powershell
flutter pub get
flutter run
```

## Verify

```powershell
flutter analyze
flutter test
```

## Structure

- `lib/app/` — app theme and responsive navigation shell
- `lib/features/dashboard/` — overview screen
- `lib/features/shared/` — reusable placeholder screen

The Projects and Supply sections are UI placeholders; backend API integration is not configured yet.

## Backend connection

The app uses `http://localhost:3000` by default. Override the URL at build/run time:

```powershell
flutter run --dart-define=API_BASE_URL=http://localhost:3000
```

For the Android emulator, use `http://10.0.2.2:3000`. The backend must have `JWT_SECRET` configured; set `CORS_ORIGINS` to the exact web app origin when using Flutter Web.

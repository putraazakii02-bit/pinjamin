# Pinjam[in] Flutter

## Run against a local API

Start the Laravel API from the repository root:

```powershell
Set-Location api
php artisan serve --host 0.0.0.0 --port 8000
```

In another terminal, run Flutter from `frontend`.

For an Android emulator, use the Android host alias:

```powershell
Set-Location frontend
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

For a physical Android phone, connect the phone and computer to the same
network, allow port 8000 through the computer firewall, and use the computer's
current LAN address:

```powershell
flutter run --dart-define=API_BASE_URL=http://<LAN-IP-KOMPUTER>:8000/api
```

Replace `<LAN-IP-KOMPUTER>` with the computer's current address; do not use
`localhost` from a physical phone. The Android debug manifest allows local
HTTP for development. Use an HTTPS API URL for release builds. iOS devices
may require HTTPS because of App Transport Security.

The default API URL targets the Android emulator. Set `API_BASE_URL` at run or
build time to use another API host.

## Checks

```powershell
flutter analyze
flutter test
```

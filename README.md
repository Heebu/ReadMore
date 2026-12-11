# ReadMore - Full-Stack Dart News Platform

A complete full-stack news ecosystem built with Dart and Flutter.

## Architecture

- **`mobile/`**: Cross-platform mobile app built with **Flutter**.
- **`web/`**: Fast, lightweight website built with **FlartDart** (pure Dart HTML/CSS framework from pub.dev).
- **`backend/`**: High-performance backend API and background fetcher built with **Dart Frog**.
- **`packages/news_models/`**: Shared pure Dart models (`Article`, `NewsSource`, etc.) shared across mobile, web, and backend.

## Quick Start Guide

### 1. Backend (Dart Frog)
```bash
cd backend
READMORE_ENV=development dart_frog dev --port 8085
# http://localhost:8085 — the apps expect this port
```
Without `READMORE_ENV=development` the server runs in production mode and needs
`READMORE_JWT_SECRET` and `READMORE_PUBLIC_URL`. See
[docs/backend_api_documentation.md](docs/backend_api_documentation.md) for all settings.

### 2. Web App (FlartDart)
```bash
cd web
flartdart run --port 8081
# Runs on http://localhost:8081
```

### 3. Mobile App (Flutter)
```bash
cd mobile
flutter run
```

### 4. Shared Models
```bash
cd packages/news_models
dart test
```


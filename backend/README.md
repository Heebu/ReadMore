# ReadMore backend

Dart Frog API, feed ingester, and public pages/feeds for ReadMore.

```bash
# Local development (demo content, relaxed auth conveniences)
READMORE_ENV=development dart_frog dev --port 8085

# Tests
dart test
```

Production mode is the default and requires `READMORE_JWT_SECRET` (32+ characters)
and `READMORE_PUBLIC_URL`. Configuration, security model, endpoints and SEO rules
are documented in [../docs/backend_api_documentation.md](../docs/backend_api_documentation.md).

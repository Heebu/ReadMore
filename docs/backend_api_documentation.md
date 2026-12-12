# ReadMore Backend Architecture & REST API Documentation

This document provides the complete technical reference for the **ReadMore** Dart Frog backend API (`http://localhost:8085/api`), data contracts, authentication, and end-to-end FlartDart web client integration (`http://localhost:8081`).

---

## 1. System Architecture Overview

```mermaid
flowchart TD
    subgraph Frontend["FlartDart Web Client (Port 8081)"]
        UI["Broadsheet Historic Newspaper UI (100% Native FlartDart)"]
        VM["NewsAppViewModel (MVVM State & Business Logic)"]
        ANS["ApiNewsService (HTTP Client + LocalStorage JWT + Cache)"]
        MNS["MockNewsService (Offline & Resilience Fallback)"]
        UI --> VM
        VM --> ANS
        ANS -.->|Network Drop / Offline Fallback| MNS
    end

    subgraph Backend["Dart Frog REST Engine (Port 8085)"]
        MW["Middleware (CORS & JWT Auth Injection)"]
        Routes["API Routes (/api/*)"]
        AppCont["AppContainer (Dependency Injection)"]
        NewsRepo["NewsRepository + RSS Poller"]
        AuthSvc["AuthService (HMAC-SHA256 JWT)"]
        EngageSvc["EngagementService (Bookmarks / Telemetry)"]
        RecEng["RecommendationEngine (For You)"]
        WidgetSvc["WidgetService"]

        MW --> Routes
        Routes --> AppCont
        AppCont --> NewsRepo
        AppCont --> AuthSvc
        AppCont --> EngageSvc
        AppCont --> RecEng
        AppCont --> WidgetSvc
    end

    subgraph Shared["Shared Models (package:news_models)"]
        Models["Article, NewsCategory, StoryCluster, WeatherSnapshot, MarketTickerItem, SponsoredAd, User, ArticleComment, AppNotification"]
    end

    ANS <===>|HTTP / JSON REST API| MW
    Frontend -.-> Shared
    Backend -.-> Shared
```

---

## 2. Server Configuration, Persistence & Security

- **Backend Port:** `8085` (avoids common Windows `svchost` bindings on `:8080`).
- **Base URI:** `http://localhost:8085/api`
- **Secure by default:** unless `READMORE_ENV=development` is set, the server runs in production mode and **refuses to start** without `READMORE_JWT_SECRET` (32+ chars) and `READMORE_PUBLIC_URL`.

| Behaviour | Development (`READMORE_ENV=development`) | Production (default) |
|---|---|---|
| Demo stories, comments, ads & `demo@readmore.com` account | Loaded (fictional "(Demo)" outlets on `example.com`, never persisted or published in feeds) | Off |
| `devResetCode` in `/api/auth/forgot_password` | Returned | Never returned (deliver by email) |
| Google sign-in without an ID token | Allowed when `GOOGLE_CLIENT_ID` is unset (demo button) | Refused; a verified ID token for `GOOGLE_CLIENT_ID` is required |
| `POST /api/user/subscription` (upgrade) | Grants Pro without payment | `501` until a payment provider is wired up |
| New ad campaigns | Active immediately | `pending_review` until an admin approves (`PUT /api/admin/ads`) |
| CORS | Any `localhost` / `127.0.0.1` origin | Only `READMORE_ALLOWED_ORIGINS` |
| PBKDF2 rounds | 10,000 | 210,000 (run AOT-compiled) |

- **Environment variables:**
  - `READMORE_ENV`: `development` or `production` (default).
  - `READMORE_JWT_SECRET`: HMAC-SHA256 key for 7-day JWTs (required in production).
  - `READMORE_PUBLIC_URL`: public origin for canonical URLs, feeds and sitemaps, e.g. `https://readmore.news` (required in production).
  - `READMORE_WEB_URL`: where server-rendered pages send readers to open the app (defaults to the public URL).
  - `READMORE_ALLOWED_ORIGINS`: comma-separated CORS allowlist.
  - `READMORE_ADMIN_TOKEN`: shared secret for admin operations via `X-Admin-Token` (feed refresh, ad approval). Accounts with role `admin` are also allowed.
  - `GOOGLE_CLIENT_ID`: OAuth web client ID; Google sign-in is disabled in production without it. Tokens are checked for `aud`, `iss`, `exp` and `email_verified`.
  - `READMORE_TRUST_PROXY`: `true` to read the client IP from `X-Forwarded-For` (only behind a trusted proxy).
  - `READMORE_FINNHUB_API_KEY`: optional; adds stock and ETF quotes to the markets widget. Without it only crypto and currencies are shown.
  - `READMORE_COMMENT_BLOCKLIST`: optional comma-separated words or phrases that get a comment rejected.
  - `READMORE_PASSWORD_ITERATIONS`, `READMORE_LOGO_URL`, `READMORE_SITE_NAME`, `READMORE_DB_PATH`: optional overrides.
- **Persistence (SQLite, `backend/data/readmore.db`):** users (PBKDF2-HMAC-SHA256 hashes; older salted SHA-256 hashes upgrade on next login), saved articles, interactions, comments, per-reader comment likes, ads, hashed reset codes, and **ingested articles** (kept 30 days, or longer while any reader has them saved; capped at 20,000).
- **Authentication:** `Authorization: Bearer <jwt_token>`. Changing or resetting a password invalidates every earlier token; `change_password` returns a fresh `token`.
- **Password reset:** 6-digit code, valid 15 minutes, stored hashed, one per account, revoked after 5 wrong guesses. `forgot_password` answers identically whether or not the account exists.
- **Rate limits (per IP):** sign-in/registration 10 per 5 min; forgot-password 5 per 15 min; reset 10 per 15 min; comments 5/min; comment reports 20/hour; ad submissions 5/hour; other writes 60/min; reads 300/min. Exceeding a limit returns `429` with `Retry-After`. Limits are in-memory (one instance).
- **Errors:** always JSON `{ "error": "..." }`. Malformed JSON or wrong field types are `400`; internal errors are `500` without details.
- **Paging:** `limit` is clamped to 1–100 and `offset` to 0 or more.
- **Feed ingestion:** polls `FeedCatalog` every 15 minutes as `ReadMoreBot/1.0`. Items without a parseable date are skipped; future dates are clamped to now. Full article text is **not** scraped from publisher sites: readers get the feed excerpt plus a link to the original.
- **Session Persistence:** JWT tokens persist in browser `localStorage` (`readmore_jwt_token`) via conditional web/stub storage (`web/lib/data/services/token_storage.dart`) and re-validate on startup via `GET /api/auth/me`.

### 2.1 Public pages, feeds & SEO (aggregator rules)

| Route | Purpose |
|---|---|
| `GET /news/:section/:slug-:id` | Server-rendered story page: headline, excerpt, publisher credit and "Read the full story" link. Non-canonical paths `301` to the canonical one. |
| `GET /section/:slug` | Server-rendered section page listing the latest stories. |
| `GET /article/:id` | Short share link; `301` to the story page. |
| `GET /rss.xml`, `GET /rss/:section.xml` | RSS 2.0 with RFC 822 dates, `<source>` credit and links to the original story. Unknown sections `404`. |
| `GET /sitemap.xml`, `GET /sitemap_news.xml` | Section pages plus stories ReadMore published itself; the Google News sitemap uses ReadMore's publication name (48 h, max 1,000 URLs). |
| `GET /robots.txt` | Allows pages, disallows `/api/`, lists sitemaps. |

Aggregated stories declare the publisher's URL as `rel=canonical`, are `noindex, follow`, and credit the publisher as author and publisher in JSON-LD. Only stories hosted on ReadMore's own domain are indexable and listed in sitemaps. Feeds, sitemaps and pages send `ETag`/`Last-Modified` and answer `If-None-Match` with `304`.

**Deployment note:** route `/api/*`, `/news/*`, `/section/*`, `/article/*`, `/rss*`, `/sitemap*.xml`, `/robots.txt` and `/healthz` on the public domain to this backend; everything else to the web app. `deploy/Caddyfile` does exactly this.

---

## 3. API Endpoints Reference

### 3.1 Articles, Feeds, Clusters & Search

| Method & Route | Query / Body Parameters | Response Envelope |
|---|---|---|
| `GET /api/news` | `category`, `country`, `city`, `source`, `tag`, `sortBy` (`latest`, `popular`, `most_read`, `trending`, `likes`), `limit`, `offset` | `{ "count": int, "total": int, "offset": int, "limit": int, "hasMore": bool, "category": string, "sortBy": string, "articles": [...] }` |
| `GET /api/news/search` | `q`, `category`, `source`, `country`, `city`, `sortBy`, `limit`, `offset` | `{ "query": string, "count": int, "total": int, "offset": int, "limit": int, "hasMore": bool, "articles": [...] }` |
| `GET /api/news/for_you` | `topics` (CSV), `city`, `country`, `limit`, `offset` (also uses authenticated `UserPreferences` + dwell/click affinities) | `{ "count": int, "isPersonalized": true, "user": "authenticated"\|"guest", "followedTopics": [...], "articles": [...] }` |
| `GET /api/news/local` | `city`, `country`, `limit` | `{ "location": {"city": ..., "country": ...}, "count": int, "articles": [...] }` |
| `GET /api/news/breaking` | — | `{ "count": int, "isBreaking": true, "articles": [...] }` |
| `GET /api/news/trending` | `limit` | `{ "count": int, "trending": true, "articles": [...] }` |
| `POST /api/news/refresh` | **Admin only** (`X-Admin-Token` or admin role). Feeds are polled automatically every 15 minutes. | `{ "message": ..., "newArticlesIngested": int, "totalArticlesInStore": int }` |
| `GET /api/news/:id` | Path `id`, slug or `slug-id` permalink; increments `viewCount` | `{ "article": {...}, "seo": { "canonicalUrl", "pageUrl", "schemaJsonLd", "metaTagsHtml" } }` |
| `GET /api/news/clusters` | — | `{ "count": int, "description": ..., "clusters": [...] }` |
| `GET /api/news/clusters/:id` | Path `id` | `{ "cluster": {...} }` |
| `GET /api/categories` | — | `{ "categories": [...] }` |

---

### 3.2 Community Comments

| Method & Route | Payload | Response Envelope |
|---|---|---|
| `GET /api/news/:id/comments` | Path `id`; `isLiked` reflects the signed-in reader | `{ "articleId": id, "count": int, "comments": [...] }` |
| `POST /api/news/:id/comments` | **Sign-in required.** `{ "text" }` (max 2,000 chars). Author and avatar come from the account. | `201`: `{ "message": ..., "comment": {...} }` |
| `POST /api/comments/like` | **Sign-in required.** `{ "commentId" }`; toggles the reader's own like | `{ "commentId", "isLiked": bool, "likes": int, "message" }` |
| `DELETE /api/comments?id=` | **Sign-in required.** Authors delete their own comments; admins any (`403` otherwise) | `{ "message", "commentId" }` |
| `POST /api/comments/report` | **Sign-in required.** `{ "commentId", "reason": "spam"\|"abuse"\|"other" }`. One report per reader; 3 readers hide the comment until reviewed | `{ "message", "commentId", "hidden": bool }` |
| `GET /api/admin/comments` | **Admin only.** Reported or hidden comments, most reported first | `{ "count", "comments": [{ "id", "articleId", "author", "userId", "text", "hidden", "reports", "reasons" }] }` |
| `PUT /api/admin/comments` | **Admin only.** `{ "id", "hidden": bool }`; restoring clears reports | `{ "message", "id" }` |

Comments carry `canDelete` for the current viewer. New comments are checked before saving: more than 2 links, known spam phrases (plus `READMORE_COMMENT_BLOCKLIST`), long runs of one character, all-capitals text, or repeating your last comment return `422` with the reason in `error`.

---

### 3.3 Weather, Markets & Trending Topics Widgets

| Method & Route | Query Parameters | Response Envelope |
|---|---|---|
| `GET /api/widgets/weather` | `city` (any city name) or `lat` + `lng`. Live from Open-Meteo, cached 15 min | `{ "weather": {...}, "source": "Open-Meteo", "attributionUrl", "asOf" }`; `503` `{ "error", "weather": null }` when unavailable. `stationCode` is empty and `airQualityIndex` is 0 when unknown |
| `GET /api/widgets/markets` | `sector` (`All`, `Indices`, `Crypto`, `Tech`, `Tech Equities`, `Energy`, `Commodities`, `Currencies`). Crypto from CoinGecko, currencies from ECB rates via Frankfurter, stocks/ETFs from Finnhub when a key is set; cached 5 min | `{ "sector", "count", "markets": [...], "asOf", "delayed": true, "sources": [...] }`; `markets` is empty when no provider answers |
| `GET /api/widgets/trending` | Hashtags mined from current stories (may be empty) | `{ "trendingTopics": [...] }` |
| `GET /api/widgets/trending` | — | `{ "trendingTopics": [...] }` |

---

### 3.4 Sponsored Ads & Click Telemetry

| Method & Route | Payload / Query | Response Envelope |
|---|---|---|
| `GET /api/ads` | Query: `placement`, `category`, `format` | `{ "count": int, "ads": [...] }` |
| `POST /api/ads` | **Sign-in required.** `SponsoredAd` JSON; `targetUrl` must be `https://`. Server sets ID, stats and status. | `201`: `{ "message", "status": "active"\|"pending_review", "ad" }` |
| `PUT /api/ads` | **Admin only.** `{ "id", "isActive": bool }` (kept for compatibility; prefer `/api/admin/ads`) | `{ "ad" }` |
| `GET /api/ads/mine` | **Sign-in required.** The advertiser's campaigns | `{ "count", "ads": [{ ..., "reviewStatus" }] }` |
| `GET /api/admin/ads` | **Admin only.** `status` = `pending`, `approved`, `rejected` or `paused` | `{ "count", "ads": [{ ..., "reviewStatus", "submittedBy" }] }` |
| `PUT /api/admin/ads` | **Admin only.** `{ "id", "status": "approved"\|"rejected"\|"paused" }`. Only approved campaigns are served | `{ "ad" }` |
| `POST /api/ads/click` | `{ "adId" }`; one click per ad per visitor per 30 min | `{ "adId", "status": "recorded"\|"duplicate" }` |

---

### 3.5 Authentication, User Collections, Preferences & Subscriptions

*Demo credentials (development mode only):* `demo@readmore.com` / `Password123!`. Passwords must be at least 8 characters.

| Method & Route | Auth Required | Payload / Query | Response Envelope |
|---|---|---|---|
| `POST /api/auth/register` | No | `{ "email", "password", "displayName", "avatarUrl"? }` | `201`: `{ "message", "token", "user" }` |
| `POST /api/auth/login` | No | `{ "email", "password" }` | `{ "token", "user" }` |
| `POST /api/auth/google` | No | `{ "idToken" }` (identity comes only from the verified token; `email`/`displayName` are used only by the development demo) | `{ "token", "user", "verifiedByGoogle": bool }` |
| `POST /api/auth/forgot_password` | No | `{ "email" }` | Always `200` `{ "message", "devResetCode"? (development only) }` |
| `POST /api/auth/reset_password` | No | `{ "email", "code" (or "token"), "newPassword" }` | `{ "message" }` |
| `POST /api/auth/change_password` | Yes (Bearer JWT) | `{ "currentPassword", "newPassword" }` | `{ "message", "token" }` (other sessions are signed out) |
| `GET /api/auth/me` | Yes (Bearer JWT) | — | `{ "user": {...} }` |
| `GET /api/user/bookmarks` | Yes (Bearer JWT) | `limit`, `offset` | `{ "count": int, "bookmarks": [...] }` |
| `POST /api/user/bookmarks` | Yes (Bearer JWT) | `{ "articleId": ... }` | `201`: `{ "message", "item" }` |
| `DELETE /api/user/bookmarks` | Yes (Bearer JWT) | Query: `articleId` | `{ "message", "success": bool }` |
| `GET /api/user/read_later` | Yes (Bearer JWT) | `limit`, `offset` | `{ "count": int, "readLater": [...] }` |
| `POST /api/user/read_later` | Yes (Bearer JWT) | `{ "articleId": ... }` | `201`: `{ "message", "item" }` |
| `DELETE /api/user/read_later` | Yes (Bearer JWT) | Query: `articleId` | `{ "message", "success": bool }` |
| `POST /api/user/interaction` | Optional | `{ "articleId", "type", "dwellTimeSeconds"?, "guestId"? }` (guests are namespaced and never map to an account) | `{ "message", "articleId", "type", "dwellTimeSeconds", "user"? (own profile only) }` |
| `GET /api/user/preferences` | Yes (Bearer JWT) | — | `{ "preferences": {...} }` |
| `PUT /api/user/preferences` | Yes (Bearer JWT) | `{ "displayName"?, "followedTopics"?, "locationCity"?, "locationCountry"?, "enableBreakingAlerts"?, "enableDailyBriefing"?, "audioAutoplay"? }` | `{ "message", "preferences": {...}, "user": {...} }` |
| `GET /api/user/subscription` | Yes (Bearer JWT) | — | `{ "userId", "subscriptionTier", "isPro", "adFreeEnabled" }` |
| `POST /api/user/subscription` | Yes (Bearer JWT) | `{ "plan", "paymentMethod" }`. Development only; production returns `501` until billing is integrated | `{ "message", "user": {...} }` |
| `DELETE /api/user/subscription` | Yes (Bearer JWT) | — | `{ "message", "user": {...} }` |
| `POST /api/user/toggle_ad_free` | Yes (Bearer JWT); turning it on requires Pro (`403` otherwise) | — | `{ "message", "adFreeEnabled": bool, "user": {...} }` |

---

### 3.6 Real-Time Dispatch Notifications

| Method & Route | Payload | Response Envelope |
|---|---|---|
| `GET /api/notifications` | Breaking stories from the last 48 hours; `isRead` is per signed-in reader | `{ "count", "unread", "notifications": [...] }` |
| `POST /api/notifications` | `{ "id" }` or `{ "all": true }`. Stored for signed-in readers; guests keep read state on their device | `{ "message" }` |

### 3.7 Operations

| Method & Route | Notes | Response |
|---|---|---|
| `GET /healthz` | Database check (`503` if it fails) and feed freshness; not logged | `{ "status", "database", "articles", "feeds": { "lastIngestAt", "feedsAnswering", "stale" }, "uptimeSeconds" }` |

Every other request writes one JSON line to stdout: `ts`, `method`, `path` (without the query string), `status`, `ms`. Errors go to stderr.

---

## 4. Verification & Local Launch

- **Backend server (local):** `cd backend && READMORE_ENV=development dart_frog dev --port 8085`
- **Backend server (production):** `docker build -f backend/Dockerfile -t readmore-backend .` from the repository root, or `deploy/docker-compose.yml` for backend + HTTPS + web app (see `deploy/.env.example`). Without Docker: `dart_frog build`, then in `build/` run `dart build cli` (not `dart compile exe`, which cannot bundle SQLite) and start `bundle/bin/server`.
- **Backend tests:** `cd backend && dart test`
- **Web client:** `cd web && dart run build_runner serve web:8081 --hostname 0.0.0.0`
- **Integration suite:** start the backend in development mode on 8085, then `cd web && dart test test/api_news_service_test.dart`

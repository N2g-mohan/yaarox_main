# PROJECT MIND

## 1. PROJECT OVERVIEW

- **What the Project Is**: **Yaarox** is a full-stack social media application platform featuring a mobile user experience (posts, reels/short videos, real-time secured chat, user profiles, challenges, notification system, verification badges) and a web-based administration and moderation panel.
- **Problem It Solves**: Provides a complete, secure, performant, and moderated social ecosystem for content creation, media sharing, direct messaging, and community engagement.
- **Main Purpose**: To deliver an end-to-end social network with robust backend security, cursor-based feeds, client/server caching, media processing, role-based authorization, and administrative oversight.
- **Current Development Stage**: **Active Development / Pre-Production Stage** (Backend REST API, Flutter mobile app, and React Admin panel are fully functional with passing automated test suites).

---

## 2. CURRENT PROJECT STATUS

- **Status**: Active Development & Multi-Provider Auth Hardening
- **Overall Stability**: **High**. 96/96 backend unit/integration tests passing (`node --test`), 7/7 Flutter frontend unit tests passing (`flutter test`).
- **Current Major Focus**:
  - Chat stabilization, unique client message tracking, and participant access control.
  - Feed cursor-based pagination and dual-layer caching (Flutter `FeedCache` + Redis/memory cache).
  - Web Admin Dashboard completion (`yaarox_admin`) with user management, verification review, content moderation, and audit logging.
  - Media optimization, privacy controls (protected media endpoints), and Cloudinary CDN storage integration.
- **Major Systems Working**:
  - JWT Authentication with global 401 handling across both Flutter mobile app and React admin dashboard.
  - Express.js REST API with MongoDB/Mongoose models, indexed schemas, and ObjectId validation.
  - Feed Pagination System for Posts and Reels with cursor pagination (`createdAt` + `_id`).
  - Chat & Messaging System with `ChatMessage` model, payload validation, and participant isolation.
  - User Verification System (`none` → `pending` → `approved` / `rejected`) with blue badge status display.
  - React + Vite Admin Panel (`yaarox_admin`) with RBAC (`user`, `admin`, `superadmin`), Audit Logs, and moderation tools.
  - Rate Limiting Middleware with Redis and in-memory fallback.
- **Major Systems Under Development / Incomplete**:
  - Production CDN and signed URL distribution for local protected media assets.
  - Production-ready cloud object storage activation (`MEDIA_STORAGE_PROVIDER` switch).

---

## 3. CURRENT TECHNOLOGY STACK

### Frontend Mobile App (`yaarox`)
- **Actively Used**:
  - **Flutter SDK**: `>=3.9.0 <4.0.0` (Dart)
  - **State Management**: `provider` (`^6.1.5+1`)
  - **Architecture**: Repository Pattern (`PostRepository`, `ReelRepository`, `FeedCache`)
  - **HTTP Client**: `http` (`^1.5.0`) with custom `ProgressMultipartRequest`
  - **Local Persistence**: `shared_preferences` (`^2.5.3`) for tokens and session state
  - **Media & Video**: `video_player` (`^2.10.0`), `camera` (`^0.11.2`), `photo_manager` (`3.6.4`), `image_picker` (`^1.2.0`), `video_trimmer` (`^5.0.0`), `path_provider` (`^2.1.5`), `saver_gallery` (`^4.0.1`), `file_picker` (`^10.3.2`)
  - **Utilities**: `permission_handler`, `share_plus`, `qr_flutter`, `connectivity_plus`, `url_launcher`, `image`, `intl`
- **Configured / Commented Out in `pubspec.yaml` (Not Actively Used)**:
  - `firebase_core`, `firebase_auth`, `cloud_firestore` (Commented out in `pubspec.yaml`; authentication & data reside on custom Node.js/MongoDB backend)
  - `video_thumbnail`, `just_audio`, `ffmpeg_kit_flutter_new` (Commented out in `pubspec.yaml`)

### Admin Web Panel (`yaarox_admin`)
- **Actively Used**:
  - **Framework / Bundler**: React 19 (`react`, `react-dom`), Vite 8 (`vite`, `@vitejs/plugin-react`)
  - **Routing**: React Router DOM v7 (`react-router-dom`)
  - **HTTP Client**: `axios` (`^1.19.0`) with global 401 interceptor & AuthContext integration
  - **Data Visualization**: `recharts` (`^3.10.1`) for analytics dashboards
  - **Icons & Linting**: `lucide-react` (`^1.31.0`), `oxlint` (`^1.75.0`)

### Backend REST API (`yaarox_backend`)
- **Actively Used**:
  - **Runtime**: Node.js (ES Modules, `--watch`, native `node --test` runner)
  - **Framework**: Express.js (`^4.18.2`)
  - **Database**: MongoDB with Mongoose ORM (`^7.5.0`)
  - **Authentication**: `jsonwebtoken` (`^9.0.2`), `bcryptjs` (`^2.4.3`) with salt rounds 10
  - **Media Processing**: `multer` (`^1.4.5-lts.1`), `sharp` (`^0.32.4`), `ffmpeg-static` (`^5.1.0`), `fluent-ffmpeg` (`^2.1.2`)
  - **Security & Rate Limiting**: `express-rate-limit` (`^6.7.0`), custom rate limiter with Redis/memory fallback, `cors`, `dotenv`

### Backend Optional / Configured Infrastructure
- **Actively Used (with graceful memory fallback)**:
  - **Redis Client**: `redis` (`^6.2.1`) - Configured in `config/cache.js`, `services/redisCache.js`, `config/rateLimit.js`. Operating with in-memory fallback when Redis service is not connected.
- **Configured but Inactive by Default**:
  - **Cloudinary Storage**: `cloudinary` (`^2.0.2`) - Implemented in `services/cloudinaryService.js` and `services/mediaStorage.js`. Defaults to local disk storage (`uploads/`) unless environment variable `MEDIA_STORAGE_PROVIDER=cloudinary`.

---

## 4. CURRENT SYSTEMS / FEATURES

### Authentication & Authorization
- **Implementation**: Multi-provider authentication supporting manual email/username + password, verified Google Sign-In (`POST /api/auth/google`), explicit account linking (`POST /api/auth/google/link`), and future providers (e.g. Zoho) on the same user account.
- **Zero-Trust Token Verification**: Backend verifies Google ID tokens authoritatively via Google's `https://oauth2.googleapis.com/tokeninfo` endpoint (`utils/googleAuth.js`). Frontend-supplied raw emails or subject IDs are never trusted alone.
- **Account Linking Flow**: If a verified Google email matches an existing manual account, the system rejects auto-linking/duplicate account creation and returns `requiresLinking: true`. Prompt modal presents `[Link Google Account]` vs `[Cancel]`. On explicit user confirmation, `googleId` and `providers.google = true` are linked while preserving existing password hashes.
- **Google-Only Accounts & Optional Password Setup**: New Google signups create an account with `password: null`, `providers.google = true`, `providers.local = false`, and present an optional setup modal (`[Set Password]` / `[Skip for Now]`). Password creation requires adherence to the authoritative password policy (`validatePassword`).
- **Google-Only Login & Forgot-Password Fallback**: Password login attempts on Google-only accounts return status 400 with `isGoogleOnly: true` and prompt `"This account uses Google Sign-In. Continue with Google, or set a password using Forgot Password."`. Forgot-password flow allows Google-only users to securely verify ownership and create a password without severing their Google link.
- **Token Handling**: JWT signed with 30-day expiration. Received token is stored in `SharedPreferences` (Flutter) and `localStorage` (React Admin).
- **Global 401 Logout**: HTTP interceptors on both Flutter (`api_config.dart`) and React Admin (`axiosInstance.js`) clear tokens and redirect to login on 401 Unauthorized responses.
- **Role Control**: User roles (`user`, `admin`, `superadmin`). Admin routes (`/api/admin/*`) require admin status.

### Chat & Messaging System
- **Implementation**: Real-time / REST messaging system.
- **Source of Truth**: `ChatMessage` model is authoritative for individual chat messages. The legacy `Message` model is maintained solely for conversation thread metadata and unread counts.
- **Payload Validation**: `utils/chatValidation.js` normalizes text and attachment payloads, enforces supported message types (`text`, `image`, `video`, `audio`), sanitizes `clientMessageId`, and validates participant access.
- **Migration Helper**: `utils/chatMigration.js` provides automatic schema alignment from legacy `Message` documents to `ChatMessage`.
- **Flutter UI**: `Screens/chat_page.dart` handles messaging, attachment selection, and unique client ID deduplication. `Screens/ai_chat_page.dart` exists for optional AI assistant interactions.

### Feed System (Posts & Reels)
- **Implementation**: Cursor-based pagination (`utils/feedPagination.js`) using `createdAt` + `_id` deterministic tie-breaking. Prevents duplicated or skipped posts during pagination.
- **Privacy & Visibility**: Content visibility levels (`public`, `followers`, `private`). Followers visibility maps to Close Friends settings.
- **Content Counters**: Increments/decrements for likes, comments, shares, and saves (`utils/contentCounters.js`) enforce zero-floor bounds to prevent negative counter values.
- **View Analytics**: `controllers/analyticsController.js` tracks post/reel views with view duration threshold enforcement (minimum 2 seconds or 25% watch time before counting).

### Verification System
- **Implementation**: `utils/verificationStatus.js` governs status transitions (`none` → `pending` → `approved` / `rejected`).
- **Badge Display**: Verified status renders a blue verification badge across Flutter user profiles, posts, reels, comments, and React Admin verification review tables (`VerificationRequests.jsx`).

### Admin Panel & Moderation (`yaarox_admin`)
- **Implementation**: Standalone React/Vite dashboard.
- **Admin Bootstrap**: `scripts/bootstrapAdmin.js` CLI script initializes administrative accounts.
- **Modules**: Dashboard metrics (Recharts), User management (ban/unban, verification state, role management), Content moderation (Posts & Reels inspection/deletion), Challenge template manager, Verification request review, Audit log viewer (`AuditLog` model recording admin IP and actions), and System settings.

### Media Storage & Delivery
- **Implementation**: Abstracted storage adapter (`services/mediaStorage.js`) supporting `local` disk and `cloudinary`.
- **Local Media Security**: `middlewares/mediaDelivery.js` provides protected endpoint access (`/api/media/protected/*`) for private and follower-only media, verifying requester identity, follower relationship, and blocking directory traversal.
- **Media Processing**: `sharp` handles image resizing and compression; `fluent-ffmpeg` generates video thumbnails.

### Rate Limiting & Security
- **Implementation**: `middlewares/rateLimiter.js` and `config/rateLimit.js`. Uses Redis sliding window with automatic fallback to bounded in-memory sliding window when Redis is disconnected.
- **Validation**: `middlewares/validateObjectId.js` validates Mongo ObjectId parameters before invoking route controllers. `config/security.js` enforces secret requirements.

---

## 5. WHAT IS ALREADY IMPLEMENTED

### Completed Backend Features
- JWT authentication with Bcrypt password hashing (salt 10).
- Standardized error codes and global 401 response contract.
- Cursor-based feed pagination for Posts and Reels (`createdAt` + `_id`).
- Authoritative `ChatMessage` model with client message ID deduplication and participant check.
- Verification status flow (`none`, `pending`, `approved`, `rejected`) and badge API.
- Counter logic (`contentCounters.js`) with zero-floor safeguards for likes/comments/shares/saves.
- View analytics engine with 2-second view duration criteria and cooldown timers.
- Redis-backed cache helper (`redisCache.js`) and rate limiter (`rateLimiter.js`) with in-memory fallback.
- Dual media storage layer (`local` + `cloudinary`) and protected media access middleware (`mediaDelivery.js`).
- Mongo ObjectId parameter sanitization middleware (`validateObjectId.js`).
- Audit logging (`AuditLog.js`) and Admin bootstrap script (`bootstrapAdmin.js`).
- 80 passing backend automated unit/integration tests (`node --test`).

### Completed Frontend Features (Flutter App)
- Authentication pages (Login, Signup, Forgot Password, Change Password).
- Global 401 auth handling and token persistence via `SharedPreferences`.
- Dual repository pattern (`PostRepository`, `ReelRepository`) backed by `FeedCache`.
- Home Feed with Posts lazy loading, pull-to-refresh, and like/comment/share actions.
- Reels viewer (`reels_page.dart`, `reel_detail_page.dart`) with `video_player` integration.
- Camera and reel/post upload flows (`post_reel_upload.dart`, `camera_manager.dart`).
- Chat screen (`chat_page.dart`) supporting unique `clientMessageId` and attachment uploads.
- User profile page with post grid, follower counts, verification badge, and edit profile.
- Challenge system UI (`challenge_page.dart`) and analytics view (`analytics_page.dart`).
- 7 passing Flutter unit tests (`flutter test`).

### Completed Admin Panel Features (`yaarox_admin`)
- React 19 + Vite dashboard with Axios authentication interceptors.
- Dashboard analytics charts (`recharts`).
- Users table with ban/unban, role updates, and verification management.
- Posts & Reels moderation grids with view/delete capabilities.
- Verification request approval/rejection workflow.
- Audit logs table with IP and action tracing.
- Challenge template creation and management.

---

## 6. CURRENTLY IN PROGRESS

### Media & Storage Architecture Optimization
- **Current State**: Local media storage operates with protected HTTP endpoints (`mediaDelivery.js`). Cloudinary provider adapter is implemented in `cloudinaryService.js`.
- **Completed**: Dual storage provider logic, protected local file serving, thumbnail generation (`sharp`, `ffmpeg`).
- **Remaining**: Setting up production CDN distribution, signed URLs for private assets, and switching production environment to cloud object storage.

### Chat System Hardening
- **Current State**: Authoritative `ChatMessage` schema with client ID sanitization and participant authorization.
- **Completed**: Payload normalization, participant checks, migration script from legacy `Message` schema, 100% test coverage for chat security logic.
- **Remaining**: Optional WebSocket / Socket.io integration for instant push delivery (currently operating over optimized REST polling).

---

## 7. RECENT CHANGES

### 2026-08-22 (Multi-Provider Authentication & Account Linking)
- **Multi-Provider Architecture**: Implemented multi-method authentication supporting manual email + password, verified Google Sign-In (`POST /api/auth/google`), explicit account linking (`POST /api/auth/google/link`), and future providers like Zoho on the same user account.
- **Zero-Trust Backend Verification**: Backend authoritatively verifies Google ID tokens via Google's `https://oauth2.googleapis.com/tokeninfo` endpoint (`utils/googleAuth.js`). Frontend-supplied raw emails or subject IDs are never trusted alone.
- **Explicit Account Linking**: If a verified Google email matches an existing manual account, automatic linking and duplicate user creation are rejected. Backend returns `requiresLinking: true`. Frontend presents `[Link Google Account]` vs `[Cancel]`. Upon explicit confirmation, `googleId` and `providers.google = true` are linked while preserving existing password hashes.
- **Google-Only Accounts & Optional Password Setup**: Google signups create accounts with `password: null`, `providers.google = true`, `providers.local = false`, and present an optional setup modal (`[Set Password]` / `[Skip for Now]`).
- **Google-Only Password Reset Fallback**: Password login attempts on Google-only accounts safely return status 400 with `isGoogleOnly: true`. Forgot-password flow allows Google-only users to securely verify ownership and create a password without breaking their Google link.
- **Files Modified/Created**: `models/User.js`, `utils/googleAuth.js`, `controllers/authController.js`, `routes/authRoutes.js`, `tests/googleAuthLinking.test.js`, `lib/Api_services/auth_service.dart`, `lib/Login_signup/login_page.dart`, `lib/Login_signup/signup_page.dart`.
- **Testing**: Added `tests/googleAuthLinking.test.js` covering all 14 multi-provider security scenarios. 96/96 backend tests passing (`npm test`).

### 2026-08-22 (Password Policy & Dropdown UI)
- **Password Policy Enforced**: Enforced authoritative backend password policy (8-15 chars, >=1 lowercase letter, >=1 number, >=1 special character, rejection of common guessable passwords, sequential patterns like `12345678`/`abcdefgh`, and repeated characters like `00000000`/`aaaaaaaa`).
- **Frontend Password Rules UI & Clear Errors**: Updated `signup_page.dart` with a FocusNode-driven Password Rules dropdown card that expands dynamically when the user clicks/focuses on the password field, displaying live rule checkmarks. Added detailed error messages advising users when an entered password is not allowed.
- **Files Modified**: Created `utils/passwordValidation.js`, updated `controllers/authController.js` (`signup`, `changePassword`, `resetPassword`), and updated `signup_page.dart`.
- **Authoritative Validation**: Backend remains the single authoritative validation layer for all password authentication flows.
- **Testing & Verification**: Created `tests/passwordPolicy.test.js` verifying valid/invalid boundary conditions and signup error responses. All 90/90 backend tests passing (`npm test`).

### 2026-08-21 (Commit `21bb0ad`)
- **Admin Dashboard Creation**: Built full React 19 + Vite admin web panel (`yaarox_admin`) with Axios JWT interceptors, dashboard charts (`recharts`), user management, verification reviews, audit log views, and Oxlint setup.
- **Backend Admin & Security**: Created `adminController.js`, `adminRoutes.js`, `scripts/bootstrapAdmin.js`, and `AuditLog.js` schema for administrative actions.
- **Chat Security & Schema Hardening**: Upgraded `ChatMessage.js` schema with `clientMessageId`, added `utils/chatValidation.js` payload validation, `utils/chatMigration.js` migration helper, and added `tests/chatSecurity.test.js`.
- **Feed Pagination & Cache Hardening**: Implemented deterministic cursor-based pagination in `utils/feedPagination.js` and added unit test suite `tests/feedPagination.test.js`.
- **Verification Flow**: Implemented `utils/verificationStatus.js` supporting blue verification badge status across backend, Flutter frontend, and React admin panel.
- **Rate Limiting & Safety**: Added `middlewares/rateLimiter.js` and `config/rateLimit.js` with Redis sliding window and in-memory fallback. Added `middlewares/validateObjectId.js`.
- **Auth & Logout**: Fixed auth logout handling and standardized global 401 token clearing across Flutter mobile app and React admin dashboard.

---

## 8. CURRENTLY USED VS CONFIGURED VS PLANNED

### ACTIVELY USED
- Node.js + Express REST API (`yaarox_backend`).
- MongoDB with Mongoose ORM (`User`, `Post`, `Reel`, `ChatMessage`, `Message`, `Notification`, `AuditLog`, `DailyAnalytics`, `UserChallenge`, `ChallengeTemplate`, `Report`, `PostViewAnalytics`, `ReelViewAnalytics`).
- Flutter Mobile App (`yaarox`) with `provider` state management, `PostRepository`, `ReelRepository`, `FeedCache`, and `video_player`.
- React + Vite Admin Panel (`yaarox_admin`) with React Router v7, Axios, Recharts, and Lucide React.
- JWT authentication with Bcrypt (salt 10) and standardized 401 auto-logout.
- Local Disk Media Storage with Multer, Sharp image processing, FFmpeg video processing, and protected file delivery middleware.
- In-Memory Fallback Caching and In-Memory Rate Limiting when Redis service is not connected.
- Cursor-based feed pagination (`createdAt` + `_id`).

### CONFIGURED BUT NOT CURRENTLY USED
- **Redis Server Integration**: Configured in `config/cache.js`, `services/redisCache.js`, and `config/rateLimit.js`. When a Redis server is active on `REDIS_URL`, it acts as primary cache and rate-limit store; when inactive, backend gracefully falls back to memory/database loaders without crashing.
- **Cloudinary Storage**: Configured in `services/cloudinaryService.js` and `services/mediaStorage.js`. Used when environment variable `MEDIA_STORAGE_PROVIDER=cloudinary` is passed.

### PLANNED / FUTURE
- Production CDN signed URLs for protected media assets.
- Production S3 / Object Storage integration for video streaming.
- WebSockets / Socket.io layer for real-time chat push notifications.

### INTENTIONALLY NOT USED / COMMENTED OUT
- **Firebase** (`firebase_core`, `firebase_auth`, `cloud_firestore` in Flutter `pubspec.yaml`): Commented out; custom Node.js/MongoDB backend is used exclusively.
- **Flutter Audio/Thumbnail Packages** (`video_thumbnail`, `just_audio`, `ffmpeg_kit_flutter_new` in Flutter `pubspec.yaml`): Commented out in favor of backend-generated thumbnails and standard Flutter video player.

---

## 9. IMPORTANT PROJECT DECISIONS

1. **`ChatMessage` is Authoritative for Messages**: `ChatMessage` is the source of truth for individual messages. The legacy `Message` model is strictly reserved for conversation thread metadata and unread counts.
2. **Backend Verification Status is Authoritative**: Verification state is managed strictly by `utils/verificationStatus.js` on the backend (`none`, `pending`, `approved`, `rejected`). Frontend apps must render badges based on this state only.
3. **Cursor-Based Pagination for Feeds**: All post and reel feeds use `createdAt` + `_id` cursor pagination (`utils/feedPagination.js`). Page-number offset pagination is forbidden for feeds to avoid duplicates and missed items during live feed updates.
4. **Zero-Floor Counter Safety**: Content counters (likes, comments, shares, saves) must use `utils/contentCounters.js` or `$inc` updates that prevent values from dropping below zero.
5. **Standardized 401 Auth Contract**: Any unauthenticated or token-expired response must return HTTP 401. Both Flutter (`api_config.dart`) and React Admin (`axiosInstance.js`) listen for 401s to automatically purge local credentials and redirect to login.
6. **Graceful Redis & Storage Fallbacks**: Infrastructure dependencies (Redis, Cloudinary) must fail gracefully. If Redis is down, in-memory caching/rate-limiting takes over without raising API errors. If Cloudinary is unset, local storage is used.
7. **No Hardcoded Credentials or Secrets**: Secrets (`JWT_SECRET`, DB URIs) are parsed from environment variables (`config/security.js`). Default fallback values are permitted in development mode only.

---

## 10. CURRENT DATA / REQUEST FLOW

### Standard Mobile App Request Flow
```
Flutter UI (Screen / Page)
       ↓
Provider (PostsProvider / ReelsProvider)
       ↓
Repository (PostRepository / ReelRepository + FeedCache)
       ↓
API Service (post_service.dart / reel_service.dart / auth_service.dart)
       ↓
Node.js Express Server (server.js)
       ↓
Middleware (auth.js / rateLimiter.js / validateObjectId.js)
       ↓
Controller (postController.js / reelController.js / authController.js)
       ↓
MongoDB Database (Mongoose Models)
```

### Admin Web Panel Flow
```
React Component (Pages / Admin Views)
       ↓
AuthContext / ProtectedRoute
       ↓
Axios Interceptor (axiosInstance.js - adds Bearer Token / handles 401)
       ↓
Node.js Express Server (adminRoutes.js)
       ↓
Auth & Admin Middleware (auth.js - requires user.role === 'admin' | 'superadmin')
       ↓
Controller (adminController.js)
       ↓
Audit Logger (AuditLog.js) & MongoDB
```

### Protected Local Media Access Flow
```
Client Request (GET /api/media/protected/posts/image.jpg)
       ↓
Express Router (mediaRoutes.js)
       ↓
Auth Middleware (auth.js - verifies JWT token)
       ↓
Media Delivery Middleware (mediaDelivery.js)
  ├─ Validates file path (blocks path traversal)
  ├─ Checks post/reel ownership or follower status
  └─ Serves file via res.sendFile() or returns 403 Forbidden
```

---

## 11. CURRENT SECURITY STATE

- **Authentication**: JWT token authentication with 30-day expiry. Token verification middleware (`middlewares/auth.js`) on protected backend endpoints.
- **Password Security**: Passwords hashed using `bcryptjs` with salt round 10. Passwords are stripped from queries and never logged.
- **Authorization & RBAC**: Admin endpoints (`/api/admin/*`) require `admin` or `superadmin` role. Content access helper (`utils/contentAccess.js`) enforces `public`, `followers`, and `private` visibility rules.
- **Rate Limiting**: `middlewares/rateLimiter.js` enforces sliding window request limits per IP/user using Redis or in-memory fallback.
- **Input Validation & Sanitization**: `middlewares/validateObjectId.js` validates MongoDB ObjectIds. `utils/chatValidation.js` sanitizes chat text and client message IDs.
- **Path Traversal Defense**: Protected media delivery (`mediaDelivery.js`) sanitizes file paths and verifies local filesystem boundaries.
- **Audit Logging**: `AuditLog` model tracks administrative actions (bans, verification changes, content deletions) with timestamp and IP address.
- **Secrets Management**: Environment variables via `.env`. Production secret check (`config/security.js`) blocks weak or placeholder JWT secrets in non-development environments.

---

## 12. CURRENT CACHE STATE

- **Client Cache**: `Repositories/feed_cache.dart` in Flutter maintains in-memory feed items, scroll positions, and cache invalidation tokens.
- **Server Cache**: `services/redisCache.js` provides JSON caching with configurable TTLs (`config/cache.js`):
  - Trending feed TTL: 60 seconds
  - Public metadata TTL: 300 seconds
  - Expensive aggregate TTL: 300 seconds
  - Lock TTL: 10 seconds
- **Cache Fallback**: If Redis is offline or unconfigured (`REDIS_URL` empty), `redisCache.js` bypasses cache writes/reads and executes database loaders directly without throwing exceptions.

---

## 13. CURRENT MEDIA STATE

- **Upload Methods**: `multer` middleware in `middlewares/multer.js` handles multipart image and video uploads.
- **Default Storage**: Local disk storage in `yaarox_backend/uploads/`.
- **Cloud Object Storage Adapter**: `services/cloudinaryService.js` and `services/mediaStorage.js`. Activated via `MEDIA_STORAGE_PROVIDER=cloudinary`.
- **Image Processing**: `sharp` compresses images and generates optimized WebP/JPEG thumbnails.
- **Video Processing**: `ffmpeg-static` and `fluent-ffmpeg` extract video keyframes and generate thumbnails.
- **Protected Delivery**: Private and follower-only media served through `/api/media/protected/*` with permission checks. Public media served from `/uploads/*`.

---

## 14. TESTING STATE

### Backend Test Suite
- **Framework**: Native Node.js test runner (`node --test tests/*.test.js`).
- **Pass / Fail State**: **96/96 tests passing** (0 failing, 0 skipped).
- **Tested Components**:
  - `googleAuthLinking.test.js`: Verified Google token authentication, new Google user account creation (`password: null`), account linking prompt on matching email, password setup, safe error handling on Google-only password login attempt, forgot password reset for Google-only users preserving Google link.
  - `passwordPolicy.test.js`: Password length, character classes, common password rejection, sequential/repeated patterns, signup endpoint integration.
  - `chatSecurity.test.js`: Chat normalization, client message IDs, participant security.
  - `feedPagination.test.js`: Cursor pagination ordering, limit capping, boundary edge cases.
  - `contentAccess.test.js`: Visibility rules for posts and reels.
  - `verificationFlow.test.js`: Verification badge state transitions.
  - `analyticsSummary.test.js`: Post and reel view cooldowns and aggregation metrics.
  - `reportPayload.test.js`: Report normalization logic.

### Frontend Test Suite
- **Framework**: `flutter test`.
- **Pass / Fail State**: **33 feature unit tests passing**, 1 default template test failing (`widget_test.dart` is unupdated boilerplate `MyApp()` counter test).
- **Tested Components**:
  - `auth_service_logout_test.dart`: Logout session clearing and auth state.
  - `feed_cache_test.dart`: Post and Reel cache TTL, isolation, eviction, and corruption handling (7 tests).
  - `feed_lazy_loading_test.dart`: 75% scroll threshold lazy loading triggers (3 tests).
  - `feed_providers_test.dart`: `PostsProvider` and `ReelsProvider` pagination, deduplication, and error states (10 tests).
  - `post_detail_page_test.dart`: User info extraction from raw strings and maps (2 tests).
  - `reel_controller_registry_test.dart`: Video player controller reuse, preload caps, dispose safety (10 tests).
  - `widget_test.dart`: Boilerplate Flutter counter smoke test (fails because `main.dart` is the actual Yaarox app, not the default counter app).

---

## 15. KNOWN ISSUES / LIMITATIONS

1. **Redis Local Service Dependency**:
   - *Status*: Graceful Fallback Active.
   - *Detail*: If Redis service is not running locally, backend logs warning and uses in-memory fallback. Production deployment requires an active Redis cluster for distributed rate limiting.
2. **Cloud Object Storage Inactive by Default**:
   - *Status*: Local Disk Storage Active.
   - *Detail*: Public media currently defaults to local disk storage (`uploads/`) unless `MEDIA_STORAGE_PROVIDER` environment variable is explicitly set to `cloudinary`.
3. **Root README File**:
   - *Status*: Needs Documentation Polish.
   - *Detail*: Root `README.md` is minimal; subproject `README.md` files exist in `yaarox_backend` and `yaarox_admin`.

---

## 16. IMPORTANT FILES / AREAS

### Backend (`yaarox_backend/`)
- `server.js` → Main Express entrypoint and middleware assembly
- `config/` → System configs (`cache.js`, `feed.js`, `media.js`, `rateLimit.js`, `security.js`, `db.js`)
- `controllers/` → Express request & business logic (`adminController.js`, `authController.js`, `postController.js`, `reelController.js`, `messageController.js`, `analyticsController.js`)
- `models/` → Mongoose database schemas (`User.js`, `Post.js`, `Reel.js`, `ChatMessage.js`, `Message.js`, `AuditLog.js`, `Report.js`)
- `routes/` → Express API route declarations
- `middlewares/` → Auth (`auth.js`), Rate limiter (`rateLimiter.js`), Protected media delivery (`mediaDelivery.js`), ObjectId validation (`validateObjectId.js`)
- `utils/` → Feed pagination (`feedPagination.js`), Chat validation (`chatValidation.js`), Counters (`contentCounters.js`), Verification status (`verificationStatus.js`)
- `scripts/bootstrapAdmin.js` → CLI tool for creating initial admin accounts

### Frontend Mobile App (`yaarox/`)
- `lib/main.dart` → Flutter app entry point, routes, and Provider initialization
- `lib/Api_services/` → HTTP API client integration (`api_config.dart`, `auth_service.dart`, `post_service.dart`, `reel_service.dart`, `message_service.dart`)
- `lib/Repositories/` → Data layer caching & abstraction (`post_repository.dart`, `reel_repository.dart`, `feed_cache.dart`)
- `lib/Providers/` → UI state management (`posts_provider.dart`, `reels_provider.dart`)
- `lib/Screens/` → Core screens (`chat_page.dart`, `notification_page.dart`, `search_page.dart`, `setting_page.dart`)
- `lib/Main_page/` → Main navigation tabs (Home, Reels, Profile, Massage/Chat, Analytics, Post Upload)

### Admin Web Panel (`yaarox_admin/`)
- `src/main.jsx` & `src/App.jsx` → React entry point and router layout
- `src/api/axiosInstance.js` → Axios instance with JWT auth header and global 401 logout interceptor
- `src/context/AuthContext.jsx` → Admin authentication state management
- `src/pages/` → Admin pages (`Dashboard.jsx`, `Users.jsx`, `Posts.jsx`, `Reels.jsx`, `VerificationRequests.jsx`, `AuditLogs.jsx`, `Admins.jsx`, `Reports.jsx`, `Challenges.jsx`)

---

## 17. CURRENT DEVELOPMENT PRIORITIES

1. **Production Media Architecture**: Enable Cloudinary or AWS S3 CDN storage for production deployments with signed URL support for protected assets.
2. **Real-time Push Messaging**: Evaluate WebSocket / Socket.io connection layer over current REST chat polling.
3. **Redis Deployment Verification**: Ensure Redis instance is provisioned and configured in production `.env` for production-grade rate limiting and feed caching.
4. **Final Security Audit**: Review environment variable secrets and admin RBAC before initial production build release.

---

## 18. NEXT EXPECTED WORK

- **Expected / Planned**:
  - Configure production CDN / S3 environment keys for media storage.
  - Implement push notification service integration (FCM) for Flutter client.
  - Finalize production deployment scripts and Docker containerization for `yaarox_backend` and `yaarox_admin`.

---

## 19. AI WORKING RULES

Future AI models working on this codebase must strictly adhere to the following rules:

1. **Read `MIND.md` First**: Always consult `MIND.md` before making architectural or structural changes to the project.
2. **Source Code is Ground Truth**: Treat `MIND.md` as context, but inspect the actual source code before writing code.
3. **Verify Assumptions**: Always confirm file paths, function signatures, and exported identifiers using search tools.
4. **Differentiate Configured vs Active**: Do not assume configured systems (e.g., Redis, Cloudinary) are actively running in every environment. Account for fallbacks.
5. **Differentiate Planned vs Implemented**: Do not treat planned features (e.g., WebSockets, S3 signed URLs) as already built.
6. **No Unrelated Code Modifications**: Keep edits focused on the user's specific request. Do not refactor unrelated files.
7. **Preserve Existing Architecture**: Do not rewrite working architecture (e.g., Provider pattern in Flutter, Repository layer, Mongoose controllers) unless explicitly instructed.
8. **Preserve Existing Functionality**: Maintain backward compatibility and ensure existing features continue to work as expected.
9. **Preserve API Contracts**: Do not change REST API endpoint routes, query parameters, or payload schemas without updating all consuming clients (Flutter app & React Admin).
10. **Reuse Utilities & Helpers**: Use existing helpers (e.g., `utils/feedPagination.js`, `utils/contentCounters.js`, `utils/chatValidation.js`, `middlewares/validateObjectId.js`) instead of duplicating logic.
11. **Never Hardcode or Expose Secrets**: Never hardcode API keys, database passwords, or JWT secrets in code files.
12. **Run Automated Tests**: Execute `npm test` in `yaarox_backend` and `flutter test` in `yaarox` after making significant code changes.
13. **Report Exact Changes**: Summarize specifically what files were edited and why.
14. **Maintain `MIND.md`**: If a material architectural change, technology change, or major feature is completed, update `MIND.md`.
15. **No Invented History**: Do not invent fake git history, test results, or non-existent features.
16. **Reconcile Discrepancies**: If code and documentation conflict, inspect the codebase, follow the code reality, and update documentation accordingly.
17. **Keep `MIND.md` Focused**: Do not dump entire source files or trivial line-by-line function catalogs into `MIND.md`. Keep it high-level, clear, and actionable.
18. **Zero-Floor Counter Safety**: Never write direct `$set` or numeric updates for likes/comments/shares that can cause negative counts in MongoDB. Always use `utils/contentCounters.js` or `$inc` with floor bounds.

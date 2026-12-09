# ReceiptScan Basic Admin Foundation

Scope: Steps 9.1-9.9. Login, dashboard statistics, bounded user search/list and confirmed activation/deactivation.

## Structure
- index.html / dashboard.html: login and protected shell
- css/style.css: responsive teal/white styles
- js/config.js: trusted API URL and Firebase Web client configuration
- js/firebase-config.js: pinned Firebase SDK/session persistence
- js/auth.js: reusable login, monitoring and logout
- js/login.js / js/dashboard.js: page lifecycle and authorization guards
- js/api.js: authenticated API functions
- test-api.mjs: mocked browser API verification
Legacy root style.css/script.js remain preserved but are no longer loaded.

## Firebase Web configuration

The portal uses the Web App configuration in js/config.js for receiptscan-13a34. To update it in the future, copy the Web SDK configuration from Firebase Console → Project settings → General → Your apps.

Confirm that Email/Password is enabled in Firebase Authentication. Add localhost to Authorized domains if required for local development, and configure the hosting domain when deploying. Serve the portal over HTTP locally. Keep service account files and other backend credentials outside admin-web.

Client config is different from private service credentials. Firebase modular CDN 13.4.0 is pinned, with only app/auth modules:
https://firebase.google.com/docs/web/alt-setup
https://firebase.google.com/docs/auth/web/start

## Dedicated administrator setup: trusted manual action
1. Create/select a dedicated email/password account in this project's Firebase Authentication. Never hardcode its password.
2. Verify the email through the existing mobile verification workflow. Sign into mobile after verification so the existing bootstrap creates users/{AUTH_UID}.
3. Alternatively create the corresponding profile through a trusted Console process: document ID must equal Auth UID; fields uid, fullName, email, role, status, createdAt, updatedAt (timestamps).
4. In Firestore Console, explicitly set that dedicated profile's role to admin and status to active. No code automatically promotes accounts.
5. Sign into the Web portal. GET /api/admin/me must authorize before the protected shell appears.
6. Remove access through a trusted Firestore role/status change when appropriate.

Firestore role is authoritative, not a browser/localStorage value or a custom admin claim. Existing claims are not changed. New normal profiles always receive role=user; profile APIs reject extra fields and cannot set role/status. No public admin registration or frontend role editor exists.

## Launch
If backend is already running, restart its existing terminal to load changed routes; do not start a duplicate:

    cd C:UsersAsyrafDocumentsReceiptScanackend
    node server.js

In another terminal, serve ONLY admin-web, never the workspace/backend directory:

    cd C:\Users\Asyraf\Documents\ReceiptScan\admin-web
    python -m http.server 5500 --bind 127.0.0.1

Open http://localhost:5500/index.html . API is http://localhost:3000, not Android's 10.0.2.2. Future deployment must use HTTPS and trusted config. No deployment was performed.

## APIs and scopes
Every /api/admin request applies verifyToken -> requireVerifiedEmail -> requireActiveAccount -> requireAdmin. requireAdmin reads users/{uid} each time. Legacy GET /api/admin/test remains protected by the updated authorization.

- GET /api/admin/me: uid/fullName/email/role/status.
- GET /api/admin/stats: data.totalUsers, activeUsers, inactiveUsers count only role=user profiles. Admins are excluded consistently. totalReceipts counts all receipt documents. Firestore count aggregation avoids downloading receipt documents. Separate counts are not an atomic snapshot. Legacy profiles without role=user are excluded; a legacy unknown status contributes to totalUsers but neither activeUsers nor inactiveUsers.
- GET /api/admin/users?search=...&limit=50&cursor=UID: role=user only, ordered by document ID. Limit 1-100 scanned profiles/page, default 50. Returns users, scannedCount, nextCursor, searchScope=page.
- PATCH /api/admin/users/:uid/status: JSON containing ONLY status=active or inactive. Transaction rechecks current actor role/status and target existence/role. Self, other admin and unknown-role targets are denied. Same-status requests are safe no-ops. Only status/updatedAt change.

Search is case-insensitive fullName/email substring matching WITHIN each bounded page. Empty matches do not mean no matches exist on later pages. Follow nextCursor with the same search until null. Batch 2 should debounce, reset cursor on search change and clearly label page scope. No unrestricted scan per keystroke. Real Firestore indexes/performance remain unverified.

Inactive Firestore status does NOT disable Firebase Authentication sign-in or revoke tokens. It blocks protected receipt/expense APIs through the existing middleware; profile GET/PUT now also enforce active status. Profile POST stays available for bootstrap, cannot reactivate an existing document and defaults new profiles to user.

## Browser safety
Firebase browserSessionPersistence; no manual token/password localStorage. Backend validates admin access after login and on every protected request. Auth generation checks suppress old-user responses. DOM uses textContent.
API uses a fixed configured origin, encoded paths/queries, redirect:error, cache:no-store, credentials:omit and 15-second timeout. No browser Firestore/Storage operations. No automatic mutation retries; reload status after uncertain PATCH outcome.

## CORS and remaining security limits
Optional exact-origin allowlist:

    CORS_ALLOWED_ORIGINS=http://localhost:5500,http://127.0.0.1:5500

Set NODE_ENV=production and actual HTTPS origins before deployment. With no allowlist, development retains broad CORS for local compatibility; production denies cross-origin browser access. No-Origin clients such as mobile still require tokens/account checks. CORS is not authorization.

No Firestore/Storage rules files were found locally; effective deployed rules/IAM are UNVERIFIED. Project owners must verify client rules cannot write role/status directly. This task does not change or claim to secure unseen deployed rules. Source/mocks do not fully establish cross-user security. Normal in-flight authorization races remain; status transactions recheck the actor.

## Verification and readiness
Local mocks:
- node backend/test-admin.js
- node admin-web/test-api.mjs
Existing parser, validator and expense scripts are pure local tests. Syntax checks do not run cloud/CDN code.

DEFERRED: real Firebase Web login, dedicated verified admin setup, two-account authorization, real aggregation/pagination/status transactions, browser CORS and effective rules/IAM.
No real user role/status was changed, no private receipt/image fetched and no cloud-dependent test script executed.

Batch 2 UI implementation is complete. End-to-end sign-in requires a dedicated account with verified email and an active admin profile. No user deletion, password change, role editor, receipt inspector, export or advanced analytics was implemented.

## Results recorded on 10 December 2026
- PASS: Backend syntax checks, 33 JavaScript files excluding node_modules.
- PASS: Frontend ESM syntax checks, 7 modules/test files.
- PASS: Admin backend mock assertions, 34.
- PASS: Browser API mocked scenarios, 5.
- PASS: Existing parser 5/5, update validator 6/6, expense 10/10, dashboard consistency 14 assertions.
- REVIEWED: Router middleware order, profile GET/PUT active restriction, CORS and static frontend structure.
- DEFERRED: Browser rendering, CDN loading and real Firebase/Firestore authorization/status operations.
Flutter files were not modified; Flutter runtime tests were not repeated in this admin foundation batch.

## Batch 2 usage and verification
Statistics load only after /api/admin/me succeeds. Dashboard and Users switch within one page. Users load lazily, 50 scanned profiles/page. Previous/Next preserves search; new search is debounced 400ms and resets pagination. Status filtering is local to the loaded page.
Activate/Deactivate opens a keyboard-accessible dialog with Cancel focused. Only Confirm sends PATCH. Controls lock during the operation, and the backend checks authoritative permissions. Confirmed PATCH feedback remains separate from refresh errors. Ambiguous outcomes trigger a GET and never automatic PATCH retry. A target stays mutation-blocked until authoritative retrieval includes it.
Logout/session changes clear UI and invalidate pending responses. Back-forward cache restoration reloads authorization. Recoverable same-query failures retain data with stale guidance; new search clears old query rows.
Modified: index.html, dashboard.html, css/style.css, js/login.js, js/dashboard.js, js/api.js, README.md. Added js/user-view.js and test-dashboard.mjs. Backend/mobile production code unchanged.
Run node admin-web/test-dashboard.mjs from project root. Its lightweight fake DOM checks safe text, confirm/cancel, stats, debounce, stale responses, refresh failures and logout; it is not browser rendering.
Firebase Web client configuration is installed. No real user status was changed. Actual Firebase login, browser layout, cloud pagination/status operations and authorization runtime tests remain DEFERRED.

Batch 2 verification: frontend syntax checks passed for 9 modules/test files; HTML duplicate-ID checks passed for login/dashboard. Mock dashboard covers safe DOM rendering, confirm/cancel, PATCH refresh, local status filter, search debounce, stale user responses, recoverable refresh failures, late statistics after PATCH and logout. Existing API mocks (5 scenarios) and backend admin mocks (34 assertions) also passed.
Statistics requests already in flight at a confirmed or uncertain PATCH are invalidated before fresh counts are requested, so an older count cannot overwrite newer results.

## Batch 3 session review
See ../documentation/phase_9_integration_report.md for verification and deferred tests.
Logout is deduplicated, clears UI first and supports retry on failure; authorization denial no longer redirects on failed sign-out. Temporary network errors do not force logout. Firebase initialization waits for restored auth and requires the intended project ID.
Additional local tests: node admin-web/test-session.mjs. Dashboard mocks include logout failure/duplicate submission, pending response suppression and persisted pageshow handling.
Real administrator sign-in still requires the account setup above. No cloud account status or role was changed.

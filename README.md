<div align="center">
  <img src="mobile_app/assets/branding/app_icon.png" alt="ReceiptScann logo" width="120" />
  <h1>ReceiptScann</h1>
  <p><strong>Scan receipts. Track expenses. Manage smarter.</strong></p>
  <p>A cloud-based receipt scanning and personal expense management application.</p>
  <p>
    <img src="https://img.shields.io/badge/Release-v1.0.1-0F766E" alt="Release v1.0.1" />
    <img src="https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white" alt="Android" />
    <img src="https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/Firebase-DD2C00?logo=firebase&logoColor=white" alt="Firebase" />
    <img src="https://img.shields.io/badge/Google%20Cloud-4285F4?logo=googlecloud&logoColor=white" alt="Google Cloud" />
  </p>
  <p><a href="https://github.com/zasyxmi/ReceiptScann/releases/tag/v1.0.1"><strong>Download Android APK</strong></a> · <a href="https://receiptscan-13a34.web.app/">Admin Portal</a></p>
  <p>University Project · Developed by Asyraf (zasyxmi)</p>
</div>

---

## Overview

ReceiptScann helps users digitize paper receipts and monitor their daily spending in Malaysian ringgit (MYR). Using Optical Character Recognition (OCR), the application extracts receipt information from a photo and allows users to review it before saving.

Users can also record expenses manually, organize receipt history and visualize spending patterns. A separate web-based administrator portal supports account management and system monitoring.

## Key Features

| Feature | Description |
| :--- | :--- |
| Secure Authentication | Register, sign in with email or Google, verify email, reset passwords and manage a profile. |
| Smart Receipt Scanner | Capture a receipt or select an image from the gallery and extract information using Google Cloud Vision OCR. |
| Receipt Review | Confirm or correct the merchant, date, total amount and category before saving. |
| Receipt Management | Add manual receipts, view details and original images, edit records and delete unwanted receipts. |
| Search and Filters | Find receipts by merchant, category or month and sort by receipt date. |
| Expense Dashboard | View spending totals, receipt counts, average expenses and recent receipts. |
| Expense Analytics | Explore category breakdowns, monthly spending and six-month trends. |
| Administrator Portal | Monitor system counts, search user accounts and activate or deactivate normal users. |

## Application Screenshots

<!-- Screenshot placeholders: replace each italic placeholder with its commented img tag after adding the matching file. Keep the relative paths unchanged. -->

### Authentication

<table>
  <tr>
    <th width="33%">Login</th>
    <th width="33%">Registration</th>
    <th width="33%">Email Verification</th>
  </tr>
  <tr>
    <td align="center"><em>Screenshot to be added</em><!-- <img src="screenshots/mobile/01_login.png" width="230" alt="Login screen" /> --></td>
    <td align="center"><em>Screenshot to be added</em><!-- <img src="screenshots/mobile/02_register.png" width="230" alt="Registration screen" /> --></td>
    <td align="center"><em>Screenshot to be added</em><!-- <img src="screenshots/mobile/03_email_verification.png" width="230" alt="Email verification screen" /> --></td>
  </tr>
</table>

### Dashboard and Analytics

<table>
  <tr>
    <th width="33%">Home Dashboard</th>
    <th width="33%">Expense Analytics</th>
    <th width="33%">User Profile</th>
  </tr>
  <tr>
    <td align="center"><em>Screenshot to be added</em><!-- <img src="screenshots/mobile/04_home_dashboard.png" width="230" alt="Home dashboard" /> --></td>
    <td align="center"><em>Screenshot to be added</em><!-- <img src="screenshots/mobile/05_analytics.png" width="230" alt="Expense analytics" /> --></td>
    <td align="center"><em>Screenshot to be added</em><!-- <img src="screenshots/mobile/06_profile.png" width="230" alt="User profile" /> --></td>
  </tr>
</table>

### Receipt Scanning and OCR

<table>
  <tr>
    <th width="33%">Receipt Scanner</th>
    <th width="33%">Image Preview</th>
    <th width="33%">OCR Review</th>
  </tr>
  <tr>
    <td align="center"><em>Screenshot to be added</em><!-- <img src="screenshots/mobile/07_scan_receipt.png" width="230" alt="Receipt scanner" /> --></td>
    <td align="center"><em>Screenshot to be added</em><!-- <img src="screenshots/mobile/08_image_preview.png" width="230" alt="Receipt image preview" /> --></td>
    <td align="center"><em>Screenshot to be added</em><!-- <img src="screenshots/mobile/09_ocr_review.png" width="230" alt="OCR review form" /> --></td>
  </tr>
</table>

### Receipt Management

<table>
  <tr>
    <th width="33%">Manual Entry</th>
    <th width="33%">Receipt History</th>
    <th width="33%">Receipt Details</th>
  </tr>
  <tr>
    <td align="center"><em>Screenshot to be added</em><!-- <img src="screenshots/mobile/10_manual_entry.png" width="230" alt="Manual receipt entry" /> --></td>
    <td align="center"><em>Screenshot to be added</em><!-- <img src="screenshots/mobile/11_receipt_history.png" width="230" alt="Receipt history" /> --></td>
    <td align="center"><em>Screenshot to be added</em><!-- <img src="screenshots/mobile/12_receipt_details.png" width="230" alt="Receipt details" /> --></td>
  </tr>
</table>

### Web Administrator Portal

| Administrator Login | Administrator Dashboard |
| :---: | :---: |
| *Screenshot to be added* <!-- <img src="screenshots/admin/01_admin_login.png" width="450" alt="Administrator login" /> --> | *Screenshot to be added* <!-- <img src="screenshots/admin/02_admin_dashboard.png" width="450" alt="Administrator dashboard" /> --> |

> Use demonstration accounts and sample receipts when capturing screenshots. Do not expose personal information.

## How It Works

```mermaid
flowchart LR
    A[Capture or select receipt] --> B[Cloud Vision OCR]
    B --> C[Review extracted fields]
    C --> D[Save receipt]
    E[Manual entry] --> D
    D --> F[View history and analytics]
```

The OCR feature proposes receipt information, rather than saving it automatically. Users remain in control of the final saved record.

## Technology Stack

| Layer | Technology |
| :--- | :--- |
| Mobile application | Flutter, Dart, Android |
| Backend API | Node.js 24, Express.js 5, Firebase Admin SDK |
| Authentication | Firebase Authentication, Google Sign-In |
| Database | Cloud Firestore |
| Image storage | Cloud Storage for Firebase |
| Optical character recognition | Google Cloud Vision API |
| Administrator website | HTML, CSS, JavaScript |
| Cloud deployment | Google Cloud Run, Firebase Hosting |
| Version control | Git, GitHub |

## System Architecture

```mermaid
flowchart TD
    M[Flutter Android App]
    W[Admin Web Portal]
    H[Firebase Hosting] --> W
    M --> A[Firebase Authentication]
    W --> A
    M -->|HTTPS and ID token| R[Express REST API on Cloud Run]
    W -->|HTTPS and ID token| R
    R -->|Verify identity| A
    R --> F[(Cloud Firestore)]
    R --> S[(Private Cloud Storage)]
    R --> V[Google Cloud Vision OCR]
```

Both clients authenticate using Firebase and communicate with the REST API over HTTPS. The backend handles authorization, receipt processing, storage and expense calculations. The Android app does not require a locally running backend when connected to the deployed API.

## Project Structure

```text
ReceiptScann/
├── mobile_app/       # Flutter Android application
├── backend/          # Node.js and Express REST API
├── admin-web/        # Web administrator portal
├── documentation/    # Project reports (when added)
├── screenshots/      # Application screenshots (when added)
├── release/          # Local APK files (not committed)
├── firebase.json     # Firebase Hosting configuration
├── .gitignore
└── README.md
```

## Database Overview

| Collection or storage path | Purpose |
| :--- | :--- |
| `users/{uid}` | User profile, email, role, account status and timestamps. |
| `receipts/{receiptId}` | Owner UID, merchant, date, amount, currency, category, notes, source, image path, OCR text and timestamps. |
| `receipts/{uid}/{imageId}.{ext}` | Private receipt images in Cloud Storage. |

Expense summaries are calculated from saved receipt records. The current application uses MYR and receipt-level totals.

## REST API Overview

**Cloud API:** [Service health endpoint](https://receiptscan-backend-269411945269.asia-southeast1.run.app/api/health)

| Method | Endpoint | Purpose |
| :--- | :--- | :--- |
| GET | `/api/health` | Service health |
| GET | `/api/auth/me`, `/api/auth/verified` | Authentication and verification |
| GET, POST, PUT | `/api/users/profile` | User profile management |
| POST | `/api/receipts/scan` | Extract receipt data using OCR |
| POST | `/api/receipts/scanned` | Save a reviewed scanned receipt |
| GET, POST | `/api/receipts` | List or create receipts |
| GET, PUT, DELETE | `/api/receipts/:id` | View, edit or delete a receipt |
| GET | `/api/receipts/:id/image` | Retrieve a private receipt image |
| GET | `/api/expenses/summary` | Expense statistics and trends |
| GET | `/api/admin/me`, `/api/admin/stats` | Administrator access and system statistics |
| GET | `/api/admin/users` | List and search user accounts |
| PATCH | `/api/admin/users/:uid/status` | Activate or deactivate a user |

Protected endpoints require a Firebase ID token in the `Authorization: Bearer <token>` header.

## Security and Privacy

- Firebase ID token verification and verified-email requirements for protected receipt operations.
- Account status and receipt ownership checks on the backend.
- Role-based access control for administrator operations.
- Private receipt images served through authenticated API requests.
- HTTPS, rate limiting, upload size limits, file signature checks and restricted production CORS configuration.
- Cloud credentials supplied through Application Default Credentials rather than committed service account keys.

## Installation

### Option A — Install the Android APK

1. Visit [GitHub Releases — v1.0.1](https://github.com/zasyxmi/ReceiptScann/releases/tag/v1.0.1).
2. Download `ReceiptScann-v1.0.1.apk`.
3. Open the APK on an Android device and allow installation from the selected source if prompted.
4. Install the application and register or sign in. Disable the installation permission afterwards if no longer needed.

**Requirements:** Android 7.0 (API 24) or later, an internet connection and access to the APK. This GitHub repository is private, so downloading from GitHub requires repository access. No source code, Flutter SDK or local backend is needed for APK users.

### Option B — Run the Flutter App Locally (Recommended for Developers)

**Prerequisites:** Git, Flutter SDK compatible with Dart `^3.13.5`, Android Studio or Android SDK tools, Android SDK Platform 36, Java 17-compatible Gradle environment and an Android emulator or device.

Clone the repository in PowerShell:

```powershell
git clone https://github.com/zasyxmi/ReceiptScann.git
cd ReceiptScann\mobile_app
flutter doctor
flutter pub get
```

Start an Android emulator and run:

```powershell
flutter devices
flutter run --dart-define=API_BASE_URL=https://receiptscan-backend-269411945269.asia-southeast1.run.app
```

If multiple devices are connected, add `-d <device-id>` to the command. This connects the local Flutter application to the deployed cloud backend. No Node.js server or Google Cloud CLI is required for this option.

Google Sign-In on a separately signed development build may require the project owner to register its signing certificate fingerprint in Firebase.

### Option C — Run the Backend Locally

For authorized backend developers only. Requires Node.js 24, npm, Google Cloud CLI and an approved cloud identity with appropriate IAM permissions.

From the repository root, open a PowerShell terminal:

```powershell
cd backend
npm ci
gcloud auth application-default login
$env:NODE_ENV = 'development'
$env:GOOGLE_CLOUD_PROJECT = 'receiptscan-13a34'
$env:STORAGE_BUCKET = 'receiptscan-13a34.firebasestorage.app'
$env:PORT = '3000'
$env:CORS_ALLOWED_ORIGINS = 'http://localhost:5500,http://127.0.0.1:5500'
npm start
```

In another terminal, from the repository root:

```powershell
cd mobile_app
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

The address `10.0.2.2` is for an Android emulator. This configuration still uses the project's cloud resources; it is not an offline or isolated development environment. Do not share private credentials or run changes against production data without authorization.

## Administrator Portal

**URL:** [ReceiptScann Admin Portal](https://receiptscan-13a34.web.app/)

The portal provides system-wide user and receipt counts, user search, status filtering and account activation or deactivation. Access is restricted to verified, active administrator accounts. There is no public administrator registration.

The portal is hosted separately from the mobile app and may be disabled without stopping the mobile API. For local web development, refer to [admin-web/README.md](admin-web/README.md).

## Current Release

| Item | Details |
| :--- | :--- |
| Version | v1.0.1 |
| Platform | Android |
| APK | `ReceiptScann-v1.0.1.apk` |
| Release highlights | Custom application name, launcher icon and updated in-app branding |
| Download | [GitHub Releases](https://github.com/zasyxmi/ReceiptScann/releases/tag/v1.0.1) |

## Limitations and Future Improvements

OCR accuracy depends on image quality and receipt layout. The current application requires internet connectivity, supports MYR and receipt-level totals, and is designed for personal expense volumes. Planned improvements include offline drafts, itemized receipt expenses, more efficient pagination and managed Android release signing. The current release build uses debug signing and is intended for project demonstration, not store distribution.

---

<div align="center">
  <strong>ReceiptScann</strong><br />
  Developed by <a href="https://github.com/zasyxmi">Asyraf (zasyxmi)</a> · University Project<br />
  <a href="https://github.com/zasyxmi/ReceiptScann">Source Code</a> · <a href="https://github.com/zasyxmi/ReceiptScann/releases">Releases</a>
</div>

# CareLink — Healthcare Management Application

Developed by: Jaima Islam sadia

Student ID: 2322124042

Course: CSE327 — Software Engineering

Platform: Android mobile application and web admin portal

CareLink is a healthcare application that brings common patient services into one place. Patients can register, find doctors, book appointments, shop for medicines, manage medication reminders, book diagnostic tests, view laboratory reports, manage a family health hub, call emergency contacts and use a voice-enabled AI health assistant. Administrators review every request in a web portal and send replies, reports and meeting links back to the patient app.

The mobile application is built with Flutter and Dart. Django REST Framework provides the backend API, and PostgreSQL stores the data using a Supabase database connection. The backend is deployed on Render.

**Course:** CSE327 — Software Engineering  
**Platform:** Android mobile application, web admin portal and Django backend  
**Development environment:** Visual Studio Code, Python, Flutter and Android SDK

## Table of Contents

- [Features](#features)
- [Technology Stack](#technology-stack)
- [System Architecture](#system-architecture)
- [Project Structure](#project-structure)
- [Installation and Setup](#installation-and-setup)
- [Build and Install the APK](#build-and-install-the-apk)
- [Deploy the Backend on Render](#deploy-the-backend-on-render)
- [Database](#database)
- [API Endpoints](#api-endpoints)
- [Tests](#tests)
- [Troubleshooting](#troubleshooting)
- [Security and Current Limitations](#security-and-current-limitations)

## Features

### Patient application

| Feature | Description |
| --- | --- |
| Registration and login | Patients register with their health details and accept a data-use notice. Login accepts the username or email. A one-time recovery code is issued for password reset. Sessions are kept on the device in secure storage. |
| Patient dashboard | Shows height, weight, BMI and age, with quick access to every service. |
| Patient profile | Update profile photo, date of birth, height, weight, phone number, gender and blood group. Change password. View appointment and prescription history. |
| Family Care Hub | Add family members, record their phone number and mark them as emergency contacts. **Profile mode** switches the whole app to a family member's profile, so appointments, orders, medicines and AI requests can be made on their behalf. Return to the main profile at any time. |
| Emergency Help | A red call button in the app header and an **Emergency Help** section on the home screen. The page lists 999 and every family emergency contact. Tapping a contact calls it directly. |
| Doctor appointments | Search and filter doctors, choose a consultation type (in person or video) and a weekly time slot, and send an appointment request. The doctor's reply, status and meeting link come back from the admin portal. |
| Medicine shopping | Browse by category, search products, view details, add items to a cart and submit orders. Product photos load quickly from a cached, resized image service. |
| Personal medication | Add, edit and remove personal medicines, manage dose schedules and receive local reminders on the phone. |
| Prescription upload | Upload a prescription image. Gemini extracts the medicines, the app matches them with the Bangladesh medicine catalogue, and the patient reviews the result before saving. The original file is stored privately. |
| Medical documents | Prescriptions and lab reports uploaded by the patient are kept in a private document list and can be opened in the app. |
| Diagnostic services | Browse tests and diagnostic centers, choose a weekly slot and select center visit or home collection where available. |
| Laboratory reports | View booking status and open or download available PDF reports. |
| Cart and checkout | Separate medicine and laboratory carts with a common checkout screen and receipt cards. |
| Notifications | Order, appointment, laboratory and prescription updates sent by the admin portal. A red indicator shows unread items and cart contents. |
| AI health assistant | Ask health questions in English or Bangla by typing or speaking, attach images, and keep conversation history. The chat does not reset when you switch tabs. |
| Book and order from the AI chat | The assistant can **book a doctor appointment**, **book a lab test** and **add medicines to the medicine cart** from the conversation. Say or tap *book* and *confirm*, and it does the step. Receipt cards appear in the chat. See [AI assistant actions](#ai-assistant-actions). |
| Voice commands and dictation | Speak your message instead of typing. The microphone keeps listening through short pauses and understands replies such as "the second one", "Saturday at 5 PM", "confirm" and "cancel", in English and Bangla. |
| Voice-over (read aloud) | The assistant can read its replies aloud: a speaker button on every reply, and an **auto-read** switch that reads each new reply. Bangla text is read with a Bangla voice. See [Voice-over and voice commands](#voice-over-and-voice-commands). |

### AI assistant actions

The assistant does not only answer: it carries out the step the patient asks for, using the same safe APIs as the rest of the app. The model may only choose between options that the server shows from the live catalogue. It never invents a doctor, price, time slot or ID.

| Patient says or taps | What the assistant does |
| --- | --- |
| Describes symptoms, for example "I have chest pain and a cough" | Replies in the patient's language, suggests the right specialty or lab test and offers to show matching doctors. |
| "Yes, show doctors" / "Book Dr. Anita" | Shows doctor cards with their weekly schedules. The patient picks a doctor and a weekday and time (by tap, text or voice, for example "Saturday at 5 PM" or "the second one"). |
| "Confirm" (doctor) | Shows **Confirm booking & proceed to payment**. The appointment request is created and sent to the admin portal. A receipt card is shown in the chat after payment selection. |
| "Change schedule" / "Cancel" | Goes back to the schedule choice, or cancels the selection. Nothing is booked. |
| "Book a CBC test" / "I need a blood sugar test" | Finds the test, shows the diagnostic centers with their fees, asks for **center visit or home collection** (and the collection address), then the weekly slot. |
| "Confirm" (lab test) | **Confirm & add to lab cart**. The next future date for the chosen weekday is calculated in Bangladesh time. The patient finishes in the lab cart and checkout. |
| "Add napa to my cart" / "I need paracetamol" | Matches the medicine in the shop catalogue (and shows *No exact catalogue match* when there is none), asks for the quantity and offers **Confirm & add to medicine cart**. The patient finishes in the medicine cart and checkout. |
| Attaches a prescription photo | Classifies the image as a prescription or lab report, extracts the medicines, shows a prescription card for review and offers **Upload prescription** to save it. |
| "Call 999" / "call an ambulance" / "nine nine nine" | Calls 999 at once (see the Android note below). |
| Severe symptoms (not breathing, heavy bleeding, chest pain with collapse) | For a **critical** emergency the app starts the 999 call straight away. For an **urgent** one it shows an emergency panel with 999 and the family emergency numbers, each one tap to call. |
| "Cancel" / "no" / "not now" | Stops the current flow without changing any record. |

Other behavior:

- **Payment choices** in the chat are *Pay later*, *E-Wallet* (bKash, Nagad, Rocket) and *Card*. They are recorded only. No money is transferred.
- The assistant understands natural replies ("yes show me", "the second one", "number two please", "book it", Bangla ordinals such as "দ্বিতীয়টা") and slightly misheard words, so a patient does not need to repeat a request.
- Every action uses the logged-in profile. In **profile mode** the booking, order or cart belongs to the family member whose profile is active.
- Conversations are saved, listed in **Chat history** and can be reopened or deleted. Switching tabs does not start a new chat.
- Typing and tapping can be mixed freely in the same conversation.
- AI answers are guidance, not a diagnosis.

### Voice-over and voice commands

CareLink works hands-free. Voice runs on the phone's own speech engines, so the Gemini key is never used for voice.

**Voice-over (read aloud)**

| Feature | Description |
| --- | --- |
| Speaker button | Every assistant reply has a speaker button. Tap it to hear the reply, tap it again to stop. |
| Auto-read switch | Turn on **auto-read** and every new assistant reply is spoken as soon as it arrives. Turn it off to stop reading at once. |
| Natural speech | Before speaking, the text is cleaned: emojis and markdown symbols are removed, links become "the link on screen", `17:00` becomes "5 PM", `1+0+1` becomes "morning and night", `৳500` becomes "500 taka", `Dr.` becomes "Doctor", `mg` becomes "milligrams", `tab` becomes "tablet". |
| Language | English and Bangla are detected from the text itself, and a matching voice (Bangladesh, India, UK or US English; Bangla) is chosen for each part. |
| Long replies | Replies are read sentence by sentence, so nothing is cut off, and a new reply or a stop request interrupts cleanly. |
| No overlap | The voice-over pauses while the microphone is listening, so the app never hears itself. |

**Voice input (dictation and commands)**

| Feature | Description |
| --- | --- |
| Continuous dictation | Android ends a recognition session after about a second of silence. CareLink restarts it and **appends** the new words, so a short pause does not erase or replace what was already heard. |
| End of turn | The turn ends when the patient taps the mic again, after about 3.5 seconds of silence, or after 2 minutes. *Send voice* sends the dictated text. |
| Listening animation | The microphone button shows the live sound level. |
| Accuracy | The recognizer's guesses are matched against CareLink's own words (doctor names, specialties, lab tests, medicines and commands such as book, confirm, cancel, slot), so "Anita Mariam" is corrected to the real doctor name. |
| Languages | English and Bangla recognition. The app picks the best installed language pack. |
| Voice commands | "Confirm", "cancel", "change schedule", "the first one", "Saturday at 4 PM", "yes show doctors", "add to cart" and "call 999" all work by voice, exactly as by typing or tapping. |
| Emergency by voice | "Call 999", "call an ambulance" and Bangla equivalents work at once and end dictation immediately. A phrase that only *sounds* like 999 asks for confirmation instead of calling, so a misheard word never starts a call. |

Requirements: the microphone permission, a speech recognition service (Google) and, for Bangla, the Bangla voice and recognition language packs installed on the phone. If voice input is unavailable the chat shows a message and typing still works.

### Emergency calling

The red call button (header), the **Emergency Help** page and the AI emergency panel share one calling path. Family numbers are called directly. For 999, the app tries a direct call first.

> **Android limitation:** Android does not allow third-party apps to place emergency calls on their own. On most phones the system opens the dialer with 999 already filled in, and the patient presses the green call button. Family numbers ring immediately.

### Admin portal and admin app

Administrators sign in with a Django account that is a staff member or superuser. The same account type can log in to the web portal at `/portal/` or to the admin screen of the Flutter app.

| Section | Description |
| --- | --- |
| Overview | Counts of pending appointments, lab bookings, medicine orders and prescriptions, with the latest requests. |
| Appointments | Review a request, change its status (confirm, decline, complete or cancel), add a message and a meeting link for video visits. |
| Lab bookings | Review requests, change their status and send the PDF report to the patient. |
| Medicine orders | Review an order and update its status. |
| Prescriptions | Review uploaded prescriptions and reply to the patient. |
| Doctors and schedules | Edit fees, activate or deactivate doctors, and manage each doctor's weekly slots. |
| Medicine stock | Change prices and mark medicines in or out of stock. |
| Patients | List patient accounts. |
| Manage data | Create, edit and delete doctors, slots, medicine categories, medicines, lab tests, diagnostic centers, lab prices and lab weekly slots. Permissions follow the Django account's permissions. |

Every status change or message is saved as a request update and shows in the patient's notifications and on the matching request card in the app.

### Weekly Appointment Scheduling

Doctor and diagnostic schedules use weekdays and times, not calendar dates. For diagnostic tests, the backend calculates the next future date using Bangladesh time (UTC+06:00). If the selected time has already passed today, the next occurrence is in the following week. The actual date is retained in the cart, booking and receipt. Available times depend on the schedule and capacity stored for the selected test and diagnostic center.

### Speed

- The medicine, doctor and lab catalogues are cached on the server and on the phone.
- Medicine photos are stored only in `carelink_backend/media/medicine`. The server returns a resized WebP image (`?w=` parameter) with an ETag, and the app keeps the images on disk.
- The login token lookup and the notification check are cached for a short time.
- The database connection pool is kept small so the Supabase pooler limit is never exceeded.
- `/api/health/` reports database latency for uptime monitors.

## Technology Stack

| Component | Technology |
| --- | --- |
| Mobile frontend | Flutter, Dart, Material 3 |
| Admin portal | Django template with HTML, CSS and JavaScript |
| Backend | Python 3.12 or newer, Django 6.1 |
| REST API | Django REST Framework |
| Production server | Gunicorn, WhiteNoise, deployed on Render |
| Database | PostgreSQL (Supabase) with psycopg 3 and a connection pool |
| AI integration | Google Gemini API, Google Gen AI SDK |
| Image handling | Image Picker, Pillow |
| Voice | speech_to_text, flutter_tts |
| Calling | flutter_phone_direct_caller, url_launcher |
| Secure storage | flutter_secure_storage |
| Medication notifications | Flutter Local Notifications, Timezone, Flutter Timezone |
| Communication | HTTP, JSON, multipart file uploads |
| Development tools | VS Code, Android SDK, ADB |

## System Architecture

```mermaid
flowchart TD
    A[Patient / Android app] --> B[Flutter pages and widgets]
    B --> C[Dart API services]
    C -->|HTTPS / JSON / multipart| D[Django REST API on Render]
    P[Admin / web portal and admin app] -->|HTTPS| D
    D --> E[Healthcare application modules]
    E --> F[(PostgreSQL / Supabase)]
    E --> G[Gemini API]
    E --> H[Medicine images in media/medicine]
    E --> R[Request updates to patient]
    R --> B
    B --> I[Local medication notifications]
    B --> J[Phone dialer and voice engines]
```

The frontend handles the user interface, navigation and API requests. The backend validates requests, applies business rules, manages bookings and stores data. The admin portal and the patient app use the same API. Gemini is called from the backend for AI chat and prescription extraction, so the API key is never inside the app.

## Project Structure

```text
CareLink_Flutter-Dart-_Django_HealthCare_App/
├── README.md
└── carelink/
    ├── carelink_backend/
    │   ├── manage.py                 # Django command-line entry point
    │   ├── requirements.txt          # Python packages
    │   ├── gunicorn.conf.py          # Production server settings (Render)
    │   ├── .env                      # Private local configuration (never commit)
    │   ├── .env.example              # Template for .env
    │   ├── config/                   # Settings, main URLs, health check, caches, admin APIs, notifications
    │   ├── patients/                 # Accounts, login sessions, profile, family hub, emergency contacts, documents
    │   ├── ai_assistant/             # Gemini chat, language understanding, actions, conversation history
    │   ├── doctors/                  # Doctors, weekly slots and appointments
    │   │   └── api/                  # Doctor listing and booking views
    │   ├── labs/                     # Tests, centers, carts, bookings and reports
    │   │   ├── management/commands/  # seed_labs command
    │   │   └── scheduling.py         # Next appointment date calculation
    │   ├── medication/               # Personal medicines and prescription processing
    │   │   ├── data/                 # Bangladesh medicine catalogue CSV
    │   │   ├── services/             # AI extraction and catalogue matching
    │   │   └── management/commands/  # import_medicine_catalogue command
    │   ├── medicines/                # Medicine shop, categories, cart, orders and image service
    │   │   └── fixtures/             # Medicine catalogue data
    │   ├── payments/                 # Shared checkout and payment records
    │   ├── portal/                   # Web admin portal and replies sent to patients
    │   │   ├── templates/            # Portal page and Django admin branding
    │   │   └── static/               # Portal styles and images
    │   ├── tools/                    # Database copy tool and guide
    │   └── media/medicine/           # All medicine product photos (served by the backend)
    │
    └── carelink_patient/
        ├── pubspec.yaml              # Flutter packages and asset configuration
        ├── assets/                   # Local application images and assets
        ├── android/                  # Android platform configuration
        └── lib/
            ├── main.dart             # Application entry point and routes
            ├── core/
            │   ├── network/          # API address, login session, HTTP client and image cache
            │   ├── theme/            # Colors and reusable theme settings
            │   ├── utils/            # Greeting and schedule formatting
            │   ├── voice/            # Speech, 999 calling, emergency contacts, phone caller
            │   └── widgets/          # Header, navigation, notification icon, emergency button, profile switcher
            └── features/
                ├── authentication/   # Login, registration, password recovery, admin home
                ├── admin/            # Admin dashboard screen
                ├── home/             # Dashboard, profile hub, Emergency Help
                ├── doctors/          # Doctor directory and slot selection
                ├── appointments/     # Appointment confirmation and receipt
                ├── medicines/        # Medicine shopping and product details
                ├── cart/             # Medicine and lab carts
                ├── labs/             # Diagnostic booking and reports
                ├── my_medication/    # Personal medicines and reminders
                ├── upload_prescription/ # Prescription upload and review
                ├── ai_assistant/     # AI chat, voice and history
                └── payments/         # Common payment screen and models
```

The private `.env`, Flutter `pubspec.yaml`, assets and Android platform files must be kept in the complete local project; they are not part of the source archives. A virtual environment (`.venv/`) and generated build files are also local files, not source code.

### How the Code Is Organized

Most Django applications use `models.py` for database models, `views.py` for request handling, `serializers.py` for data conversion and validation, `urls.py` for endpoint routing, `admin.py` for administration and `migrations/` for database changes.

Flutter features generally use three layers:

| Folder | Purpose |
| --- | --- |
| `data/` | Sends API requests and retrieves data. |
| `domain/` | Defines Dart models used by the application. |
| `presentation/` | Contains pages, widgets, dialogs and UI helpers. |

Shared widgets, voice helpers and API configuration are kept in `lib/core/` to avoid repeating code across pages.

## Installation and Setup

These instructions use Windows PowerShell in VS Code. Run commands from the project root unless a different folder is specified.

### 1. Requirements

- **Python 3.12 or newer.** Django 6.1 does not run on Python 3.10 or 3.11. On Windows with several Pythons, use the launcher: `py -3.14 -m venv .venv`.
- Flutter SDK with Dart and Android development support.
- Android SDK Platform Tools (ADB).
- A PostgreSQL database connection, such as Supabase.
- A Gemini API key for the AI features.
- The complete Flutter project, including its `pubspec.yaml`, assets and Android configuration.

Check the local tools:

```powershell
python --version
flutter --version
flutter doctor -v
```

### 2. Set Up the Django Backend

Open a terminal from the repository root:

```powershell
cd carelink\carelink_backend
```

Create the virtual environment the first time only:

```powershell
py -3.14 -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
python -m pip install -r requirements.txt
```

Every later session, activate it before running any Django command:

```powershell
.\.venv\Scripts\Activate.ps1
```

### 3. Configure Environment Variables

Create `.env` inside `carelink/carelink_backend/` from the template. This command copies it **only if `.env` does not exist**, so your real values are never overwritten:

```powershell
if (!(Test-Path .env)) { copy .env.example .env }
```

Then open `.env` and replace the placeholders with your private values:

```dotenv
DATABASE_URL=postgresql://USER:PASSWORD@HOST:PORT/DATABASE
GEMINI_API_KEY=YOUR_GEMINI_API_KEY
DJANGO_DEBUG=true
DJANGO_SECRET_KEY=YOUR_PRIVATE_DJANGO_SECRET_KEY
DJANGO_ALLOWED_HOSTS=localhost,127.0.0.1,10.0.2.2
GEMINI_MODEL=gemini-3.5-flash-lite
GEMINI_FALLBACK_MODELS=gemini-3.5-flash
GEMINI_THINKING_LEVEL=low
```

| Variable | Purpose |
| --- | --- |
| `DATABASE_URL` | PostgreSQL connection string. Required. For Supabase use the **pooler** string from the region closest to your users. |
| `GEMINI_API_KEY` | Server-side key for AI chat and prescription extraction. |
| `GEMINI_MODEL` | Main Gemini model. Use a model available to your API account. |
| `GEMINI_FALLBACK_MODELS` | Model tried when the main one is busy. |
| `GEMINI_THINKING_LEVEL` | `minimal`, `low`, `medium`, `high` or `none`. Lower is faster. |
| `DJANGO_DEBUG` | `true` for local work, `false` in production. |
| `DJANGO_SECRET_KEY` | Private key used by Django. Required when `DJANGO_DEBUG=false`. |
| `DJANGO_ALLOWED_HOSTS` | Hostnames accepted by Django. In production, your Render host. |
| `CARELINK_DB_SSL_REQUIRE` | Database SSL. On by default for remote databases and off for a local one. |
| `CARELINK_DB_CONN_MAX_AGE` | Seconds to keep a database connection open. Default `60`. |
| `CARELINK_DB_POOL_MAX` | Database connections per process. Default `4`. |
| `CARELINK_WORKERS` | Gunicorn processes in production. Default `2`. |
| `CARELINK_REDIS_URL` | Optional shared cache when several server processes run. |
| `CARELINK_CATALOGUE_CACHE_SECONDS` | How long the doctor, medicine and lab lists stay cached. Default `120`. |
| `CARELINK_AUTH_CACHE_SECONDS` | How long a login token lookup is cached. Default `30`. |

> **Warning:** `.env.example` contains placeholders such as `host`. If the backend shows `failed to resolve host 'host'`, your `.env` was overwritten by the template. Put your real `DATABASE_URL` and keys back. Copy them from the Render dashboard (Environment tab) if you lost them.

Never publish actual environment values or commit `.env` to GitHub. Never put `.env` inside a zip you share.

### 4. Prepare the Database and Run Django

Back up an existing database before applying schema changes.

```powershell
python manage.py migrate
python manage.py check
python manage.py runserver
```

The development backend runs at:

- API base: `http://127.0.0.1:8000/api/`
- Health check: `http://127.0.0.1:8000/api/health/`
- Web admin portal: `http://127.0.0.1:8000/portal/`
- Django admin: `http://127.0.0.1:8000/admin/`

Migrations create tables; they do not fill the catalogue. On an empty database, load the medicine, lab and medicine-catalogue data once (doctors and their weekly slots are added in the admin portal, under **Doctors & schedules** or **Manage data**):

```powershell
python manage.py loaddata catalogue_data
python manage.py seed_labs
python manage.py import_medicine_catalogue medication\data\bd_medicines.csv
```

Create an administrator account for the web portal and the admin app:

```powershell
python manage.py createsuperuser
```

Patients create their own accounts from the app's registration screen. Do not use the administrator account as a patient.

Keep the backend terminal running.

### 5. Set Up the Flutter Application

Open another terminal from the repository root:

```powershell
cd carelink\carelink_patient
flutter pub get
flutter analyze
```

Keep the original `pubspec.yaml` and platform configuration to preserve compatible package versions. The app uses these packages: `http`, `url_launcher`, `flutter_secure_storage`, `image_picker`, `speech_to_text`, `flutter_tts`, `flutter_local_notifications`, `flutter_timezone`, `timezone` and `flutter_phone_direct_caller`. Add any missing one with `flutter pub add <name>`.

The images folder must be declared under `flutter:`. Medicine photos are **not** in `assets/`; they come from the backend.

```yaml
flutter:
  uses-material-design: true
  assets:
    - assets/images/
```

**Android permissions** in `android/app/src/main/AndroidManifest.xml`, inside `<manifest>` and outside `<application>`:

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.CALL_PHONE" />
<uses-permission android:name="android.permission.RECORD_AUDIO" />
<uses-feature android:name="android.hardware.telephony" android:required="false" />
<queries>
    <intent><action android:name="android.speech.RecognitionService" /></intent>
    <intent><action android:name="android.intent.action.TTS_SERVICE" /></intent>
    <intent><action android:name="android.intent.action.DIAL" /><data android:scheme="tel" /></intent>
</queries>
```

Without `CALL_PHONE`, family numbers open the dialer instead of ringing directly. While developing over plain `http://`, the `<application>` tag also needs `android:usesCleartextTraffic="true"`.

### 6. Choose the Backend the App Talks To

The API address is set in `lib/core/network/api_config.dart`. The default is the deployed Render service, so a plain `flutter run` or `flutter build apk` uses the live backend. To use a different backend, pass `CARELINK_API_BASE_URL`:

| Where the app runs | Command |
| --- | --- |
| Phone, deployed Render backend | `flutter run` (default) |
| Phone on USB, backend on your PC | `adb reverse tcp:8000 tcp:8000` then `flutter run --dart-define=CARELINK_API_BASE_URL=http://127.0.0.1:8000` |
| Android emulator, backend on your PC | `flutter run --dart-define=CARELINK_API_BASE_URL=http://10.0.2.2:8000` |
| Phone on Wi-Fi, backend on your PC | `flutter run --dart-define=CARELINK_API_BASE_URL=http://YOUR_PC_IP:8000` and add the IP to `DJANGO_ALLOWED_HOSTS` |

`127.0.0.1` on a phone means the phone itself. It works only with `adb reverse`. A release APK that runs on its own must use the public `https://` address.

## Build and Install the APK

Enable Developer Options and USB Debugging on the phone, connect it by USB and accept the debugging permission. If ADB is not recognized, add it to the current terminal:

```powershell
$env:Path += ";$env:LOCALAPPDATA\Android\Sdk\platform-tools"
adb devices
```

Build and install, using your real Render address (all on one line, no trailing `\`):

```powershell
cd carelink\carelink_patient
flutter pub get
flutter build apk --release --dart-define=CARELINK_API_BASE_URL=https://YOUR-SERVICE.onrender.com
adb install -r build\app\outputs\flutter-apk\app-release.apk
```

The APK is created at `build\app\outputs\flutter-apk\app-release.apk`. Use `flutter clean` first only when the build behaves strangely after a large update.

**Update after receiving a new `lib.zip`:**

```powershell
cd carelink\carelink_patient
Remove-Item lib -Recurse -Force
Expand-Archive path\to\lib.zip -DestinationPath .
flutter pub get
flutter build apk --release --dart-define=CARELINK_API_BASE_URL=https://YOUR-SERVICE.onrender.com
adb install -r build\app\outputs\flutter-apk\app-release.apk
```

Check that the zip extracts to `carelink_patient\lib\main.dart` and not to `lib\lib\main.dart`.

## Deploy the Backend on Render

Render settings for the backend web service:

| Setting | Value |
| --- | --- |
| Root directory | `carelink_backend` |
| Build command | `pip install -r requirements.txt && python manage.py collectstatic --noinput` |
| Start command | `gunicorn -c gunicorn.conf.py config.wsgi` |

Environment variables on Render:

| Variable | Value |
| --- | --- |
| `DATABASE_URL` | Supabase pooler string (session pooler, port 5432, or transaction pooler, port 6543) |
| `GEMINI_API_KEY` | your key |
| `DJANGO_DEBUG` | `false` |
| `DJANGO_SECRET_KEY` | long random text |
| `DJANGO_ALLOWED_HOSTS` | your Render host, for example `your-service.onrender.com` |
| `PYTHON_VERSION` | `3.13.1` (any 3.12 or newer) |

Notes for production:

- **Do not raise the worker count freely.** `CARELINK_WORKERS × CARELINK_DB_POOL_MAX` must stay below the Supabase pooler limit (15 on small plans). The defaults are 2 workers × 4 connections. Starting a process per CPU core crashes the service because the database refuses the extra connections.
- Render provides HTTPS. With `DJANGO_DEBUG=false` Django redirects plain `http://` to `https://`, so the app must use the `https://…onrender.com` address.
- Apply database changes with `python manage.py migrate`, run from your PC against the same `DATABASE_URL` or from Render's shell.
- Keep `media/medicine/` in the repository. Render's disk is reset on every deploy, and the medicine photos are served from there.
- Point an uptime monitor at `/api/health/`. It returns 503 when the database is down.
- Free Render instances sleep after 15 minutes without traffic. The first request afterwards takes 30 to 60 seconds.
- With more than one process, the caches are per process. An admin edit appears everywhere within 2 minutes. Set `CARELINK_REDIS_URL` to make it instant.
- To move the database to another PostgreSQL server, follow `carelink_backend/tools/DATABASE_MOVE_README.md`.

## Database

CareLink uses Django ORM and PostgreSQL. Django migrations manage table creation and schema changes.

| Module | Main database records |
| --- | --- |
| Patients | Django user, patient health profile, login sessions, report download tickets, family members |
| Doctors | Doctor, doctor slot, appointment |
| Medicines | Category, shop medicine, cart item, medicine order |
| Medication | Prescription, personal medicine, dose schedule, catalogue medicine, medical document |
| Labs | Lab test, diagnostic center, offering, weekly slot, dated slot, cart item, booking, report |
| AI Assistant | Chat session, chat message |
| Payments | Payment and checkout references |
| Portal | Request updates (status, message and meeting link sent to a patient) |
| Notifications | Patient notification read records |

The diagnostic weekly schedule is stored in `labs_labweeklyslot`. Each schedule belongs to an offering (a particular test at a particular center) and stores the weekday, local start time, capacity and active status. Dated slots retain the actual occurrence for bookings and carts.

A family member can be linked to a separate patient profile. Profile mode uses a child session of the owner's login, so signing out of the main account also ends the family session.

Patient BMI is calculated from height in centimeters and weight in kilograms. Age is calculated from date of birth. Missing values remain empty until entered through the profile.

## API Endpoints

All paths below are relative to the backend address, for example `https://YOUR-SERVICE.onrender.com`. Replace path parameters such as `{id}` with the appropriate record ID. Every endpoint except health, registration, login and recovery needs the login token (`Authorization: Bearer …`).

### Account

| Method | Endpoint | Purpose |
| --- | --- | --- |
| GET | `/api/health/` | Server and database status. |
| POST | `/api/auth/register/` | Create a patient account. Returns a recovery code. |
| POST | `/api/auth/login/` | Log in as a patient or an administrator. |
| POST | `/api/auth/patient/login/` | Patient-only login. |
| POST | `/api/auth/admin/login/` | Administrator-only login. |
| GET | `/api/auth/me/` | Read the current session and role. |
| POST | `/api/auth/logout/` | End the session. |
| POST | `/api/auth/recover/` | Reset a password with the recovery code. |

### Patient profile, family hub and emergency

| Method | Endpoint | Purpose |
| --- | --- | --- |
| GET, PATCH | `/api/patient/me/` | Read or update the patient profile. |
| GET, POST | `/api/patient/notifications/` | Read notifications or record read status. |
| GET, POST, DELETE | `/api/patient/profile/photo/` | Read, upload or remove the profile photo. |
| GET, POST | `/api/patient/profile/family/` | List or add family members. |
| PATCH, DELETE | `/api/patient/profile/family/{member_id}/` | Edit or remove a family member. |
| POST | `/api/patient/profile/family/{member_id}/switch/` | Switch to a family member's profile. |
| POST | `/api/patient/profile/family/return/` | Return to the main profile. |
| GET | `/api/patient/profiles/` | List profiles available for profile mode. |
| GET | `/api/patient/emergency-contacts/` | 999 and the family emergency contacts. |
| GET | `/api/patient/profile/appointments/` | Appointment history. |
| GET | `/api/patient/profile/prescriptions/` | Prescription history. |
| GET | `/api/patient/profile/documents/` | List uploaded medical documents. |
| GET, PATCH, DELETE | `/api/patient/profile/documents/{id}/` | Open, re-label (prescription or lab report) or delete a medical document. |
| POST | `/api/patient/profile/password/` | Change the password. |

### Doctors and appointments

| Method | Endpoint | Purpose |
| --- | --- | --- |
| GET | `/api/doctors/` | List doctors. |
| GET | `/api/doctors/{id}/` | Read doctor details. |
| GET | `/api/doctors/{id}/slots/` | List doctor weekly slots. |
| POST | `/api/appointments/confirm/` | Confirm an appointment request. |

### Medicines

| Method | Endpoint | Purpose |
| --- | --- | --- |
| GET | `/api/categories/` | List medicine categories. |
| GET | `/api/medicines/` | Search and browse shop medicines. |
| GET | `/api/medicines/{id}/` | Read medicine details. |
| GET, POST | `/api/medicines/cart/` | Read the cart or add a medicine. |
| PATCH, DELETE | `/api/medicines/cart/{id}/` | Update or remove a cart item. |
| POST | `/api/medicines/cart/checkout/` | Submit a medicine order. |
| GET | `/media/medicine/{filename}?w=` | Medicine photo, resized and cached. |

### Personal medication and prescriptions

| Method | Endpoint | Purpose |
| --- | --- | --- |
| GET, POST | `/api/medication/medicines/` | List or add personal medicines. |
| GET, PATCH, DELETE | `/api/medication/medicines/{id}/` | Manage a personal medicine. |
| GET | `/api/medication/catalogue/search/` | Search the medicine catalogue. |
| POST | `/api/medication/prescriptions/analyze/` | Analyze a prescription image. |
| POST | `/api/medication/prescriptions/{id}/confirm/` | Save reviewed prescription medicines. |
| DELETE | `/api/medication/prescriptions/{id}/` | Discard a prescription record. |

### Laboratory

| Method | Endpoint | Purpose |
| --- | --- | --- |
| GET | `/api/labs/catalogue/` | Browse tests and diagnostic centers. |
| GET | `/api/labs/tests/{id}/offerings/` | List available test offerings. |
| GET | `/api/labs/offerings/{id}/slots/` | List available weekly schedules. |
| GET, POST | `/api/labs/cart/` | Read the cart or add a diagnostic booking. |
| DELETE | `/api/labs/cart/{id}/` | Remove a diagnostic cart item. |
| POST | `/api/labs/cart/checkout/` | Submit diagnostic bookings. |
| GET, POST | `/api/labs/bookings/` | List bookings or submit a direct booking. |
| GET | `/api/labs/bookings/{id}/report/` | Read laboratory report details. |
| GET | `/api/labs/bookings/{id}/report/ticket/` | Get a short-lived download ticket. |
| GET | `/api/labs/bookings/{id}/report/download/` | Download an available PDF report. |

### AI assistant

| Method | Endpoint | Purpose |
| --- | --- | --- |
| POST | `/api/ai-chat/` | Send an AI chat message, image or action choice. |
| GET | `/api/ai-chat/history/` | Read conversation history. |
| GET, DELETE | `/api/ai-chat/sessions/` | List or delete chat sessions. |

### Administrator (administrator login required)

| Method | Endpoint | Purpose |
| --- | --- | --- |
| GET | `/api/admin/overview/`, `/api/admin/dashboard/` | Counts and latest requests. |
| GET, PATCH | `/api/admin/appointments/` and `/{id}/` | List, review and reply to appointments. |
| GET, PATCH | `/api/admin/lab-bookings/` and `/{id}/` | List, review and reply to lab bookings. |
| POST | `/api/admin/lab-bookings/{id}/report/` | Upload or send a lab report. |
| GET, PATCH | `/api/admin/medicine-orders/` and `/{id}/` | List and update medicine orders. |
| GET, PATCH | `/api/admin/prescriptions/` and `/{id}/` | Review and reply to prescriptions. |
| GET, PATCH | `/api/admin/doctors/` and `/{id}/` | List and edit doctors. |
| GET, POST | `/api/admin/doctors/{id}/slots/` | List or add a doctor's weekly slots. |
| DELETE | `/api/admin/doctor-slots/{id}/` | Remove a slot. |
| GET, PATCH | `/api/admin/medicines/` and `/{id}/` | List and edit medicine stock and prices. |
| GET | `/api/admin/patients/` | List patient accounts. |
| GET, POST (list); PATCH, DELETE (`/{id}/`) | `/api/admin/manage/{resource}/` | Generic data management for doctors, slots, categories, medicines, lab tests, centers, lab prices, lab slots, patients and documents. |
| GET | `/api/admin/manage/{resource}/schema/` | Fields of a managed resource. |
| GET | `/portal/` | The web admin portal page. |

## Tests

The backend includes automated tests for sign-in and family sessions, AI understanding and actions, weekly lab confirmation, medical documents, medicine images, caches, admin management and the portal.

Tests create their own temporary data. Point `DATABASE_URL` at a **local** database first, so no test data touches your real database. A throwaway SQLite file is enough for a quick run:

```powershell
$env:DATABASE_URL = "sqlite:///test.sqlite3"
python manage.py test
Remove-Item Env:DATABASE_URL
```

The bookings use row-level locks, so run the booking tests against a local PostgreSQL database as well before a release.

For the Flutter code:

```powershell
dart format lib
flutter analyze
```

## Troubleshooting

### Django is not found (`No module named 'django'`)

Activate the virtual environment before running Django commands:

```powershell
.\.venv\Scripts\Activate.ps1
python -m django --version
```

### Django fails on import (`markcoroutinefunction`)

The virtual environment uses Python 3.10 or 3.11. Create it again with Python 3.12 or newer: `py -3.14 -m venv .venv`, then reinstall `requirements.txt`.

### `failed to resolve host 'host'`

`.env` contains the placeholder values from `.env.example`. Restore your real `DATABASE_URL` (copy it from the Render dashboard, Environment tab).

### ADB is not recognized

Add Android SDK Platform Tools to the current terminal:

```powershell
$env:Path += ";$env:LOCALAPPDATA\Android\Sdk\platform-tools"
adb devices
```

For a different SDK location, use the Android SDK path shown by `flutter doctor -v`.

### The app shows no data

1. Open `https://YOUR-SERVICE.onrender.com/api/health/` in the phone's browser. A JSON answer means the server is running. If the first load takes up to a minute, the free Render instance was asleep.
2. The APK must be built with the `https://` Render address. An address with `http://`, with `127.0.0.1`, with a placeholder name or with a trailing `\` cannot reach the server.
3. For a local backend, check that Django is running and that `adb reverse --list` shows port 8000. Reapply `adb reverse tcp:8000 tcp:8000` after reconnecting the phone.

### The backend on Render crashes or restarts

Open the Render **Logs** tab. Messages about too many connections or the pooler mean `CARELINK_WORKERS × CARELINK_DB_POOL_MAX` is above the Supabase limit. Use the defaults (2 workers, pool 4).

### Gradle: "build daemon disappeared unexpectedly"

Java ran out of memory while building. In `carelink_patient\android\gradle.properties` use:

```properties
org.gradle.jvmargs=-Xmx4G -XX:MaxMetaspaceSize=1G -XX:ReservedCodeCacheSize=256m -XX:+HeapDumpOnOutOfMemoryError -Dfile.encoding=UTF-8
```

Then close large programs, run `cd android; .\gradlew --stop; cd ..` and build again. Use `-Xmx3G` if it still crashes. Delete any `hs_err_pid*.log` file afterwards.

### 999 opens the dialer instead of ringing

This is an Android rule: apps cannot place emergency calls. The dialer opens with 999 filled in; press the call button. Family numbers ring directly when the `CALL_PHONE` permission is in the manifest and the phone has allowed it.

### Voice input does not understand

Check that the phone has a speech recognition engine (Google) and the language pack for English or Bangla, and that the microphone permission is allowed for CareLink.

### Database or AI requests fail

Check that `.env` exists in the backend directory, the database credentials are valid, and the Gemini key and model are available. Do not share the secret values when reporting an error.

### Check the source after an update

```powershell
# In carelink_backend (with .venv activated)
python manage.py migrate
python manage.py check

# In carelink_patient
dart format lib
flutter analyze
```

## Security and Current Limitations

- Accounts use token sessions. Patient sessions last 7 days and administrator sessions 12 hours. Passwords need 8 to 128 characters with uppercase, lowercase, a number and a special character. Login, registration and recovery are rate limited.
- Administrator accounts are never listed or edited as patients, and patient account deletion is limited to superusers.
- Checkout records the payment selection and amount, but no live payment gateway is connected and no money is collected through the app.
- AI-generated health information is not a medical diagnosis. Prescription extraction requires patient review; medicine matching does not confirm clinical suitability.
- **999 cannot be placed silently by an app.** Android opens the dialer for emergency numbers. The app places the call as directly as the operating system allows.
- Tapping the red emergency button calls immediately and does not ask for confirmation. Keep the phone's screen lock on to avoid accidental calls from a pocket.
- In-app notifications are based on saved activity and admin replies. Medication reminders use local device notifications, not a remote push notification service.
- The patient app is built for Android. Diagnostic schedules and catalogue information should be confirmed with the relevant service providers before operational use.
- Uploaded prescriptions and documents are stored in the database, not on Render's disk, because Render's disk is erased on every deploy. Keep database backups.
- Keep private credentials out of source control. Add `.env`, `.venv/`, `__pycache__/`, `.dart_tool/`, `*.sqlite3` and generated build files to `.gitignore` as appropriate.

---

**CareLink | CSE327 Software Engineering Project**

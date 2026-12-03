# CareLink — Healthcare Management Application

Developed by: Jaima Islam sadia

Student ID: 2322124042

Course: CSE327 — Software Engineering

Platform: Android mobile application

CareLink is a mobile healthcare application that brings common patient services into one place. Patients can find doctors, book appointments, shop for medicines, manage medication reminders, book diagnostic tests, view laboratory reports, and use an AI health assistant.

The mobile application is built with Flutter and Dart. Django REST Framework provides the backend API, and PostgreSQL stores the application data using a Supabase database connection.

**Course:** CSE327 — Software Engineering  
**Platform:** Android mobile application  
**Development environment:** Visual Studio Code, Python, Flutter and Android SDK

## Table of Contents

- [Features](#features)
- [Technology Stack](#technology-stack)
- [System Architecture](#system-architecture)
- [Project Structure](#project-structure)
- [Installation and Setup](#installation-and-setup)
- [Database](#database)
- [API Endpoints](#api-endpoints)
- [Troubleshooting](#troubleshooting)
- [Security and Current Limitations](#security-and-current-limitations)

## Features

| Feature | Description |
| --- | --- |
| Patient dashboard | Displays the patient's height, weight, BMI and age. |
| Patient profile | Allows patients to update their date of birth, height and weight. |
| Doctor appointments | Search and filter doctors, select a consultation type and weekly time slot, and request an appointment. |
| Medicine shopping | Browse medicines by category, search products, add items to a cart and submit orders. |
| Personal medication | Add, edit and remove personal medicines, manage dose schedules and receive local reminders. |
| Prescription upload | Upload a prescription image, extract information using Gemini, match medicines with the catalogue and review the results before saving. |
| Diagnostic services | Browse tests and diagnostic centers, choose a weekly slot and select center or home collection where available. |
| Laboratory reports | View booking status and access available PDF reports. |
| AI health assistant | Ask health-related questions, attach images and manage conversation history. |
| Cart and checkout | Manage separate medicine and laboratory carts and use a common checkout interface. |
| Notifications | View patient-specific order, appointment and laboratory updates. Red indicators appear when there are cart items or unread notifications. |

### Weekly Appointment Scheduling

Doctor and diagnostic schedules use weekdays and times. For diagnostic tests, the backend calculates the next future date using Bangladesh time (UTC+06:00). If the selected time has already passed today, the next occurrence is in the following week. The actual date is retained in the cart, booking and receipt. Available times depend on the schedule and capacity stored for the selected test and diagnostic center.

## Technology Stack

| Component | Technology |
| --- | --- |
| Mobile frontend | Flutter, Dart, Material 3 |
| Backend | Python, Django |
| REST API | Django REST Framework |
| Database | PostgreSQL (Supabase) |
| AI integration | Google Gemini API, Google Gen AI SDK |
| Image handling | Image Picker, Pillow |
| Medication notifications | Flutter Local Notifications, Timezone, Flutter Timezone |
| Communication | HTTP, JSON, multipart file uploads |
| Development tools | VS Code, Android SDK, ADB |

## System Architecture

```mermaid
flowchart TD
    A[Patient / Android app] --> B[Flutter pages and widgets]
    B --> C[Dart API services]
    C -->|HTTP / JSON / multipart| D[Django REST API]
    D --> E[Healthcare application modules]
    E --> F[(PostgreSQL / Supabase)]
    E --> G[Gemini API]
    E --> H[Local media storage]
    B --> I[Local medication notifications]
```

The frontend handles the user interface, navigation and API requests. The backend validates requests, applies business rules, manages bookings and stores data. The database maintains patient records and relationships. Gemini is called from the backend for AI chat and prescription extraction, so the API key is not needed in Flutter.

## Project Structure

The following structure shows the supplied source folders and the local configuration files needed to run them. Individual source files are grouped by purpose to keep the tree readable.

```text
CareLink_Flutter-Dart-_Django_HealthCare_App/
├── README.md
└── carelink/
    ├── carelink_backend/
    │   ├── manage.py                 # Django command-line entry point
    │   ├── .env                      # Private local configuration
    │   ├── config/                   # Settings, main URLs, patient and notification APIs
    │   ├── ai_assistant/             # Gemini chat and conversation history
    │   ├── doctors/                  # Doctors, weekly slots and appointments
    │   │   └── api/                  # Doctor listing and booking views
    │   ├── labs/                     # Tests, centers, carts, bookings and reports
    │   │   ├── management/commands/  # Laboratory data setup command
    │   │   ├── migrations/           # Database changes and schedule migration
    │   │   └── scheduling.py         # Next appointment date calculation
    │   ├── medication/               # Personal medicines and prescription processing
    │   │   ├── data/                 # Bangladesh medicine catalogue CSV
    │   │   ├── services/             # AI extraction and catalogue matching
    │   │   └── management/commands/  # Catalogue import command
    │   ├── medicines/                # Medicine shop, categories, cart and orders
    │   │   └── fixtures/             # Medicine catalogue data
    │   ├── patients/                 # Patient health profile and calculations
    │   ├── payments/                 # Shared checkout and payment records
    │   └── media/medicine/           # Medicine product images
    │
    └── carelink_patient/
        ├── pubspec.yaml              # Flutter packages and asset configuration
        ├── assets/                   # Local application images and assets
        ├── android/                  # Android platform configuration
        └── lib/
            ├── main.dart             # Application entry point and routes
            ├── core/
            │   ├── network/          # API address and shared HTTP client
            │   ├── theme/            # Colors and reusable theme settings
            │   └── widgets/          # Shared header, navigation and notification icon
            └── features/
                ├── home/             # Dashboard and patient profile
                ├── doctors/          # Doctor directory and slot selection
                ├── appointments/     # Appointment confirmation and receipt
                ├── medicines/        # Medicine shopping and product details
                ├── cart/             # Medicine and lab carts
                ├── labs/             # Diagnostic booking and reports
                ├── my_medication/    # Personal medicines and reminders
                ├── upload_prescription/ # Prescription upload and review
                ├── ai_assistant/     # AI chat and history
                └── payments/         # Common payment screen and models
```

The supplied source archive includes the backend and Flutter `lib/` directory. The private `.env`, Flutter `pubspec.yaml`, assets and Android platform files must be kept from the complete local project; they are not included in this source archive. A virtual environment (`.venv/`) and generated build files are also local files, not source code.

### How the Code Is Organized

Most Django applications use `models.py` for database models, `views.py` for request handling, `serializers.py` for data conversion and validation, `urls.py` for endpoint routing, `admin.py` for administration and `migrations/` for database changes.

Flutter features generally use three layers:

| Folder | Purpose |
| --- | --- |
| `data/` | Sends API requests and retrieves data. |
| `domain/` | Defines Dart models used by the application. |
| `presentation/` | Contains pages, widgets, dialogs and UI helpers. |

Shared widgets and API configuration are kept in `lib/core/` to avoid repeating code across pages.

## Installation and Setup

These instructions use Windows PowerShell in VS Code. Run commands from the project root unless a different folder is specified.

### 1. Requirements

- Python compatible with the project's Django version (the source settings header identifies Django 6.1.2).
- Flutter SDK with Dart and Android development support.
- Android SDK Platform Tools (ADB).
- A PostgreSQL database connection, such as Supabase.
- A Gemini API key for AI features.
- The complete Flutter project, including its existing `pubspec.yaml`, assets and Android configuration.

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

If an existing `.venv` is available, activate it:

```powershell
.\.venv\Scripts\Activate.ps1
```

For a new environment only:

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
python -m pip install django djangorestframework django-cors-headers python-dotenv dj-database-url "psycopg[binary]" pillow google-genai pydantic httpx
```

The package list is based on the backend imports and database configuration. Exact installed package versions are not included in the source archive. Prefer the existing working environment when updating the project.

### 3. Configure Environment Variables

Keep the `.env` file inside `carelink/carelink_backend/`. Use your own private values in place of the placeholders below.

```dotenv
DATABASE_URL=postgresql://USER:PASSWORD@HOST:PORT/DATABASE
DJANGO_SECRET_KEY=YOUR_PRIVATE_DJANGO_SECRET_KEY
DJANGO_DEBUG=true
DJANGO_ALLOWED_HOSTS=localhost,127.0.0.1,10.0.2.2
GEMINI_API_KEY=YOUR_GEMINI_API_KEY
GEMINI_MODEL=gemini-3.5-flash-lite
CARELINK_FIXED_PATIENT_ID=1
```

| Variable | Purpose |
| --- | --- |
| `DATABASE_URL` | PostgreSQL database connection string. The backend requires SSL. |
| `DJANGO_SECRET_KEY` | Private key used by Django. |
| `DJANGO_DEBUG` | Enables the current local development configuration. |
| `DJANGO_ALLOWED_HOSTS` | Hostnames and IP addresses accepted by Django. |
| `GEMINI_API_KEY` | Server-side key for AI chat and prescription extraction. |
| `GEMINI_MODEL` | Gemini model name. Use a model available to your API account. |
| `CARELINK_FIXED_PATIENT_ID` | Patient ID used for doctor appointment booking. Keep it consistent with the current fixed-patient APIs (ID 1). |

Never publish actual environment values or commit `.env` to GitHub.

### 4. Prepare the Database and Run Django

Back up an existing database before applying schema changes.

```powershell
python manage.py migrate
python manage.py check
python manage.py runserver
```

The development backend runs at:

- API base: `http://127.0.0.1:8000/api/`
- Django admin: `http://127.0.0.1:8000/admin/`

For the current patient application to work, the database must contain an active, non-staff, non-superuser account with ID `1`. Verify the existing patient account and catalogue records before using the app. Migrations create database tables; they do not automatically populate all doctor or medicine records.

If you need administrative access, use `python manage.py createsuperuser` to create a separate admin account. Do not replace the patient account with an admin account.

Keep the backend terminal running.

### 5. Set Up the Flutter Application

Open another terminal from the repository root:

```powershell
cd carelink\carelink_patient
flutter pub get
flutter analyze
```

The existing Flutter configuration includes packages for HTTP, image selection, URL launching, local notifications and timezone handling. Keep the original `pubspec.yaml` and platform configuration to preserve compatible package versions and permissions.

### 6. Run on a Physical Android Phone

Enable Developer Options and USB Debugging on your Android phone, connect it by USB, and accept the debugging permission.

```powershell
adb devices
adb reverse tcp:8000 tcp:8000
flutter devices
flutter run
```

If multiple devices are listed, run `flutter run -d DEVICE_ID` with your phone's device ID.

The default API address is `http://127.0.0.1:8000`. ADB reverse forwards requests from the phone to the backend on the computer.

For an Android emulator, use:

```powershell
flutter run --dart-define=CARELINK_API_BASE_URL=http://10.0.2.2:8000
```

The API address is defined in `lib/core/network/api_config.dart`.

## Database

CareLink uses Django ORM and PostgreSQL. Django migrations manage table creation and schema changes.

| Module | Main database records |
| --- | --- |
| Patients | Django user, patient health profile |
| Doctors | Doctor, doctor slot, appointment |
| Medicines | Category, shop medicine, cart item, medicine order |
| Medication | Prescription, personal medicine, dose schedule, catalogue medicine |
| Labs | Lab test, diagnostic center, offering, weekly slot, dated slot, cart item, booking, report |
| AI Assistant | Chat session, chat message |
| Payments | Payment and checkout references |
| Notifications | Patient notification read records |

The diagnostic weekly schedule is stored in `labs_labweeklyslot`. Each schedule belongs to an offering (a particular test at a particular center) and stores the weekday, local start time, capacity and active status. Dated slots retain the actual occurrence for bookings and carts.

Migration `labs/0004_lab_weekly_slot.py` converts existing dated schedule patterns into weekly schedules while preserving existing bookings and reports. Review the migrated operating hours with the diagnostic centers. Do not rerun the laboratory seed command merely to apply this migration.

Patient BMI is calculated from height in centimeters and weight in kilograms. Age is calculated from date of birth. Missing values remain empty until entered through the profile.

## API Endpoints

All paths below are relative to `http://127.0.0.1:8000`. Replace path parameters such as `{id}` with the appropriate record ID.

| Method | Endpoint | Purpose |
| --- | --- | --- |
| GET, PATCH | `/api/patient/me/` | Read or update the patient profile. |
| GET, POST | `/api/patient/notifications/` | Read notifications or record read status. |
| GET | `/api/doctors/` | List doctors. |
| GET | `/api/doctors/{id}/` | Read doctor details. |
| GET | `/api/doctors/{id}/slots/` | List doctor weekly slots. |
| POST | `/api/appointments/confirm/` | Confirm appointment request. |
| GET | `/api/categories/` | List medicine categories. |
| GET | `/api/medicines/` | Search and browse shop medicines. |
| GET | `/api/medicines/{id}/` | Read medicine details. |
| GET, POST | `/api/medicines/cart/` | Read cart or add medicine. |
| PATCH, DELETE | `/api/medicines/cart/{id}/` | Update or remove a cart item. |
| POST | `/api/medicines/cart/checkout/` | Submit medicine order. |
| GET, POST | `/api/medication/medicines/` | List or add personal medicines. |
| GET, PATCH, DELETE | `/api/medication/medicines/{id}/` | Manage a personal medicine. |
| GET | `/api/medication/catalogue/search/` | Search the medicine catalogue. |
| POST | `/api/medication/prescriptions/analyze/` | Analyze a prescription image. |
| POST | `/api/medication/prescriptions/{id}/confirm/` | Save reviewed prescription medicines. |
| DELETE | `/api/medication/prescriptions/{id}/` | Discard a prescription record. |
| GET | `/api/labs/catalogue/` | Browse tests and diagnostic centers. |
| GET | `/api/labs/tests/{id}/offerings/` | List available test offerings. |
| GET | `/api/labs/offerings/{id}/slots/` | List available weekly schedules. |
| GET, POST | `/api/labs/cart/` | Read cart or add a diagnostic booking. |
| DELETE | `/api/labs/cart/{id}/` | Remove a diagnostic cart item. |
| POST | `/api/labs/cart/checkout/` | Submit diagnostic bookings. |
| GET, POST | `/api/labs/bookings/` | List bookings or submit a direct booking. |
| GET | `/api/labs/bookings/{id}/report/` | Read laboratory report details. |
| GET | `/api/labs/bookings/{id}/report/download/` | Download an available PDF report. |
| POST | `/api/ai-chat/` | Send an AI chat message or image. |
| GET | `/api/ai-chat/history/` | Read conversation history. |
| GET, DELETE | `/api/ai-chat/sessions/` | List or delete chat sessions. |

## Troubleshooting

### Django is not found

From `carelink_backend`, activate the existing virtual environment before running Django commands:

```powershell
.\.venv\Scripts\Activate.ps1
python -m django --version
```

### ADB is not recognized

If Android SDK Platform Tools are installed at the standard Windows location, add them to the current terminal PATH:

```powershell
$env:Path += ";$env:LOCALAPPDATA\Android\Sdk\platform-tools"
adb devices
adb reverse tcp:8000 tcp:8000
```

For a different SDK location, use the Android SDK path shown by `flutter doctor -v`.

### The mobile app cannot connect to the backend

Check that Django is running, the phone is authorized, and `adb reverse --list` shows port 8000. Reapply port forwarding after reconnecting the phone if necessary.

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

- The current patient APIs use a fixed account for local development. A complete multi-user authentication and authorization flow is needed before public deployment.
- Checkout records payment selections and amounts, but no live payment gateway is connected and no money is collected through the app.
- AI-generated health information is not a medical diagnosis. Prescription extraction requires patient review; medicine matching does not confirm clinical suitability.
- In-app notifications are based on saved patient activity. Medication reminders use local device notifications, not a remote push notification service.
- Diagnostic schedules and catalogue information should be confirmed with the relevant service providers before operational use.
- Keep private credentials out of source control. Add `.env`, `.venv/`, `__pycache__/`, `.dart_tool/` and generated build files to `.gitignore` as appropriate.

---

**CareLink | CSE327 Software Engineering Project**

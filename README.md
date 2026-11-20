# 🍽️ RestPOS - Waiter Flutter Application

A modern, production-grade Flutter application built for Restaurant Waiters and Service Staff, designed to pair with the [RestPOS Platform](https://bhojify.45-129-87-65.nip.io/restaurant/terrace-tales). It connects directly with the Restaurant POS Backend, providing real-time customer table call management, order assignment acceptance/decline, dining room floor plans, tableside order taking, audio alert notifications, and offline synchronization.

---

## 🎨 Design System & UI Matching `https://bhojify.45-129-87-65.nip.io/restaurant/terrace-tales`

* **Typography**: Clean `Figtree` text hierarchy with high legibility across all platforms.
* **Color Palette**: RestPOS Tailwind theme with `--color-base` violet accents:
  * Primary Accent: Violet `#A78BFA` & `#7C3AED`
  * Backgrounds: Deep Slate `#0F172A` and Card Surface `#1E293B`
  * Status Tints: Emerald for Accepted/Occupied, Amber for Pending Calls, Rose for Declined/Alerts
* **Branding**: Official RestPOS vector logo and 512x512 app icon integrated in headers and login screens.
* **Responsive Layouts**: Flexibly scaled across Mobile (iOS/Android), Desktop (macOS), and Web without overflow.
* **macOS Entitlements**: Pre-configured with `com.apple.security.network.client` for live network communication.

---

## 🚀 Key Features & Livewire Correspondences

### 1. Dedicated Waiter API Integration
* **Waiters Directory**: Fetches active waiters via `GET /api/pos/waiters` and `GET /ajax/pos/waiters` (with support for restricted waiter role filtering).
* **Order Waiter Updates**: Reassigns or unassigns waiters on existing orders via `POST /api/pos/orders/{orderId}/update-waiter` and `POST /ajax/pos/orders/{orderId}/update-waiter` (triggers `OrderWaiterAssigned` events).
* **Order Assignment Status**: Accepts or declines assigned orders with timestamps recorded in `waiter_response_at` via:
  - `POST /orders/{uuid}/waiter/accept`
  - `POST /orders/{uuid}/waiter/decline`
  - `POST /orders/{uuid}/waiter/status`

### 2. Livewire Waiter Requests (Customer "Call Waiter")
* **Real-Time Call Waiter Dashboard**: Hosts live table calls via `GET /waiter-requests`.
* **Audio Alerts on Table Calls**: Replicates `App\Livewire\Dashboard\ActiveWaiterRequests::handleNewWaiterRequest()` by triggering dining bell chimes and haptic vibrations whenever a new table call is created.
* **Attend Request**: Replicates `App\Livewire\Dashboard\ActiveWaiterRequests::attended($data)` by marking table calls as attended via `PATCH /waiter-requests/{id}`.
* **Complete Request**: Replicates `App\Livewire\WaiterRequest\Tables::markCompleted($id)` by marking table requests as completed.
* **Simulate Customer Call**: Replicates `App\Livewire\Forms\CallWaiterButton::confirmCall()` to broadcast table requests with reasons (Bill, Water, Cutlery, Service).

### 3. Table Waiter Assignment
* **Dining Floor Grid**: Visual floor plan categorized by Area (Main Hall, Terrace Garden, VIP Lounge, Cocktail Bar) with live status badges (Vacant, Occupied, Calling Waiter).
* **Assign Waiters Form**: Replicates `App\Livewire\Forms\AssignWaiterToTableForm & UpdateWaiterToTableForm` (`POST /api/pos/tables/assign-waiter`) with primary and backup waiter assignments.

### 4. Tableside POS Order Taking
* **Menu Browsing & Search**: Categories and search for dishes and beverages.
* **Interactive Cart**: Cooking notes, ingredient modifiers, guest counter, and table selection.
* **Kitchen Order Submission**: Sends orders directly to kitchen via `POST /api/pos/orders`.
* **Offline Order Synchronization**: Queues orders when network drops and syncs via `POST /api/bootstrap/offline/orders`.

---

## 🛠️ Project Architecture

```
pos_waiter_app/
├── assets/
│   └── audio/
│       ├── bell.wav            # Dining service chime for customer calls
│       ├── alert.wav           # Urgent tone for order assignments
│       └── success.wav         # Confirmation chime
├── lib/
│   ├── core/
│   │   ├── api/
│   │   │   ├── api_client.dart       # Dio HTTP client + in-memory demo fallback
│   │   │   ├── api_endpoints.dart    # Exact route constants matching backend
│   │   │   └── mock_restaurant_data.dart # Realistic mock data & models
│   │   ├── constants/
│   │   │   ├── app_colors.dart       # Restaurant dark theme palette
│   │   │   └── app_theme.dart        # Outfit typography and Material 3 theme
│   │   └── services/
│   │       ├── audio_service.dart    # Real-time chime player & haptics
│   │       └── storage_service.dart  # SharedPreferences persistence
│   ├── models/
│   │   ├── bootstrap_data_model.dart # /api/bootstrap payload
│   │   ├── menu_item_model.dart      # Categories, menu items & cart
│   │   ├── order_model.dart          # Orders & order items
│   │   ├── table_model.dart          # Dining tables & waiter assignments
│   │   ├── waiter_model.dart         # Waiter staff profile
│   │   └── waiter_request_model.dart # Customer call waiter model
│   ├── providers/
│   │   ├── auth_provider.dart        # Login, staff selection, demo toggle
│   │   ├── orders_provider.dart      # Accept/decline orders & reassignment
│   │   ├── pos_menu_provider.dart    # Cart & kitchen order placement
│   │   ├── settings_provider.dart    # Audio preferences, polling, sync
│   │   ├── tables_provider.dart      # Floor plan & Livewire table assignment
│   │   └── waiter_requests_provider.dart # Polling & Livewire attend/complete
│   ├── views/
│   │   ├── auth/                     # Staff login & server configuration
│   │   ├── dashboard/                # Main dashboard scaffold with badge counters
│   │   ├── orders/                   # Order list, accept/decline & reassignment
│   │   ├── pos_order/                # Tableside menu ordering & cart sheet
│   │   ├── requests/                 # Active customer table call cards
│   │   ├── settings/                 # Sound settings, sync queue, diagnostics
│   │   └── tables/                   # Room layout & table-waiter assignment form
│   └── widgets/                      # Reusable UI cards, chips, pulsing badges
└── test/
    └── waiter_app_test.dart          # Full test suite covering all APIs & models
```

---

## 📱 Running the App

### 1. Install Dependencies
```bash
cd pos_waiter_app
flutter pub get
```

### 2. Run Tests & Analysis
```bash
flutter test
flutter analyze
```

### 3. Launch the Application
```bash
# macOS Desktop
flutter run -d macos

# Chrome Web
flutter run -d chrome

# iOS Simulator
flutter run -d "iPhone 17"

# Android Device/Emulator
flutter run -d android
```

---

## ⚡ Server Configuration

1. Launch the app and tap **Server & Connection Settings** on the login screen.
2. Enter your restaurant backend base URL (e.g. `http://192.168.1.100:8000` or `https://pos.restaurant.com`).
3. Toggle between **Interactive Demo Mode** (for instant demonstration with full audio alerts) and **Live Server Mode** (for production connection to your Laravel backend).

# Inventory Control Mobile App

Flutter staff/admin client for the Inventory Control backend. Implemented flows include login and session restoration, logout, persisted dark/light themes, Home/Profile navigation, and product browsing with search, filters, pagination, product details, and recent stock movements. Inventory adjustments and sales screens are future slices.

## Requirements

- Flutter SDK (the project currently uses Dart `^3.12.1`)
- The `inventory_backend` API running on port `4000`
- A seeded Admin or Staff account

## Run locally

The app chooses a development default for the common simulator setups:

- Android emulator: `http://10.0.2.2:4000`
- iOS simulator / desktop: `http://localhost:4000`

Override the backend URL when needed:

```sh
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:4000
```

Use the computer’s reachable LAN address for a physical phone, allow the phone through the computer firewall, and make sure the backend listens on a network interface reachable by the phone. Do not use `localhost` from a physical phone; it refers to the phone itself. Release builds require an explicitly configured HTTPS URL:

```sh
flutter build apk --dart-define=API_BASE_URL=https://inventory-api.example.com
```

## Structure

- `lib/core/network`: JSON API client, structured errors, bearer token injection, GET/POST/PUT/PATCH/DELETE, and in-flight GET deduplication.
- `lib/core/storage`: secure JWT storage.
- `lib/core/theme`: solid dark/light Material themes and persisted theme view model.
- `lib/core/widgets`: shared loader, error, and empty states.
- `lib/features/auth`: user models, API repository, session/login view model, login screen, and authenticated shell.
- `lib/features/products`: category/product models, API repository, debounced search/filter/pagination state, product list, and read-only product detail.

JWTs are stored with `flutter_secure_storage`; the theme preference is stored with `shared_preferences`. The API client does not cache completed GET responses. Clearing deduplication references on logout does not pretend to cancel requests already sent; auth epochs and atomic token matching prevent stale responses from replacing or clearing a newer session.

## Checks

```sh
flutter pub get
flutter analyze
flutter test
```

The tests cover API headers/errors/deduplication, auth hydration and login flows, stale-token handling, theme persistence, product repository/view-model behavior, and login/product/shell widgets.

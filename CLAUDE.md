# CLAUDE.md

Permanent project rules. Follow them whenever generating, modifying, or refactoring code in this project.

## Project Overview

A Flutter Web admin console for RentEasy, the rental shop management app in the sibling `rent_easy` repository (a Flutter app plus Cloud Functions in the `rent-easy` codebase). Shop owners and their employees use that app; this console is for the platform's own admin staff. Both repositories use the Firebase project `rental-management-dev-9a1b0`, which the older `rental_management` app also shares (`users`, `shops`, `shops/{id}/customers`, `shops/{id}/categories`).

Modules are the `AdminSection` values in `lib/core/widgets/admin_shell/admin_section.dart`, inside the sidebar and top bar shell in `lib/core/widgets/admin_shell/`. Routes are in `lib/core/navigation/app_routes.dart`:

- `/` (login) and `/account-recovery` (`lib/features/auth/`): Firebase email/password. An account is admitted when it has an active document in the Firestore `admin` collection, looked up by lowercased email (`AdminRecord`, `lib/core/data/`). The `admin` custom claim, granted by `tool/create_admin/`, is only needed for the first admin, who becomes a super admin while the collection is empty. `tool/set_admin_password/` resets an admin's password. The session is held by the app-wide `AdminSessionCubit`.
- `/dashboard` (`lib/features/dashboard/`): shop, owner, item, customer and rental counts and the pending / under review report counts (`blacklistReports` by `status`) come from Firestore count queries (`DashboardRemoteDataSource`, cached 5 minutes by `DashboardRepository`); a count that fails or has not loaded shows `—`. The rest of the summary is still `DashboardMockData`. The Reports sidebar badge shows the real pending count on the Dashboard and Reports pages only; `AdminShell` shows no badges by default.
- `/shop-owners` and `/shop-owners/details` (`lib/features/shop_owners/`): Firestore `users` documents, filtered by `isDeleted` / `isAccountBlocked`, with their shops.
- `/shops` and `/shops/details` (`lib/features/shops/`, Shops & Branches): Firestore `shops` (branches have `parentShopId`), filtered by subscription status, plan, `isRestricted` and registration date. `tool/backfill_shop_restrictions/` adds a missing `isRestricted` (dry run by default, `--write` to apply).
- `/subscriptions` (`lib/features/subscriptions/`; overview, shops, plans, payments and reconciliation tabs): plans are the Firestore `plans` collection; everything else is still `SubscriptionsMockData`.
- `/reports` and `/reports/details` (`lib/features/reports/`, Reports & Complaints): lists and reviews the RentEasy app's customer blacklist reports (no mock data). The list (`ReportsCubit`) shows report number, shop, customer name with the phone masked to its last four digits (`AppFormatters.maskedPhone`), category, submitted date, status with a Lifted by shop badge, and assigned admin; browsing pages through Firestore, a search pages its merged matches locally, and the status tab counts are per-status totals. The details page (`ReportDetailsCubit`, opened by `?id=`) shows the summary, a lifted-by-shop notice, the recorded decision, the Assign to / Resolve / Dismiss review card and the history; the acting admin comes from `AdminSessionCubit`, and returning after a change reloads the list. There is no clarification request, shop notification or correction / appeal. Shops blacklist customers through the `rent-easy` callables `blacklistCustomer` / `removeCustomerFromBlacklist`, which write `blacklistedCustomers/{shopId}_{customerId}` (one document per shop and customer, reused on every re-blacklist with `blacklistCount` + 1) and its `events` subcollection. This repo's `onBlacklistWritten` trigger (`functions/src/blacklist_reports.js`, pure logic and constants in `blacklist_report_rules.js`) turns each incident into one `blacklistReports/{blacklistId}_{blacklistCount}` document: `reportNumber` (from `counters/blacklistReports`, starting at 1001, shown as `RPT-…`), the incident copied from the blacklist record, `shopName` / `shopOwnerId` from `shops`, `blacklistStatus` (`active` / `removed`, mirrored from the record with `removedAt` / `removedBy` / `removalReason`), the admin review fields `status` (`pending` / `underReview` / `resolved` / `dismissed`), `assignedAdminId` / `assignedAdminName`, `decisionNote`, `decidedAt`, `decidedById` / `decidedByName`, and `createdAt` / `updatedAt`. Its `history` subcollection gets a `submitted` entry and, when the shop lifts the blacklist, a `liftedByShop` entry (fixed document IDs, so a retried event adds nothing). A shop lifting a blacklist never changes the report's review `status`. The trigger also writes the report ID to the record's `activeReportId` and ignores that write when it fires again. Admins review reports but never change the blacklist itself. There is no backfill: blacklist records written before the trigger was deployed have no report. The report list's composite indexes (`status`, `category`, `status` + `category` and `shopId`, each with `submittedAt` descending) are in both repos' `firestore.indexes.json`. The data layer is `ReportsRemoteDataSource` and `ReportsRepository` (a factory, so its caches last one page visit): pages of 10 by newest `submittedAt` through `CursorPager` with the status, category and since-date filters in the query, count queries, per-status counts, search by report number (`1001` or `RPT-1001`) or shop name prefix merged and filtered locally with `ReportListQuery.matches`, one report with its `history` (`BlacklistReportDetails`), the "Assign to" list from active `admin` documents with the Reports & Complaints module (`ReportReviewer`), and review actions (`AssignReport`, `CloseReport.resolve` / `dismiss` in `report_review.dart`). Each review action runs in one transaction that refuses a missing or closed report and writes the review fields with a server `updatedAt` (and `decidedAt` when closing) plus one auto-ID `history` entry (`type`, `actorId`, `actorName`, `actorRole: admin`, `note`, `at`). Assigning a pending report starts the review, and closing an unassigned report assigns it to the deciding admin. This matches the console rule for `blacklistReports`, which is not yet published.
- `/analytics` (`lib/features/analytics/`, Analytics & Reports): `AnalyticsRepository` builds two results from Firestore count queries in `AnalyticsRemoteDataSource`, which `AnalyticsSnapshot.withOverview` / `withTrends` lay over `AnalyticsMockData`. `fetchOverview` (cached 5 minutes) holds the point-in-time figures: total items, rentals and customers (from `DashboardRepository`), plan distribution (plans from `PlansRepository`, shops per plan with `subscriptionStatus` `active`, archived plans only when they have any), restricted shops (`isRestricted`) out of all shops, and expiring soon (active, `subscriptionExpiresAt` within 7 days). `fetchTrends` follows the page's date filter (`AnalyticsRange` in `data/models/analytics_range.dart`: last 6 or 12 months, last 3 or 5 years): shop registrations (`shops.createdAt`) and owner registrations (`users.createdAt`) per month or year of the range, the same months a year earlier only while "Compare with previous year" is on, and expiries over the range (`expired`, `subscriptionExpiresAt` in the range). `AnalyticsCubit` loads a range when it is selected (or when comparing needs last year), ignores replies for a range no longer selected, and the repository caches each range for 5 minutes; refresh reloads everything. A figure that fails shows `—` or a "could not be loaded" note, never mock data. Still mock, because no data exists for them: active subscription growth, verified revenue, active / inactive shops (rental in the last 30 days), renewals, payment success rate, failed payments, owners with multiple shops. Export aggregate report (shown only with the `analyticsExport` permission) downloads Shop, Owner or Subscription analytics as CSV, XLSX or PDF for the selected range: `AnalyticsExportRepository` reads the same real figures through `AnalyticsRepository` (never mock data; a missing figure fails the export), builds an `ExportDocument` and hands it to the shared `lib/core/data/export/` code: `ExportFileEncoder` (CSV with BOM and formula guard, a minimal XLSX written with `archive`, PDF with `pdf` in Poppins) and `FileDownloadDataSource` (browser download through `package:web`, behind a conditional import so VM tests compile). There is no revenue summary export because no revenue data exists.
- `/notifications` (`lib/features/notifications/`): admin broadcasts are documents in the root `notifications` collection (`AdminNotification`). Setting `status` to `queued` triggers `sendQueuedNotification` in `functions/` (codebase `admin`, region `asia-south1`), which pushes to the audience's shop owners and writes the delivery results back to the document. The same codebase runs `sendDailyReminders` (09:00 daily) for rental, item validity and subscription reminders.
- `/settings` (`lib/features/settings/`; admin profile, staff, roles, platform and activity tabs): admin staff are in `admin`, role permissions in `settings/rolePermissions` and platform settings in `settings/platform`; the activity log and app versions are still `SettingsMockData`. Permissions are `AdminPermission` / `AdminRole` in `lib/core/enums/`, resolved through `lib/core/access/`.

Every module route is wrapped in `AdminAccessGate` for its section, and the sidebar lists only the sections the signed-in admin can open. Integrated modules read and write Firestore directly from their data sources (`cloud_firestore`), load 10 records at a time through `lib/core/data/cursor_pager.dart`, and search with "starts with" queries from `lib/core/data/prefix_search.dart`. Composite indexes are in `firestore.indexes.json`. The `rent_easy` repository deploys its own `firestore.indexes.json` to the same project, so an index either side needs must be in both files.

Architecture: feature-based, inspired by Clean Architecture, **with no Domain layer and no abstract repository interfaces**.

| Concern | Choice |
| --- | --- |
| Structure | Feature folders plus a shared `lib/core/` |
| State management | Cubit (`flutter_bloc`) |
| Dependency injection | GetIt |
| Error handling | `fpdart` |
| Backend | Firebase: Firestore and Auth from the data sources, plus Cloud Functions in `functions/` (codebase `admin`) |

`flutter_bloc`, `get_it`, `fpdart`, `firebase_core`, `firebase_auth` and `cloud_firestore` are in `pubspec.yaml` (`cloud_functions` is not yet), plus `pdf`, `archive` and `web` for file exports. `excel` is not used because it would downgrade `xml`, which `flutter_svg` depends on.

## Flutter and Dart Version

The project uses **Flutter 3.47.7** (bundled Dart SDK 3.13.5; `pubspec.yaml` constraint `sdk: ^3.13.5`). Run it with the global `flutter` command; FVM is not used.

- Always write code compatible with Flutter 3.47.7 and its bundled Dart SDK.
- Do not use deprecated APIs when a supported alternative exists.
- Do not use APIs, packages, or language features incompatible with the project's SDK version.
- Inspect the `pubspec.yaml` SDK constraints before making dependency changes.
- Never upgrade or downgrade Flutter or Dart.
- Preserve the existing project configuration.

## Project Structure

```text
lib/
├── main.dart                     # main(): Firebase init, configureDependencies(), runApp
├── rent_easy_admin.dart          # RentEasyAdmin: app-wide Cubits and MaterialApp
├── firebase_options_dev.dart     # Firebase options for rental-management-dev-9a1b0
│
├── core/
│   ├── access/                   # Role permission resolution and role preview
│   ├── data/                     # Shared data code: admin records, CursorPager, prefix search, Firestore failures
│   ├── enums/                    # Shared enums, including AdminPermission and AdminRole
│   ├── resources/                # images/, strings/, other shared resources
│   ├── di/                       # All GetIt registration (injection.dart)
│   ├── navigation/               # All route configuration
│   ├── theme/                    # app_colors, app_text_styles, app_theme
│   ├── errors/                   # Failure types
│   ├── utils/                    # Reusable helpers (formatters, validators, messenger)
│   └── widgets/                  # Application-wide reusable widgets, including admin_shell/
│
└── features/
    └── {module_name}/            # One folder per dashboard module, for example shops/
        ├── data/
        │   ├── datasources/
        │   ├── models/
        │   └── repositories/
        └── presentation/
            ├── pages/
            ├── state/            # Cubits and states
            └── widgets/          # Feature-specific widgets
```

Additional subfolders are fine for organizing resources. Do not add unnecessary folders or layers.

## Entry Point and Environments

The app targets Flutter Web. There is one environment and one entry point, `lib/main.dart`, with no flavors:

| Environment | Entry point | Firebase |
| --- | --- | --- |
| dev | `lib/main.dart` | `rental-management-dev-9a1b0`, configured by `lib/firebase_options_dev.dart` |

```bash
flutter run -d chrome
flutter build web --release
```

Responsibilities:

- **`lib/main.dart`** initializes Firebase with `DefaultFirebaseOptions.currentPlatform`, registers dependencies with `configureDependencies()`, and calls `runApp(const RentEasyAdmin())`.
- **`lib/rent_easy_admin.dart`** provides the app-wide `AdminSessionCubit`, `RolePreviewCubit` and `PlatformBrandingCubit` and builds the `MaterialApp`.
- The `functions/` Cloud Functions (codebase `admin`, region `asia-south1`) and the scripts in `tool/` use the same project.

Rules:

- Never change the environment configuration unless explicitly requested.
- Do not assume or invent environment names or configurations beyond those above.

## 1. Architecture Rules

- Always follow the established feature-based architecture.
- Shared functionality belongs inside `lib/core/`.
- Feature-specific functionality belongs inside `lib/features/{module_name}/`.
- Add each dashboard module as its own feature folder, for example `lib/features/auth/`.
- Never create a Domain layer.
- Never create abstract repository interfaces.
- Never introduce unnecessary layers or abstractions, or architectural patterns that conflict with this structure.
- Avoid putting feature-specific code inside `core/`.
- Do not change the established architecture without explicit permission.

## 2. Data Flow Rules

The data flow must strictly follow:

```text
UI (Pages / Widgets)
        ↓
Cubit
        ↓
Repository (Concrete implementation)
        ↓
DataSource
        ↓
Firebase (Firestore, Auth, Cloud Functions)
```

### Presentation

- Pages and widgets are responsible for displaying UI.
- Cubits manage presentation state and coordinate operations.
- Widgets must not directly access repositories or data sources.
- Pages must not directly perform backend operations.
- Keep UI and backend responsibilities separate.

### Repository

- Contains feature-specific data coordination and business-related data operations.
- Communicates with the appropriate data source.
- Handles mapping between data sources and presentation-facing models where appropriate.
- Uses concrete classes only. Do not create repository interfaces or abstract repository classes.

### DataSource

- Handles communication with external services.
- Firestore, Firebase Auth and Cloud Functions calls must be implemented here.
- Keep backend-specific implementation details inside data sources.
- Do not put Firebase-specific code inside presentation widgets or Cubits.

### Current Development Stage

The project is **partly integrated**: auth, shop owners, shops, plans, notifications, reports, the dashboard counts, part of analytics and most of settings use Firebase, while the modules listed as mock data in the Project Overview are still at the **UI development stage**. Unless explicitly requested, do not create:

- Firebase backend implementations.
- Cloud Functions.
- API integrations.
- Backend-dependent functionality.
- Firestore collections or database structures.

For UI-only development, use temporary presentation states or mock data only when explicitly needed. Do not introduce backend abstractions just to support UI development.

## 3. State Management Rules

Use `flutter_bloc` with Cubit.

- Use Cubit for feature-level state management.
- Keep state management inside `presentation/state/`.
- Keep Cubits focused on their respective features.
- Do not put UI logic inside repositories.
- Do not put backend logic inside Cubits.
- Use immutable states.
- Follow consistent naming: `{module}_cubit.dart`, `{module}_state.dart`, for example `shops_cubit.dart` and `shops_state.dart`.
- Do not use Provider, Riverpod, or other state management solutions unless explicitly requested.

## 4. Dependency Injection Rules

Use GetIt for dependency injection.

- Centralize all dependency registration inside `core/di/`.
- Register dependencies in the correct order: data sources, then repositories, then Cubits.
- Do not instantiate dependencies manually inside widgets or pages.
- Do not use unnecessary global service instances.
- Use dependency injection whenever a dependency needs to be shared or managed.
- Dependency initialization must complete before `runApp()`.

## 5. Error Handling Rules

Use `fpdart` for functional error handling.

- Prefer `Either<Failure, T>` for operations that can fail.
- Use appropriate failure types defined inside `core/errors/`.
- Keep error handling consistent across features.
- Avoid throwing exceptions for expected application failures.
- Convert external exceptions into meaningful application failures at the appropriate layer.
- Avoid repetitive error-handling implementations.
- Keep failure handling separate from presentation logic.
- Do not introduce another error-handling library or pattern unless explicitly requested.

## 6. Core Reusability Rules

Before creating any new shared component, utility, or helper:

1. Check whether a similar implementation already exists in `core/`.
2. Check whether an existing widget can be extended or reused.
3. Check existing utilities and helper functions.
4. Check existing constants and resources.
5. Reuse existing implementations whenever possible.

Avoid duplicate implementations.

### Shared Widgets

- Reusable application-wide widgets go inside `core/widgets/`.
- Feature-specific widgets stay inside their feature's `presentation/widgets/`.
- Do not create duplicate widgets when an existing shared widget can be reused.
- Common UI components must be reusable across dashboard modules whenever appropriate.
- Do not put feature-specific UI components inside `core/widgets/`.
- Wherever a shop owner, shop or admin avatar sits beside their name, use the shared `AppInitialsAvatar` (initials only; no profile picture field is used yet). If profile pictures are added, add the image support to `AppInitialsAvatar` instead of creating another avatar widget.

### Utilities

- Reusable helper functions belong inside `core/utils/`.
- Avoid duplicating utility methods across features.
- Keep utilities focused and reusable.
- Check for existing utility methods before implementing new ones.

### Resources

- Centralize images, icons, strings, and other shared resources inside `core/resources/`.
- Never use asset paths directly in code. Add every asset path to `AppImages` (`core/resources/images/app_images.dart`) and reference that constant.
- Reuse centralized resources wherever possible.

## 7. UI Component Organization and Widget Extraction

**Important: always follow this when creating or modifying screens.**

Keep the main page file small, clean, and readable. Never implement an entire complex screen inside one large page file.

### Widget Extraction

- Break complex UI sections into smaller, focused widgets.
- Extract logically independent UI sections into separate widget files.
- Keep the main page responsible primarily for composing the screen from smaller widgets.
- Avoid unnecessarily large `build()` methods.
- Use meaningful widget names that describe their responsibilities.
- Extract widgets whenever doing so improves readability, maintainability, or reusability.
- Avoid excessive extraction of trivial one-line UI elements.

### Widget Placement

**Application-wide reusable widgets** go in `lib/core/widgets/`:

- Common buttons, text fields, loading indicators, dialogs, and app bars.
- Common empty-state and error-state widgets.
- Other reusable application-wide components.

**Feature-specific widgets** go in `lib/features/{module_name}/presentation/widgets/`:

- Module-specific dashboard sections.
- Module-specific form sections.
- Feature-specific cards and UI components.

### Before Creating a New Widget

1. Check whether an equivalent widget already exists in `core/widgets/`.
2. If it exists, reuse it instead of creating another implementation.
3. If a new widget can be reused across multiple features, place it inside `core/widgets/`.
4. If it is specific to one feature or screen, place it inside that feature's `presentation/widgets/`.

### Main Page Responsibilities

The main screen file should:

- Compose the overall screen layout.
- Organize and arrange extracted widgets.
- Connect the appropriate Cubit state to the UI.
- Handle screen-level interactions when appropriate.

It should not contain hundreds of lines of unrelated widget implementations.

**Goal:** every screen is modular, readable, maintainable, and easy to modify without making the main page file unnecessarily large.

### Safe Area and System Bars

**Always consider these when building UI, especially when creating a new screen.**

- Use `SafeArea` so content stays clear of the status bar, notches, and navigation bar. Backgrounds may extend behind the system bars, but content must not.
- Set the status bar and navigation bar colors with `AnnotatedRegion<SystemUiOverlayStyle>`, including icon brightness, so they match the screen and the icons stay readable.
- Take these colors from the theme. Do not hardcode them.

### Overflow Handling

- Always consider the possibility of overflow when building UI, including long text, small screens, and large system font sizes.
- Choose overflow fixes with UX in mind. The user should still be able to see the full content.
- Do not use `TextOverflow.ellipsis` or other truncation as the default fix, because it hides text from the user. Prefer layouts that adapt, such as wrapping text onto more lines, `Flexible` or `Expanded`, `Wrap`, or scrolling.

## 8. Theme and Styling Rules

The centralized theme system lives inside `lib/core/theme/`:

```text
lib/core/theme/
├── app_colors.dart
├── app_text_styles.dart
└── app_theme.dart
```

**The application theme has been provided and implemented.** Ink (sidebar selection, primary text) `#171717`, page background `#EFEEEA`, content background `#F8F7F4`, white surfaces, plus status and pill colors. Every text style uses Poppins. The app is light only: `AppTheme.light` with `ThemeMode.light`; there is no dark theme.

Poppins (400, 500, 600) is bundled in `assets/fonts/` and registered in `pubspec.yaml`. Add other weights before using them.

- `AppColors`: every raw color.
- `AppTextStyles`: the font family and all text styles.
- `AppTheme`: `AppTheme.light` plus shape, size and motion tokens (`radiusSmall/Medium/Large`, `radiusCard`, `radiusDialog`, `buttonHeight`, `fieldHeight`, sidebar and dialog sizes, `pageTransition*`).

Rules:

- Use `AppColors` for colors.
- Use `AppTextStyles` for typography.
- Show IDs and phone numbers with the `AppTextStyles` styles already used for them in tables and detail fields; add a dedicated style to `AppTextStyles` rather than styling them inline.
- Use `AppTheme` for application theme configuration, and its tokens for radii, sizes and spacing.
- The app is light only. Do not add dark-mode handling unless explicitly requested.
- Never hardcode colors inside widgets.
- Never duplicate text styles.
- Do not use arbitrary font sizes, font weights, or colors when centralized styles already exist.
- Prefer extending existing theme definitions over creating feature-specific global styling systems.
- Respect the established application design system.
- If a required style or color does not exist, add it to the appropriate centralized theme file instead of hardcoding it inside a widget.

## 9. Navigation Rules

- Centralize navigation configuration inside `core/navigation/`.
- Do not scatter route definitions throughout the application.
- Follow the existing navigation implementation once one exists.
- Keep feature pages independent of navigation implementation details wherever possible.
- Avoid defining the same route in multiple places.
- A system or browser back gesture never leaves the app or returns to the login page: `AppRoutes.onGenerateInitialRoutes` opens only the route for the browser URL, without the login route underneath (routes are matched by path, a detail page reads its record ID from the query string, for example `/shops/details?id=…` through `AppRoutes.shopDetailsFor`, and `/` or an unknown URL opens login), `AppPageRoute.popDisposition` turns the first route's `bubble` into `doNotPop`, and `AdminAccessGate` sends a back gesture on the first route to the admin's `homeRoute` (their first accessible section, normally the Dashboard), doing nothing when already there. Pushed pages still pop normally. The login page is reached only by logging out or by a signed-out session (`AdminAccessGate`'s redirect).
- `MaterialApp` builds every route through `AppRoutes.onGenerateRoute` as an `AppPageRoute` (`core/navigation/app_page_route.dart`). Shell pages swap with no route animation, so the sidebar and top bar never move. `AdminShell` fades and slides only its content through `AdminContentTransition`, which plays on page entry and when a page above it is popped (via `AppRoutes.observer`); switching tabs within a page does not replay it. Tabs use the shared `AppSegmentedTabs`. Only the login and account recovery routes fade the whole page (`fadesWholePage`). Use the `AppTheme.pageTransition*` tokens for page motion and do not add per-page route transitions.

## 10. Naming Conventions

- Files: `snake_case.dart`
- Classes: `PascalCase`
- Variables and methods: `camelCase`
- Constants: follow the existing project convention.
- Cubits: `{Feature}Cubit`
- States: `{Feature}State`
- Repositories: `{Feature}Repository`
- Data sources: `{Feature}RemoteDataSource` or an appropriate descriptive name.
- Module pages: `{module}_page.dart`, for example `shops_page.dart`

Use descriptive names that reflect actual responsibilities. Keep feature-specific functionality within its respective feature.

## 11. Flutter Development Standards

- Write clean, readable, maintainable Dart code.
- Follow SOLID principles where appropriate, without unnecessary abstraction.
- Prefer small, focused widgets, and extract reusable widgets when appropriate.
- Avoid large monolithic widgets and unnecessarily large screen files.
- Avoid unnecessary rebuilds.
- Dispose controllers, subscriptions, and other resources correctly.
- Handle loading, success, empty, and error states.
- Write null-safe Dart code.
- Avoid unnecessary dependencies.
- Follow Flutter 3.47.7 and Dart best practices.
- Maintain existing project conventions.
- Do not add code comments unless explicitly asked.

## 12. Important Development Restrictions

- Never modify existing functionality without understanding its dependencies.
- Never introduce new packages without a valid reason.
- Never duplicate existing utilities, widgets, theme definitions, or constants.
- Never bypass Cubit to access repositories directly from UI.
- Never communicate with Firebase directly from presentation widgets.
- Never create Cloud Functions unless explicitly requested.
- Never create a Domain layer.
- Never introduce abstract repository classes.
- Never move shared functionality into feature folders, or feature-specific functionality into core, without a clear reason.
- Never implement a complete complex screen inside one large Dart file.
- Always extract appropriate UI sections into separate widget files.
- Always check and reuse common widgets from `core/widgets/`.
- Never change the Flutter SDK version.

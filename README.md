# CookWhat?

**Easy meals from what you already have**

CookWhat? is a cross-platform mobile and web application for students who live alone and cook with limited ingredients and budget. The user enters the ingredients available in the kitchen, and the app ranks a catalogue of quick, student-friendly meals by how well they match, showing exactly what is missing for each one. A community feed, favorites, ratings and a full administration panel complete the product.

## Table of Contents

1. [Live Application](#live-application)
2. [Key Features](#key-features)
3. [Screenshots](#screenshots)
4. [Architecture and Technology](#architecture-and-technology)
5. [Ingredient Matching](#ingredient-matching)
6. [Getting Started](#getting-started)
7. [Testing](#testing)
8. [Deployment](#deployment)
9. [Project Structure](#project-structure)
10. [Team](#team)

## Live Application

| Component | Address |
|---|---|
| Web application | <https://cookwhat-ten.vercel.app> |
| REST API | <https://dinner-api-lake.vercel.app> |
| Application source | <https://github.com/SushiUchihah/cookwhat> |
| API source | <https://github.com/SushiUchihah/dinner_api> |

The web version runs in any modern browser on a phone or a computer. The same code base builds native Android and iOS applications.

## Key Features

**For users**
- Ingredient-based suggestions: quick-add chips for common items, or free text with several ingredients separated by commas
- Ranking of 50 student-friendly meals by match quality, with main, required and optional ingredients, interchangeable "any one of" groups and ingredient aliases
- Filters and sorting: best match, ready to cook, easiest, quickest and top rated; category; cooking time; and a "nothing to buy" mode
- Meal detail with ingredient status, optional extras and a tick-off shopping list
- Seasoning check when a meal is opened: skip, substitute or add to the shopping list
- Step-by-step cooking with built-in timers and embedded YouTube videos
- Ratings (1 to 5 stars), comments and favorites
- Explore: a community feed with photo posts, hashtags, likes and comments
- Registration and login with input validation, and editable profile

**For administrators**
- Role-based administration panel, visible only to admin accounts
- Create, edit, delete and search meals, ingredients, categories, users, posts and photos
- Meal editor with photo upload from gallery or camera, optional YouTube link, difficulty, categories and ingredient roles

## Screenshots

### Search and discovery

Login, the home screen with the ingredient search and meal suggestions, the quick-add ingredient chips, and the filter sheet.

![Search and discovery](docs/screenshots/01-search-and-discovery.png)

### Meals, favorites and community

A meal detail page with ingredient status and shopping list, the favorites list, and the Explore community feed with hashtags.

![Meals, favorites and community](docs/screenshots/02-meals-favorites-community.png)

### Administration panel

Meal management, the meal editor, the ingredient catalogue with aliases, and category management.

![Administration panel](docs/screenshots/03-admin-panel.png)

## Architecture and Technology

| Layer | Technology |
|---|---|
| Client | Flutter (Material 3), Dart |
| Networking | `http` |
| Media | `image_picker` |
| External links | `url_launcher` |
| Backend | [`dinner_api`](https://github.com/SushiUchihah/dinner_api): Express with TiDB (MySQL-compatible), deployed on Vercel |
| Authentication | Bearer token issued at login; the user role (admin or regular user) controls access to the administration panel |
| Security | Passwords hashed with bcrypt, JWT bearer tokens, admin check on every protected request |
| Media storage | Vercel Blob (meal and post photos) |
| Hosting | Vercel (web build and API) |

The client communicates with the backend over a REST API. The API address is defined in a single file, `lib/config.dart`.

## Ingredient Matching

Matching is implemented in `lib/matcher.dart` and covered by unit tests. Each meal stores its ingredients with a role (main, required or optional), an optional swap group in which any one item is sufficient, an optional substitute, and a seasoning flag. Seasonings and optional items do not count as missing. Meals are classified into tiers, from a perfect match and cookable now, through meals that use all available ingredients but need additional purchases, to partial matches. The tiers drive the default ordering on the home screen.

## Getting Started

### Prerequisites

- Flutter SDK compatible with Dart `^3.13.2`
- Android Studio or Xcode for native targets, or Chrome for the web target

### Installation

```bash
git clone https://github.com/SushiUchihah/cookwhat.git
cd cookwhat
flutter pub get
```

### Configuration

The backend address is set in `lib/config.dart`:

```dart
const String baseUrl = 'https://dinner-api-lake.vercel.app';
```

To use a locally hosted backend, set `baseUrl` to its address.

### Run

```bash
flutter run               # connected Android device or emulator
flutter run -d chrome     # web browser
```

## Testing

```bash
flutter test
```

Unit tests cover ingredient matching (`matcher_test.dart`), cooking step parsing (`steps_test.dart`), YouTube link handling (`youtube_test.dart`) and post and hashtag logic (`posts_test.dart`), together with a widget test.

## Deployment

The web version is built and published to Vercel with the PowerShell script `deploy-web.ps1`, which runs `flutter build web --release` and deploys the output with the Vercel CLI.

```powershell
.\deploy-web.ps1
```

## Project Structure

```
lib/
  main.dart, theme.dart, config.dart, session.dart, api.dart
  matcher.dart            Ingredient matching and ranking
  steps.dart, youtube.dart
  home_screen.dart, recipe_detail_screen.dart, favorites_screen.dart
  explore_screen.dart, posts/        Community feed and posts
  login_screen.dart, register_screen.dart, profile_screen.dart
  admin/                  Administration panel and meal editor
test/                     Unit and widget tests
assets/                   Bundled data (kitchen tips)
web/, android/, ios/, windows/, macos/, linux/   Platform targets
deploy-web.ps1            Web build and deployment
```

## Team

Developed at Rangsit University.

| Name | Student ID | Role | Responsibility |
|---|---|---|---|
| Phone Myat Thar | 6702884 | Frontend: Flutter Screens and UI/UX | Theme, navigation, forms and validation, ingredient search and ranked meal list, meal detail with seasoning check, shopping list and step timers, community feed, favorites, profile, reusable widgets and tests |
| Pan Thu Zaw | 6704913 | API and Database: CRUD | Table design for recipes, ingredients, categories, reviews, favorites and posts; CRUD routes for meals, ingredients, categories, ratings, favorites, posts, hashtags, likes and comments; administration CRUD; the administration panel in the app |
| Zaw Bo Bo Myint | 6703928 | Backend and Deployment: Server, Security, Data and Hosting | Express server and TiDB connection; registration and login with bcrypt and JWT; admin authorization; photo upload to Vercel Blob; seed data for the 50 meals; bulk photo and video loading; Vercel deployment of the API and the web build |

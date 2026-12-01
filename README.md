# CookWhat? 🍳

A Flutter app for students living alone: type what you have (egg, mama, tuna…) and it
suggests quick, easy meals you can cook now, or with just one or two things to buy.

## Features
- **Smart suggestions**: ranks 50 student-friendly meals by how well they match your
  ingredients (main / needed / optional ingredients, "any one of" swaps, chicken types)
- **Seasoning check** when you open a meal: skip it, swap it, or add it to the shopping list
- **Step-by-step cooking** with built-in timers and YouTube videos
- **Ratings & comments** (1–5 stars) and **❤️ Favorites**
- **Explore**: a community feed with photo posts, #hashtags, likes and comments
- **Admin panel**: add, edit, delete and search meals, ingredients, categories, users, posts and photos
- Login / register with validation, warm yellow theme

## Tech
Flutter (Material 3) · `http` · `image_picker` · `url_launcher`  
Backend: [dinner_api](../dinner_api) (Express + TiDB, deployed on Vercel)

## Try it
- **In a browser (phone or laptop):** https://cookwhat-ten.vercel.app
- **API:** https://dinner-api-lake.vercel.app

## Run
1. Set the API address in `lib/config.dart` (`baseUrl`)
2. `flutter pub get`
3. `flutter run` (Android) or `flutter run -d chrome` (browser)

Tests: `flutter test`  
Publish the web version: `.\deploy-web.ps1`

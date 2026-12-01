# app

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Cloudflare Pages

Configure the Pages project with `app` as its root directory, run
`bash ./cloudflare-build.sh` as the build command, and set `build/web` as the
output directory. The script installs the pinned Flutter SDK before building
the static web app. Add `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` as build
variables for both Production and Preview (or use `SUPABASE_ANON_KEY` for the
key). These are public client values; never use the Supabase `service_role`
key in the web build.

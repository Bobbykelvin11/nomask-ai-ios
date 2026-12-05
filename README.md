# NoMask AI for iPhone

An unsigned iOS app for [nomask.ai](https://nomask.ai). It opens the official site in a full-screen, app-like view so you can chat, sign in, and stay logged in on your iPhone.

This is an unofficial companion app. It is not made by NoMask.

## Why a site wrapper?

NoMask has a documented, OpenAI-compatible API at `https://api.nomask.ai/v1`, but it needs a paid prepaid API key. The free plan (15 chat messages a day, no account required) only works on the website. This app uses that official website, not private endpoints or copied tokens, and wraps it in a native-feeling shell.

## What you get

- Native launch screen, navigation bar, and a bottom tab bar: **Chat**, **New Chat**, **History**, and **Settings**
- Chat history and new chats are driven through the site's own screens and buttons
- Logins and cookies are kept in a persistent website data store
- Pull to refresh, swipe back and forward, Back and Reload controls
- File and photo uploads, camera, and microphone (with permission prompts)
- Downloads open a share sheet
- Google and email sign-in stay inside the app. Other links open in an in-app window with a Close button, not in Safari
- A friendly Retry screen if you are offline or a page fails to load
- Site header, footer, and banners are hidden where possible, pinch-zoom and link previews are off, and a native spinner shows while a page loads

## Sign in

NoMask’s login page offers **Continue with Google** (`/auth/google/login`, then `accounts.google.com`, then back to `/auth/google/callback`) and **email and password** on the same screen.

This app keeps that whole flow in a `WKWebView` that uses a Mobile Safari user agent (no `wv` marker and no app name in the UA), a persistent website data store, and a shared process pool. Pop-ups such as `window.open` or `target=_blank` open as a child web view in a sheet that can call `window.close`. Logins are saved on the phone and should still be there after you close the app.

If Google still refuses the sign-in (it sometimes blocks embedded browsers even when the user agent looks like Safari), the app shows a note and offers email login, a retry, and a system sign-in window (`ASWebAuthenticationSession`). That system window may not be able to hand the session back, because this unofficial app cannot claim `nomask.ai` as an associated domain.

## Install

1. Download the `NoMaskAI.ipa` artifact from the latest GitHub Actions run.
2. Sideload it with [Sideloadly](https://sideloadly.io) or [AltStore](https://altstore.io) using a free Apple ID.
3. On iPhone, trust the developer in Settings → General → VPN & Device Management if you are asked.

Free Apple ID installs expire every 7 days. Re-sideload to refresh.

## Build

GitHub Actions on `macos-15` generates the icon, runs [XcodeGen](https://github.com/yonaskolb/XcodeGen), and archives with `CODE_SIGNING_ALLOWED=NO`.

```bash
python3 scripts/generate_icon.py
xcodegen generate
xcodebuild archive -project NoMaskAI.xcodeproj -scheme NoMaskAI \
  -configuration Release -destination 'generic/platform=iOS' \
  -archivePath NoMaskAI.xcarchive \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""
```

## Limits

- Guest chat on the site is limited to 15 messages a day on the free plan (NoMask's own limit).
- The official API is prepaid, so this app does not talk to `api.nomask.ai` unless you use the site itself after signing in.
- If NoMask changes their layout, a few hidden banners or the History / New Chat buttons may need a follow-up update.
- Camera, microphone, and Photos access are only used when you attach or record something in chat.

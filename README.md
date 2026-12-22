# ScamGuard Global
Check links, QR text, messages and sandbox payment references **before** you pay.

## Inspiration and features
Scams rely on speed. Instant local heuristics flag risks, and an optional Gemini review adds a second opinion that can raise a score but never lower it. Built with Flutter Web.

## Run
    flutter create . --platforms=web --project-name scamguard_global
    flutter pub get
    flutter test test/risk_test.dart
    flutter run -d chrome --dart-define-from-file=.env

Copy `.env.example` to `.env` first.

## Deploy
Push to `main`, then set repository Settings > Pages > Source to **GitHub Actions**.

## Gemini key
Sign in at https://aistudio.google.com/apikey and choose **Create API key**. On the live site, paste it in the Settings tab. Do not build it into a public deployment: anyone could extract it. Override the model with `--dart-define=GEMINI_MODEL=...`.

## Safety
Never enter real bank or card credentials. Only sample data is used: `SBX-MERCHANT-001` (verified), `SBX-MERCHANT-666` (reported). The map, user and initial history are demo content. A low score is not a guarantee.

## Limits and next steps
No camera or QR image decoding, screenshot OCR, voice input or saved history yet. No Kotlin module.



                                   

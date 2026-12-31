# LocaLLM Quickstart Guide

Get **LocaLLM (`localm`)** running on Android or desktop in minutes — with both **Vercel AI Gateway** cloud routing and **on-device offline Small LM (`llamadart` + SQLite)** support.

---

## 1. Prerequisites

- Flutter SDK `>= 3.44.0` / Dart SDK `>= 3.10.7`
- Android NDK `27.0.12077973` (`minSdk >= 24`) for Android builds
- A Supabase project (optional for pure offline testing; required for Auth, Rooms, and Cloud Sync)
- A **Vercel AI Gateway** API key (`AI_GATEWAY_API_KEY`) for cloud inference

---

## 2. Clone & Install

```bash
git clone https://github.com/Harshit16g/localm.git
cd localm
flutter pub get
```

---

## 3. Environment Variables

Copy `.env.example` to `.env`:

```bash
cp .env.example .env
```

Update `.env`:

```env
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_ANON_KEY=your-anon-key-here
SUPABASE_SERVICE_KEY=

GOOGLE_WEB_CLIENT_ID=your-google-web-client-id.apps.googleusercontent.com
APP_REDIRECT_URI=io.locallm.app://login-callback/

AI_GATEWAY_API_KEY=your-vercel-ai-gateway-api-key
AI_GATEWAY_BASE_URL=https://ai-gateway.vercel.sh/v1
AI_GATEWAY_MODEL=google/gemini-2.5-flash-lite
```

> **Note:** On **Vercel AI Gateway**, models use the `provider/model-name` convention (for example `google/gemini-2.5-flash-lite`, `alibaba/qwen3.7-flash`, `openai/gpt-5-nano`, `meta/llama-3.1-8b`, or `nvidia/nemotron-3.5-lightning-free`).

---

## 4. Database Setup (Supabase)

Run the migrations under `supabase/migrations/` in chronological order in your Supabase SQL Editor (or run `supabase db push`):

1. `20250114_create_profiles.sql`
2. `20250115_add_theme_config.sql`
3. `20250116_update_handle_new_user.sql`
4. `20250117_create_tabl_ai_tables.sql` *(creates `localbook_transactions`, `krishibot_advice`, `medguide_conditions`, `tutorbot_qa`, `salesbuddy_inventory`, `salesbuddy_sales` + seed rows)*
5. `20250118_collaborative_platform.sql`
6. `20250119_fix_rls_policies.sql` → `20250123_nuclear_rls_reset.sql`

---

## 5. Offline On-Device Small LM Setup

1. Launch the app and open **AI Hub** -> tap the **Settings (`tune`)** icon in the top-right header.
2. Under **On-Device Small LM (Offline GGUF)**, pick a quantized model:
   - **SmolLM2 135M Instruct** (`~101 MB`) — fastest download / budget Android devices
   - **SmolLM2 360M Instruct** (`~258 MB`) — recommended everyday balance
   - **Qwen3 0.6B** (`~378 MB`) — stronger offline reasoning & tool calling
   - **Qwen2.5 0.5B Instruct** (`~469 MB`) — multilingual / Hindi-friendly
3. Tap **Download & Load GGUF** (or provide an existing `.gguf` file path on `/sdcard/`).
4. Once downloaded, switch Inference Mode to **Auto** or **Offline Edge** — queries, farm advisories, ledger entries, and sales logging will run **100% offline** via `llamadart` + local SQLite and sync automatically when internet returns.

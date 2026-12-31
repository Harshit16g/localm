<div align="center">

<img src="docs/images/hero-banner.png" alt="LocaLLM Hero Banner" width="100%" />

# LocaLLM (`localm`)

**Offline-First Edge AI Assistant for Farmers, Rural Commerce & Community Collaboration**

[![Flutter](https://img.shields.io/badge/Flutter-3.44+-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.10.7+-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![On-Device LLM](https://img.shields.io/badge/Edge_LM-llamadart_GGUF-10B981)](https://pub.dev/packages/llamadart)
[![Cloud Gateway](https://img.shields.io/badge/Cloud-Vercel_AI_Gateway-F59E0B)](https://vercel.com/ai-gateway)
[![Backend](https://img.shields.io/badge/Backend-Supabase_+_SQLite-3ECF8E?logo=supabase&logoColor=white)](https://supabase.com)

</div>

---

## Overview

**LocaLLM** (repository: **`localm`**) is a hybrid offline-first Flutter application engineered for farmers, agri-input retailers, and rural communities where cellular connectivity is intermittent or unavailable.

- **Works Offline on Device:** Processes natural-language instructions using compact quantized **GGUF Small Language Models** (`SmolLM2 135M / 360M`, `Qwen3 0.6B`, `Qwen2.5 0.5B`) via [`llamadart`](https://pub.dev/packages/llamadart) (`llama.cpp`), backed by a **deterministic offline instruction parser** and **persistent local SQLite (`sqflite`)** storage.
- **Unified Cloud Routing via Vercel AI Gateway:** Routes online inference through `https://ai-gateway.vercel.sh/v1` with streaming SSE, `<think>` reasoning drawers, tool calling, and runtime switching across Google, OpenAI, Alibaba Qwen, Meta Llama, and NVIDIA free-tier models.
- **Automatic Sync Queue:** Offline financial ledger entries, stock adjustments, and retail sales are stored locally in SQLite with `sync_status = 'pending'` and flush cleanly to Supabase PostgreSQL once connectivity returns.

---

## Hybrid Edge-Cloud Architecture

<div align="center">
<img src="docs/images/hybrid-architecture.png" alt="LocaLLM Hybrid Edge-Cloud Architecture" width="100%" />
</div>

### Routing Policy (`ConnectivityService` + `AiRepositoryImpl`)

1. **`Auto (Cloud -> Local)`** *(default)*: Uses **Vercel AI Gateway** when online and configured; automatically fails over to the **On-Device GGUF Small LM** (or **Offline Rule Engine + SQLite**) when offline or unreachable.
2. **`Vercel Cloud`**: Forces cloud routing via `https://ai-gateway.vercel.sh/v1/chat/completions`.
3. **`Offline Edge`**: Strictly executes on device (`llamadart` + `sqflite`) with zero network traffic.

---

## Specialized Assistants & Offline Modules

| Module | Domain | Capabilities & Offline Tools |
| :--- | :--- | :--- |
| **🌾 KrishiBot** | Agriculture | Crop disease diagnostics (e.g., Wheat Yellow Rust), fertilizer NPK schedules, irrigation stages, pest control (`krishibot_get_advice` + seeded SQLite agronomic catalog). |
| **📊 LocalBook** | Farm & Shop Ledger | Log income/expenses and compute net cash flow offline or online (`localbook_add_transaction`, `localbook_get_summary`). |
| **📦 SalesBuddy** | Inventory & POS | Track stock quantities, log retail sales with automatic inventory decrement, and queue sync (`salesbuddy_log_sale`, `salesbuddy_get_inventory`, `salesbuddy_update_inventory`). |
| **🩺 MedGuide** | Rural First-Aid | Instant offline protocols for heat exhaustion, burns, wounds, and pesticide exposure (`medguide_get_first_aid`). |
| **📚 TutorBot** | Education | Offline science and math Q&A explanations (`tutorbot_get_explanation`). |
| **🗣️ LangBridge** | Regional Translation | Translate advisories, contracts, and worker messages across Hindi, Tamil, Telugu, Kannada, Bengali, etc. (`langbridge_translate`). |

In addition, **LocaLLM Threads** and **Collaborative Discussions (`RoomsScreen`)** support multi-user group rooms, proposal approvals into public threads, and an embedded AI collaborator.

---

## Supported Models

### On-Device Small LMs (Offline GGUF via `llamadart`)

| Preset | Model Artifact | Size | Best For |
| :--- | :--- | :--- | :--- |
| `smollm2-135m` | `unsloth/SmolLM2-135M-Instruct-GGUF` (`Q4_K_M`) | ~100.6 MB | Ultra-fast triage on low-RAM Android phones |
| `smollm2-360m` | `unsloth/SmolLM2-360M-Instruct-GGUF` (`Q4_K_M`) | ~258.1 MB | Recommended speed/accuracy balance |
| `qwen3-0.6b` | `unsloth/Qwen3-0.6B-GGUF` (`Q4_K_M`) | ~378.3 MB | Stronger reasoning & structured tool calling |
| `qwen2.5-0.5b` | `Qwen/Qwen2.5-0.5B-Instruct-GGUF` (`Q4_K_M`) | ~468.6 MB | Multilingual / Hindi & regional language support |

You can download presets directly from HuggingFace inside **AI Settings** or point to any local `.gguf` file on device storage.

### Cloud Models via Vercel AI Gateway (`https://ai-gateway.vercel.sh/v1`)

All presets are verified against `GET https://ai-gateway.vercel.sh/v1/models` and support `tool-use`:

| Model ID | Context | Input / Output (per 1M tokens) | Notes |
| :--- | :--- | :--- | :--- |
| `google/gemini-2.5-flash-lite` *(default)* | 1M | `$0.10 / $0.40` | Fast, multilingual (Hindi/regional), tool-use |
| `alibaba/qwen3.7-flash` | 991K | `$0.03 / $0.13` | Ultra-low-cost reasoning + structured output |
| `openai/gpt-5-nano` | 400K | `$0.05 / $0.40` | Fast OpenAI reasoning + tool calling |
| `openai/gpt-4o-mini` | 128K | `$0.15 / $0.60` | Proven tool calling & structured markdown |
| `meta/llama-3.1-8b` | 128K | `$0.22 / $0.22` | Open-weights low-latency inference |
| `meta/llama-4-scout` | 128K | `$0.17 / $0.66` | Multimodal open-weights model |
| `nvidia/nemotron-3.5-lightning-free` | 1M | Free Tier (`$0 / $0`) | Zero-cost reasoning & tool-use tier |

Users can also tap **Check Live Models** inside **AI Settings** to dynamically inspect and select any tool-capable language model currently offered by Vercel AI Gateway.

---

## Project Structure

```text
lib/
├── main.dart                                      # App initialization & BLoC/Repository DI
├── auth_gate.dart                                 # Supabase auth session gate
├── core/
│   ├── config/ai_gateway_config.dart              # Vercel Gateway + GGUF model catalogs
│   ├── local_db/local_database.dart               # Persistent SQLite store + sync queue
│   ├── services/
│   │   ├── connectivity_service.dart              # Online/offline state & InferenceMode
│   │   ├── local_llm_service.dart                 # llamadart GGUF engine & tool loop
│   │   ├── offline_instruction_parser.dart        # Zero-model offline instruction parser
│   │   ├── vercel_gateway_client.dart             # OpenAI-compatible Vercel Gateway client
│   │   ├── ideas_service.dart                     # Local saved insights ledger
│   │   └── local_auth_service.dart                # Biometric lock helper
│   └── sync/sync_service.dart
├── features/
│   ├── ai/                                        # AI Hub, Assistant Detail, Chat & Settings Sheet
│   ├── auth/                                      # Supabase Email & Google OAuth
│   ├── home/                                      # LocaLLM Threads feed
│   ├── profile/                                   # Profile CRUD + Saved Ideas
│   ├── rooms/                                     # Collaborative Discussions + AI Room Agent
│   ├── search/                                    # Cross-app search
│   └── shell/                                     # 5-tab main navigation shell
supabase/migrations/                               # PostgreSQL schemas & RLS policies
```

---

## Quick Setup

1. **Install dependencies:**
   ```bash
   flutter pub get
   ```
2. **Configure `.env`:**
   ```bash
   cp .env.example .env
   ```
   Fill in your `SUPABASE_URL`, `SUPABASE_ANON_KEY`, and `AI_GATEWAY_API_KEY` (from Vercel AI Gateway).
3. **Apply Supabase SQL migrations:**
   Run the scripts in `supabase/migrations/` in order inside your Supabase SQL Editor (or via `supabase db push`), starting with `20250114_create_profiles.sql` through `20250123_nuclear_rls_reset.sql`. See [QUICKSTART.md](QUICKSTART.md) for details.
4. **Run on Android / Desktop:**
   ```bash
   flutter run
   ```
5. **Run unit tests:**
   ```bash
   flutter test
   ```

---

<div align="center">
<img src="assets/images/locallm-logo.png" alt="LocaLLM Icon" width="72" />
<br/>
<sub>Built with Flutter, llamadart (llama.cpp), SQLite, Vercel AI Gateway, and Supabase.</sub>
</div>

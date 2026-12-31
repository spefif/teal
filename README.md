# Teal by spefifjid — Live Supabase Offline-First Edition (v4.2)

## What's Fixed in v4.2 (Consolidated)
1. **Single Consolidated SQL Schema (`sql/supabase_schema_v4_2.sql`)**
   - Combines the full schema, all `v4.1` RLS/trigger hardening, and every `v4.2` fix into one idempotent SQL script. Safe to run fresh or re-run over an existing `v4.0`/`v4.1` database.
2. **Pre-Invited Email Sign-In & Device RLS Edge Cases Fixed**
   - Added `SECURITY DEFINER` RPC `bind_my_member()` so pre-invited staff signing in directly with their email automatically bind `auth_user_id` even with `team_update` locked to `OWNER`.
   - Fixed `device_select` and `open_logs_select` policies to check `member_id = (my_member()).id`.
3. **True Server-Side Cost & Profit Protection (Closes API Leak)**
   - Revoked direct REST `SELECT` on `products.cost_price`, `sales.total_cogs`, `sales.total_profit`, `sale_items.unit_cost`, and `purchase_orders.unit_cost` from `authenticated` and `anon`.
   - Replaced 7 separate sync `SELECT` queries with **one fast `pull_shop_snapshot(p_device_id)` RPC** that masks cost & profit fields to `0` on the server whenever `my_can('cost')` is false.
   - Added `stamp_sale_item_cost()` server trigger on `sale_items` so Attendants (who never receive `cost_price`) still produce 100% accurate server-computed COGS & Gross Profit for the Owner.
4. **Server-Enforced Device Revocation, In-App Device Restore & Member Deactivation**
   - App sends `x-teal-device-id` on every Supabase request; `my_member()` blocks revoked devices at PostgreSQL RLS even on modified clients.
   - **Restore Device Access** button added directly inside **Devices & Locations** (`set_device_revoked` RPC) — no more editing `is_revoked` in Supabase Table Editor.
   - **Deactivate / Reactivate Member** added inside **Team & Roles** (`set_member_active` RPC) — deactivating immediately revokes all that member's devices and locks out their `auth.uid()` at RLS.
5. **Non-Negative Stock & Offline Oversell Audit**
   - `RecordSaleScreen` prevents selling beyond live `availableStock`.
   - `apply_move()` recalculates exact net stock from `stock_movements`, clamps `products.quantity >= 0` (never goes negative), and records any multi-device offline conflict in `products.oversell_deficit` with an **OVERSELL • AUDIT** badge in Inventory & Product Detail while keeping voids and restocks 100% exact.

## Setup & Run (`C:\develop\stocklite`)
1. Run **`sql/supabase_schema_v4_2.sql`** once in **Supabase Dashboard → SQL Editor → Run** (keep **Confirm email** enabled in Supabase Auth).
2. Copy `lib/`, `assets/`, `sql/`, `env.json`, and `run.ps1` into `C:\develop\stocklite\` (keep your `material_ui:` line in `pubspec.yaml` and ensure `env.json` is in `.gitignore`).
3. Run:
   ```powershell
   cd C:\develop\stocklite
   flutter pub get
   flutter analyze
   .\run.ps1
   ```

## v4.3
In the Supabase SQL Editor run the v4.2 schema, then `sql/v4_3_fixes.sql`.

Android (`android/app/src/main/AndroidManifest.xml`): add `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION` and `INTERNET` permissions.
iOS (`ios/Runner/Info.plist`): add `NSLocationWhenInUseUsageDescription`.
Google sign-in: add `SupabaseConfig.oauthRedirectUrl` under Supabase Auth > URL Configuration > Redirect URLs.

Not fixed: sale prices are not validated by the server, the local cache is not encrypted, and a new device downloads only recent sales.

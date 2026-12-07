# Change: One price for AR cards and Dongeng (DB + Google Play, tax included)

## Why
Each AR card, dongeng and content package has two prices maintained by hand: the DB `price_idr` (shown in the app, charged by Midtrans) and the Google Play price set in Play Console, to which Google adds PPN. A Play buyer sees Rp X in the app and is charged Rp X + PPN on the Google sheet. The owner wants to set a price once, in the backoffice, and have that be exactly what every user pays.

Source: one-pager "Spec: One price for AR cards and Dongeng (DB + Google Play, tax included)", 3 Dec 2026, owner decisions recorded there.

## What Changes
- **Price rule:** `products.price_idr` and `premium_packages.price_idr` mean the gross price the user pays, PPN included, on Google Play and (later) Midtrans.
- **Backend → Play push:** when a mapped product or content package's price or SKU changes, the backend computes the pre-tax price Play needs from a configured Indonesian PPN rate (`PLAY_ID_PPN_PERCENT`, default 11) and writes the ID regional price with `monetization.onetimeproducts.patch`. Runs async behind a new `play_price_sync` flag (seeded off).
- **Rounding:** Google adds PPN to the pre-tax price and rounds to the nearest rupiah, so not every total is reachable (Rp 4.504 → Rp 4.999, Rp 4.505 → Rp 5.001, seen on a real device). The backend pushes the highest pre-tax price whose total doesn't exceed `price_idr`; a total up to Rp 1 below counts as synced. The buyer never pays more than the app shows.
- **Sync state:** migration `V74__add_play_price_sync.sql` (one-pager said V62; V73 is the latest today) adds `play_price_net_idr`, `play_price_gross_idr`, `play_sync_status`, `play_sync_error`, `play_synced_at` to `products` and `premium_packages`.
- **Admin endpoints:** `POST /admin/products/{id}/play-sync`, `POST /admin/packages/{id}/play-sync` (retry), `GET /admin/play-sync/check` (drift check, also run daily).
- **Midtrans external-transaction report:** split `price_idr` into pre-tax and tax instead of sending tax 0 (dormant while `alternative_billing` is off).
- **Public API:** AR card and dongeng responses add `play_price_gross_idr` next to `price_idr`. No existing field changes.
- **Backoffice:** price label "Harga dibayar pengguna (termasuk PPN)", net/tax/gross breakdown, sync badge with "Sync ulang", mismatch warning with "use Play's price" button, filter by sync status.
- **App:** no change to what is shown: the payment screen keeps showing `priceIdr`. Google Play's product details report the pre-tax price for Indonesia, so they are not shown.

Out of scope: non-IDR regions, iOS, subscriptions (phase 2, separate change: `monetization.subscriptions.patch` on base plans, same rule).

## Impact
- Affected specs: `google-play-billing`, `premium-package-backoffice`
- Affected code:
  - Backend (`arunika-backend`): `db/migrations/V74__add_play_price_sync.sql`, `models/product.go`, premium package model, new `services/play_catalog_service.go`, `services/google_play_verifier.go` (shared OAuth client), `services/product_service.go`, `services/premium_pack_service.go`, `services/payment_service.go` (~L1026 external report), `services/ar_service.go`, `services/dongeng_service.go`, admin handlers/routes, `main.go` (daily check), `openapi.yaml`, `tests/fixtures/playfake.go`
  - Backoffice (`arunika-backoffice`): product and package forms, Products list, Packages list
  - App: `PurchasableItem`, AR card / dongeng models (parse `play_price_gross_idr`)
- Owner actions: grant the Play service account permission to manage products; confirm final prices; accountant's view on PPN for Midtrans before `alternative_billing` is turned on.

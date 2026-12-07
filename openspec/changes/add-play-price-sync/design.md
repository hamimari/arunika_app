## Context
Prices live in two places that drift: the DB (`price_idr`, owned by the backoffice, also drives strike prices and promos) and Play Console (hand-edited per SKU, Google adds PPN for Indonesian buyers). Indonesia is not one of Play's tax-inclusive countries: the Play price is pre-tax and Google adds 11% PPN on its purchase sheet. On a real device, `card_cow` at Rp 5.000 was charged Rp 5.550, at Rp 4.504 Rp 4.999, and at Rp 4.505 Rp 5.001: the total is the pre-tax price × 1.11 rounded to the nearest rupiah. `convertRegionPrices` returns ID's price unchanged with a tax amount of 0, so it can't tell us the rate. The backend already has an authenticated Android Publisher client in `services/google_play_verifier.go` (`GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`, `androidPublisherBaseURL` overridable in tests, `tests/fixtures/playfake.go`). Arunika's SKUs use the new one-time products model (owner confirmed).

## Goals / Non-Goals
- Goals: price set once in the backoffice; that amount (PPN included) is what Play and Midtrans charge; the app never shows a number different from the payment sheet.
- Non-Goals: non-IDR regions, iOS, subscriptions (phase 2), changing how strike prices are computed.

## Decisions
- **DB is the source of truth, and its price is gross.** The backend pushes to Play. Pulling from Play was rejected: Midtrans also needs a price and the backoffice already owns prices, strike prices and promos.
- **Configured PPN rate.** `PLAY_ID_PPN_PERCENT` (default `11`) in the backend environment. Google's API can't supply it (see Context). A rate change means updating the setting and re-syncing every price.
  - Charged total for a pre-tax price: `gross(net) = round_half_up(net × (1 + r))`.
  - Pre-tax price to push: the highest `net` with `gross(net) ≤ price_idr`, so the buyer never pays more than the backoffice price.
  - `SYNCED` when `price_idr − 1 ≤ gross ≤ price_idr`. At 11% each rupiah of pre-tax price adds Rp 1 or 2 to the total, so some totals can't be hit exactly and land Rp 1 below (Rp 5.000 → Rp 4.999, pre-tax 4.504). The owner accepted this. A larger gap (only possible with another rate) is `MISMATCH`.
  - `convertRegionPrices` is still called, only for the `regionsVersion` the patch needs.
- **Write path:** `onetimeproducts.get` the product, replace only the ID regional price on its purchase option, `onetimeproducts.patch` with `regionsVersion` and an `updateMask` limited to purchase options; all other regions sent back unchanged.
- **Async push:** after the price/SKU change commits, set `PENDING` and run the push in a goroutine with its own timeout context. The save never fails because of Play; a Play error sets `FAILED` + `play_sync_error`.
- **Flag:** `play_price_sync` row in `app_feature_flags`, seeded off (same pattern as `alternative_billing`, V58). While off: no push and the retry endpoints answer 409; a price or SKU change still marks the item `PENDING` (so nothing shows `SYNCED` for a price Play doesn't have); the drift check still runs, never writing to Play.
- **Rp 1.000 step:** product prices must stay multiples of Rp 1.000 (cart rule). The backoffice offers "use Play's price" for a product only when Play's gross is on that step.
- **Drift check:** `GET /admin/play-sync/check` reads every mapped SKU's current pre-tax ID price from Play, computes its total with the configured rate, and marks it `MISMATCH` unless it is within Rp 1 below `price_idr`. Also run daily from the existing `main.go` ticker pattern.
- **Midtrans report:** `originalPreTaxAmount = round(price_idr / (1 + r))`, `originalTaxAmount = price_idr − pre-tax`, with the same configured `r`. Dormant while `alternative_billing` is off.
- **App:** keeps showing `priceIdr` everywhere. Google Play's product details give the pre-tax price for Indonesia (its sheet reads "Rp 5.000 + tax"), so showing them would understate the total. The backend's sync status is the drift signal; the app makes no Play price query.

## Risks / Trade-offs
- Service account lacks "manage products" permission → push fails with 403 → `FAILED` with message; owner action before flag on.
- Totals Rp 1 below `price_idr`: the buyer pays Rp 1 less than shown. Accepted by the owner; shown in the backoffice breakdown.
- The PPN rate changes (e.g. to 12%) → totals drift until `PLAY_ID_PPN_PERCENT` is updated and prices re-synced; the daily check only catches it after the setting changes, since it uses the same rate. Verify a total on a real device after any rate news.
- Google's rounding was observed for one price; verify a second price on a real device during rollout.
- Concurrent saves of the same product → last push wins; each push re-reads the product from DB before converting, and `regionsVersion` guards against stale Play state.

## Migration Plan
1. Owner grants product-management permission to the service account.
2. Deploy backend (migration V74, service, endpoints, report split) with `play_price_sync` off.
3. Deploy backoffice (labels, badge, retry, mismatch, filter).
4. Run `GET /admin/play-sync/check` to see current drift; owner confirms final prices.
5. Turn `play_price_sync` on, re-save each price, confirm all `SYNCED`.
6. Release app payment-screen change.
Rollback: turn `play_price_sync` off; Play keeps the last pushed prices, DB prices are unaffected. The migration only adds nullable columns / a defaulted column.

## Open Questions
- Accountant's view on how PPN on Midtrans sales is charged and remitted (needed only before `alternative_billing` is turned on).

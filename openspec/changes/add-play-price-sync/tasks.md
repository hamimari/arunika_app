## 0. Owner actions
- [ ] 0.1 Grant the Play service account permission to manage products in Play Console
- [ ] 0.2 Confirm final prices for every AR card, dongeng and content package (replace "[harga]" placeholders)
- [ ] 0.3 Accountant's view on PPN for Midtrans sales (only before `alternative_billing` is turned on)

## 1. Backend (`arunika-backend`)
- [x] 1.1 Migration `V74__add_play_price_sync.sql`: sync columns on `products` and `premium_packages`; set `NOT_MAPPED`/`PENDING` from existing `play_product_id`; seed `play_price_sync` flag off
- [x] 1.2 Models: add the new fields to `models/product.go` and the premium package model
- [x] 1.3 `services/play_catalog_service.go`: reuse the verifier's OAuth client and `androidPublisherBaseURL`; `convertRegionPrices` only for `regionsVersion`
- [x] 1.4 PPN rate from `PLAY_ID_PPN_PERCENT` (default 11, in `.env.example`); total = round half up; push the highest pre-tax price whose total ≤ `price_idr`; `SYNCED` within Rp 1 below
- [x] 1.5 `PushPrice`: `onetimeproducts.get` + `patch` (ID region only, `regionsVersion`, `updateMask` on purchase options)
- [x] 1.6 Hook async push into `product_service.go` and `premium_pack_service.go` after price/SKU commits (content packages only; flag-gated)
- [x] 1.7 Admin endpoints: `POST /admin/products/{id}/play-sync`, `POST /admin/packages/{id}/play-sync`, `GET /admin/play-sync/check`; routes + admin middleware
- [x] 1.8 Daily drift check ticker in `main.go`; check computes the total with the configured rate and the same Rp 1 tolerance
- [x] 1.9 `payment_service.go` external-transaction report: tax split from gross with the configured rate
- [x] 1.10 `play_price_gross_idr` in AR card and dongeng list/detail responses
- [x] 1.11 Admin product/package responses include sync fields
- [x] 1.12 `openapi.yaml` updates
- [x] 1.13 Unit tests: total rounding (4504 → 4999, 4505 → 5001), pre-tax price for 5000/10000/15000, tolerance, rate setting, report tax split
- [x] 1.14 API/DB tests: `playfake.go` `convertRegionPrices` returns ID price unchanged with tax 0, like Google; save → `PENDING` → `SYNCED` (incl. Rp 1 below); Play error → `FAILED` with price kept; flag off → no push; drift check → `MISMATCH`

## 2. Backoffice (`arunika-backoffice`)
- [x] 2.1 Price label "Harga dibayar pengguna (termasuk PPN)" on product and package forms
- [x] 2.2 Read-only net + PPN = gross breakdown, with a note when gross is Rp 1 below the price
- [x] 2.3 Sync badge, error tooltip and "Sync ulang" on Products and Packages lists
- [x] 2.4 Mismatch warning with "use Play's price" button
- [x] 2.5 Filter Products by sync status
- [x] 2.6 Unit tests: badge states, retry, mismatch button

## 3. App (`arunika_app`)
- [x] 3.1 Parse `play_price_gross_idr` into AR card / dongeng models and `PurchasableItem.playPriceGrossIdr`
- [x] 3.2 Payment screen keeps showing `priceIdr`; Play price query and Crashlytics drift report removed (Play reports the pre-tax price for Indonesia)
- [x] 3.3 Payment screen: distinct keys for the package loading placeholders (fixes a crash when the list rebuilt while loading), with a test
- [x] 3.4 Real device check (`card_cow`): Play sheet shows "Rp 5.000 + tax" → Rp 5.550; pre-tax 4504 → Rp 4.999; 4505 → Rp 5.001

## 4. Rollout
- [ ] 4.0 Set `card_cow` back to 4504 in Play Console (it was left at 4505 = Rp 5.001 during the device check)
- [ ] 4.1 Deploy backend with `play_price_sync` off and `PLAY_ID_PPN_PERCENT=11`; deploy backoffice
- [ ] 4.2 Run `GET /admin/play-sync/check` and review drift
- [ ] 4.3 Turn flag on, re-save each price, confirm all `SYNCED`
- [ ] 4.4 Real device: Google sheet total equals the stored gross for `card_cow` and one more price (e.g. Rp 15.000 → Rp 14.999)
- [ ] 4.5 Release app

## 5. Follow-up
- [ ] 5.1 Separate change for phase 2: subscriptions (`monetization.subscriptions.patch`, base-plan price, migration decision per change)

## ADDED Requirements
### Requirement: Stored prices are what the user pays, PPN included
`products.price_idr` and `premium_packages.price_idr` SHALL be the gross price the user pays, PPN included. For an item mapped to a Google Play product, the Google Play charge for an Indonesian buyer SHALL be `price_idr` or Rp 1 below it once its sync status is `SYNCED`, and never above it. When the alternative-billing (Midtrans) path is used, it SHALL charge the same `price_idr`.

#### Scenario: Play charges the backoffice price
- **WHEN** an AR card has `price_idr = 15000`, a `play_product_id`, and `play_sync_status = SYNCED`
- **THEN** the Google Play purchase sheet for an Indonesian account SHALL show a total of Rp 15.000 or Rp 14.999, PPN included

#### Scenario: A total Google's rounding can't hit
- **WHEN** an AR card has `price_idr = 5000` and the PPN rate is 11%
- **THEN** the pre-tax price pushed SHALL be 4504, Google Play SHALL charge Rp 4.999, and the status SHALL be `SYNCED`

### Requirement: Price sync state is stored per product and package
The `products` and `premium_packages` tables SHALL have `play_price_net_idr` (bigint, nullable), `play_price_gross_idr` (bigint, nullable), `play_sync_status` (text, not null, default `NOT_MAPPED`, one of `NOT_MAPPED`, `PENDING`, `SYNCED`, `MISMATCH`, `FAILED`), `play_sync_error` (text, nullable) and `play_synced_at` (timestamptz, nullable). An item without a `play_product_id` SHALL have status `NOT_MAPPED`.

#### Scenario: Unmapped product
- **WHEN** a product has no `play_product_id`
- **THEN** its `play_sync_status` SHALL be `NOT_MAPPED` and no Play call SHALL be made for it

### Requirement: Backend pushes the price to Google Play
While the `play_price_sync` feature flag is on, after a change to the price or `play_product_id` of a mapped product or content package commits, the backend SHALL set its status to `PENDING` and asynchronously push the price to Google Play:
- it SHALL use the Indonesian PPN rate `r` from the `PLAY_ID_PPN_PERCENT` setting (default 11), and compute the total Google charges for a pre-tax price as `round_half_up(net × (1 + r))`
- it SHALL push the highest pre-tax price whose total is not above `price_idr`
- it SHALL write the ID regional price with `monetization.onetimeproducts.patch`, sending the product's other regions unchanged, with `regionsVersion` (from `monetization.convertRegionPrices`) and an `updateMask` limited to purchase options
- it SHALL store the net and gross prices and `play_synced_at`, and set `SYNCED` when the gross is `price_idr` or Rp 1 below it, otherwise `MISMATCH`
- on a Play error it SHALL set `FAILED` and store the error in `play_sync_error`

The admin save SHALL succeed and keep the new `price_idr` regardless of the push outcome. While the flag is off, no price SHALL be pushed, a price or SKU change SHALL still mark the mapped item `PENDING`, and the retry endpoints SHALL respond 409. Subscription packages SHALL NOT be pushed by this requirement.

#### Scenario: Exact price is synced
- **WHEN** the flag is on, the rate is 11%, and an admin changes a mapped product's price to 10000
- **THEN** the product SHALL be `PENDING` right after the save, then `SYNCED` with `play_price_net_idr = 9009` and `play_price_gross_idr = 10000`

#### Scenario: Total lands Rp 1 below
- **WHEN** the flag is on, the rate is 11%, and an admin changes a mapped product's price to 15000
- **THEN** the pushed pre-tax price SHALL be 13513, `play_price_gross_idr` SHALL be 14999, and the status `SYNCED`

#### Scenario: Play rejects the push
- **WHEN** the Play API returns an error during the push
- **THEN** the save SHALL still succeed with the new `price_idr`, the status SHALL be `FAILED`, and `play_sync_error` SHALL hold Play's message

#### Scenario: Flag off
- **WHEN** the `play_price_sync` flag is off and an admin changes a mapped product's price
- **THEN** no Play write call SHALL be made

### Requirement: Admins can retry a push and check for drift
The backend SHALL expose admin-only `POST /admin/products/{id}/play-sync` and `POST /admin/packages/{id}/play-sync`, which re-run the push for that item, and `GET /admin/play-sync/check`, which reads the current pre-tax ID price of every mapped SKU from Google Play, computes its total with the configured rate, stores both, marks the item `SYNCED` when the total is `price_idr` or Rp 1 below it and `MISMATCH` otherwise, and returns the per-item result. The check SHALL also run daily, and SHALL run (read-only) while the `play_price_sync` flag is off. The endpoints SHALL be documented in `openapi.yaml`.

#### Scenario: Price edited by hand in Play Console
- **WHEN** a SKU's pre-tax price was set to 15000 in Play Console, so Play charges Rp 16.650, while the product's `price_idr` is 15000
- **THEN** `GET /admin/play-sync/check` SHALL report that product and set its status to `MISMATCH`

#### Scenario: Retry after a failure
- **WHEN** a product is `FAILED` and an admin calls `POST /admin/products/{id}/play-sync` after the permission problem is fixed
- **THEN** the push SHALL run again and the status SHALL become `SYNCED` on success

#### Scenario: Retry on an unmapped product
- **WHEN** `POST /admin/products/{id}/play-sync` is called for a product with no `play_product_id`
- **THEN** the server SHALL respond 400 and make no Play call

### Requirement: Public item responses carry the Google Play gross price
The AR card list and detail responses and the dongeng list and detail responses SHALL include `play_price_gross_idr` (the total Google Play charges, as last synced) next to `price_idr` when the linked product has one, and omit it otherwise. Existing price fields SHALL NOT change.

#### Scenario: Synced card
- **WHEN** an AR card's product is synced with `play_price_gross_idr = 14999`
- **THEN** `GET /ar/cards` SHALL return `price_idr: 15000` and `play_price_gross_idr: 14999` for that card

### Requirement: External transaction reports split tax from the gross price
When a Midtrans purchase is reported to Google as an external transaction, the backend SHALL report `originalPreTaxAmount = round(price_idr / (1 + r))` and `originalTaxAmount = price_idr − originalPreTaxAmount`, where `r` is the configured ID PPN rate, instead of a tax amount of 0.

#### Scenario: Reporting a tax-included Midtrans sale
- **WHEN** a Midtrans order of Rp 15.000 is reported and the derived rate is `r`
- **THEN** the report's pre-tax plus tax amounts SHALL add up to exactly Rp 15.000, with a non-zero tax amount

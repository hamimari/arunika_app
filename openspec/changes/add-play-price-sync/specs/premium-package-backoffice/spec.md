## ADDED Requirements
### Requirement: Backoffice price is labelled as the price the user pays
The product and premium package forms SHALL label the price field "Harga dibayar pengguna (termasuk PPN)". For an item mapped to Google Play with a stored net and gross price, the form SHALL show read-only under the field: "Harga ke Google Play: Rp {net} + PPN Rp {gross − net} = Rp {gross}". When the gross is below the price, it SHALL add that Google's rounding charges the buyer Rp {price − gross} less.

#### Scenario: Synced product form
- **WHEN** the admin opens a synced product with net 9009 and gross 10000
- **THEN** the price field SHALL be labelled "Harga dibayar pengguna (termasuk PPN)" and show "Harga ke Google Play: Rp 9.009 + PPN Rp 991 = Rp 10.000"

#### Scenario: Synced Rp 1 below
- **WHEN** the admin opens a synced product with price 5000, net 4504 and gross 4999
- **THEN** the form SHALL show "Harga ke Google Play: Rp 4.504 + PPN Rp 495 = Rp 4.999" and say that Google's rounding charges the buyer Rp 1 less

### Requirement: Backoffice shows Google Play price sync status
The Products and Packages lists SHALL show a sync badge per mapped item: Synced, Pending, Mismatch or Failed, with the stored error on hover for Failed. Each mapped item SHALL have a "Sync ulang" action calling `POST /admin/products/{id}/play-sync` or `POST /admin/packages/{id}/play-sync`. The Products list SHALL be filterable by sync status.

#### Scenario: Failed sync is retried
- **WHEN** a product shows Failed and the admin clicks "Sync ulang"
- **THEN** the retry endpoint SHALL be called and the badge SHALL update to the new status

#### Scenario: Filtering by status
- **WHEN** the admin filters the Products list by Mismatch
- **THEN** only products with `play_sync_status = MISMATCH` SHALL be listed

### Requirement: Backoffice resolves a price mismatch
When an item's status is `MISMATCH`, its form SHALL warn that Google Play will charge Rp {play_price_gross_idr}, and offer a button that sets `price_idr` to that amount and saves, so both sides match. For a product, the button SHALL be offered only when that amount is a multiple of Rp 1.000; otherwise the warning SHALL say why.

#### Scenario: Adopting Play's price
- **WHEN** a product has `price_idr = 15000`, status `MISMATCH` (e.g. its price was edited by hand in Play Console) and `play_price_gross_idr = 14000`, and the admin clicks the button
- **THEN** the product SHALL be saved with `price_idr = 14000`

#### Scenario: Play's price is off the Rp 1.000 step
- **WHEN** a product is `MISMATCH` with `play_price_gross_idr = 14985`
- **THEN** the warning SHALL be shown without the button

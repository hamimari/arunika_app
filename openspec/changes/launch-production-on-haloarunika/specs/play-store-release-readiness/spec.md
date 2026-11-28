## ADDED Requirements
### Requirement: Production release is built with production configuration
The production App Bundle SHALL be signed with the release keystore from `android/key.properties`, SHALL use `API_BASE_URL=https://api.haloarunika.com`, SHALL use the Midtrans production client key and `https://app.midtrans.com/snap/snap.js`, and SHALL have a `versionCode` higher than any bundle already uploaded.

#### Scenario: Release bundle targets production
- **WHEN** the release bundle is installed from a Play testing track and a user signs in
- **THEN** its requests SHALL go to `https://api.haloarunika.com` and succeed

### Requirement: Play Billing notifications reach the backend
Play real-time developer notifications SHALL be delivered through a Google Cloud Pub/Sub push subscription to `https://api.haloarunika.com/payment/play/rtdn`, and the backend SHALL have `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` set to a service account with Play Console access to the app.

#### Scenario: Test notification is received
- **WHEN** "Send test notification" is used in Play Console's monetization setup
- **THEN** the backend SHALL log receipt of the notification on `/payment/play/rtdn` with a 2xx response

### Requirement: Play Console listing and policy declarations are complete
Before a production release is submitted, Play Console SHALL have the privacy policy URL `https://haloarunika.com/privacy-policy.html`, the account deletion URL `https://haloarunika.com/account-deletion.html`, a completed Data safety form matching `docs/play-store-data-safety.md`, a content rating from `docs/play-store-content-rating.md`, a target audience declaration under the Families policy, and a store listing with icon, feature graphic and phone screenshots.

#### Scenario: Policy URLs resolve
- **WHEN** the privacy policy and account deletion URLs entered in Play Console are opened
- **THEN** each SHALL return the page over HTTPS with status 200

### Requirement: Production rollout is staged after testing
A release SHALL reach production only after passing through a testing track. For a personal developer account this SHALL be a closed test with at least 12 opted-in testers for 14 consecutive days. The first production release SHALL use a staged rollout limited to Indonesia.

#### Scenario: Staged rollout
- **WHEN** the first production release is created
- **THEN** its rollout percentage SHALL start below 100% and be raised only if the crash and ANR rates stay acceptable

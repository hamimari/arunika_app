## ADDED Requirements
### Requirement: Server-issued parent gate token
The backend SHALL issue parent-gate challenges (`POST /parent-gate/challenge`, a two-digit by one-digit product, valid 120 seconds, answer stored only as an HMAC) and, for a correct answer, a gate token (`POST /parent-gate/verify`) signed with a purpose-specific key, bound to the user id and the session id of the access token, valid 10 minutes; `RequireParentGate` SHALL accept a route call only with a valid `X-Parent-Gate` token for the same user and session (403 `PARENT_GATE_REQUIRED` otherwise).

#### Scenario: Token from another account
- **WHEN** account B sends a gate token issued to account A
- **THEN** the gated route answers 403 `PARENT_GATE_REQUIRED`

#### Scenario: Token older than 10 minutes
- **WHEN** a gate token issued 11 minutes ago is sent
- **THEN** the gated route answers 403 `PARENT_GATE_REQUIRED`

### Requirement: Gate attempt limits
A challenge SHALL allow 3 wrong answers; 10 wrong answers per user within 15 minutes SHALL lock the gate for 15 minutes (429 `GATE_LOCKED`); challenge creation SHALL be limited to 20 per user per 10 minutes; when Redis is unavailable, challenge and verify SHALL fail closed with 503 `GATE_UNAVAILABLE`.

#### Scenario: Guessing child
- **WHEN** 10 wrong answers are sent within 15 minutes
- **THEN** further verify calls answer 429 `GATE_LOCKED` for 15 minutes

### Requirement: App uses the server gate for gated features
The app SHALL obtain a server gate token through a gate screen that shows the server's question, keep it in memory only, reuse it while more than 60 seconds remain, and ask again after a 403 `PARENT_GATE_REQUIRED`; passing the server gate SHALL also mark the existing session gate as passed.

#### Scenario: Token expires during editing
- **WHEN** a hunt save answers 403 `PARENT_GATE_REQUIRED`
- **THEN** the gate is shown once and the save is retried with the new token

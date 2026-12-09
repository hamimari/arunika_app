## ADDED Requirements

### Requirement: AR cards carry learning content
The backend SHALL store for each AR card an optional English name, English name audio URL, habitat, food, height and an ordered list of at most five facts (text, icon key, audio URL), and SHALL return them from the public and admin card endpoints. Existing cards SHALL have empty values and an empty list.

#### Scenario: Public card response
- **WHEN** a client requests the card list or one card
- **THEN** each card includes the new fields, with `facts` as an array in saved order, never null

#### Scenario: Existing card after migration
- **WHEN** a card created before this change is requested
- **THEN** its new text fields are empty and `facts` is `[]`

### Requirement: Card content is validated on write
Admin create and update SHALL reject with HTTP 400 more than five facts, a fact without text, values over the limits in design.md, an unknown icon key, and any media URL for the new fields that is not `https`. A rejected request SHALL change nothing.

#### Scenario: Too many facts
- **WHEN** an admin saves six facts
- **THEN** the response is 400 and the card is unchanged

#### Scenario: Unsafe URL
- **WHEN** a fact audio URL starts with `http://`, `javascript:` or `file:`
- **THEN** the response is 400

#### Scenario: Not an admin
- **WHEN** a request without a valid admin token tries to change card content
- **THEN** it is rejected as before

### Requirement: Card list order is stable
The public card list SHALL be ordered by creation time, then id.

#### Scenario: Repeated requests
- **WHEN** the list is requested twice with no content change
- **THEN** the cards come back in the same order

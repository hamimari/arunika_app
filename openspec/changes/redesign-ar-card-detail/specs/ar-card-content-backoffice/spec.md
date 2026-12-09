## ADDED Requirements

### Requirement: Admin edits card learning content
The AR card form SHALL have inputs for the English name and its audio URL, habitat, food, height, and up to five facts that can be added, removed and reordered, each with text, icon and audio URL. It SHALL enforce the same limits as the server and let the admin play a pasted audio URL.

#### Scenario: Add facts to a card
- **WHEN** an admin adds two facts and saves
- **THEN** both are stored in that order and shown when the card is edited again

#### Scenario: Limit reached
- **WHEN** a card already has five facts
- **THEN** the add button is disabled

#### Scenario: Editing keeps content
- **WHEN** an admin changes only the title of a card with facts
- **THEN** the facts and other new values are unchanged after saving

#### Scenario: Server rejects the save
- **WHEN** the server answers 400
- **THEN** the form stays open with the entered values and shows the error

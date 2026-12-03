## ADDED Requirements

### Requirement: Level layouts
The generator SHALL place pictures in a 320 × 240 area using the level's layout: `row`, `dice`, `two_rows`, `scatter`, `circle`, `ten_frame` or `mixed`. The v1 values `rows` and `scatter` SHALL be read as `row` and `scatter`. Go and Dart SHALL produce identical output using only integer arithmetic.

#### Scenario: Dice pattern
- **WHEN** a `dice` question has 5 pictures
- **THEN** the points are the four corners and the centre of a centred 3 × 3 grid

#### Scenario: Five and the rest
- **WHEN** a `two_rows` question has 8 pictures
- **THEN** 5 pictures form the top row and 3 the row below, left-aligned under the first

#### Scenario: Ten frame
- **WHEN** a `ten_frame` question has 14 pictures
- **THEN** the question returns 20 cell centres in two 2 × 5 frames, and the pictures fill the first 14 cells row by row

#### Scenario: Parity
- **WHEN** the Go and Dart test suites replay the golden fixture
- **THEN** both reproduce every question exactly, for every layout and option

### Requirement: Distractor objects
For a `mixed` level, each question SHALL add between `distractors.min` and `distractors.max` pictures of one distractor object, chosen from the level's distractor objects and different from the counted object. Distractors SHALL never change the question's count.

#### Scenario: Count only the apples
- **WHEN** a `mixed` question counts 7 apples with 3 distractors
- **THEN** it returns 7 target points and 3 distractor points with a distractor object id, none overlapping

### Requirement: Question order rules
Within a level, the generator SHALL:
- put the 3 smallest counts first when `easy_first` is on;
- include every count in the range at least once when the main question count allows;
- never repeat a count back to back when an order without repeats exists;
- insert `review.count` questions from `review.min … review.max` after the first three, spread evenly;
- when `weak_weighting` is on, replace duplicate counts with the session's weak counts, up to 3 per 10 questions, without removing any count's last appearance.

#### Scenario: Easy first
- **WHEN** a level over 1–5 with `easy_first` generates 10 questions
- **THEN** the first three counts are the three smallest in the bag, in ascending order apart from repeat spreading

#### Scenario: Review questions
- **WHEN** a Tahap 3 level over 6–10 has `review.count = 2`
- **THEN** 8 questions count 6–10 and 2 questions count from 1–5, neither of them among the first three

#### Scenario: Weak counts
- **WHEN** the session's weak counts are [4, 5] on a 1–5 level with 10 questions
- **THEN** 4 and 5 appear more often than in the bag without weighting, at most 3 replacements are made, and 1, 2 and 3 each still appear

### Requirement: Pick-from-3 options
For `pick3` levels, the options for count c SHALL be `[c − 1, c, c + 1]`, or `[1, 2, 3]` when c is 1, in ascending order, computed without the PRNG.

#### Scenario: Answer one
- **WHEN** the count is 1
- **THEN** the options are 1, 2 and 3

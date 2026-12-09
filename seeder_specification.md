# Data Seeder Specification

## Purpose

The seeder fills an empty database with random, varied and consistent football data suitable for writing and analysing queries. Realism gives way to simple code wherever it does not affect query results. Consistency of aggregated data (scores, goals, tables, line-ups) is always preserved.

## General assumptions

- The data covers the period from 1 June 2024 to a fixed "now": **1 November 2026, 18:30**. The current system date is not used.
- All random draws use a single seeded generator. The same seed always produces the same database. The default seed is 42.
- The whole seed runs in a single transaction. An error at any stage rolls back all changes.
- The seeder is run with the following command (the seed is optional):

  ```bash
  docker compose run --rm --build seeder 42
  # or locally:
  ./mvnw compile exec:java -Dexec.args="42"
  ```

- Clubs, stadiums, national teams and competition names are real (CSV files in `src/main/resources/seed`). People and the course of matches are fictional.
- First names and surnames come from the Datafaker library, using the locale matching the person's nationality. Players, coaches and referees have male names; editors have names of both genders.

## Key construction principle

Everything that does not depend on match results is computed **before** the first match is played:

- players' club membership in each season (after transfers),
- coaching history,
- injuries,
- the fixture list (from a predefined date template).

Matches are then played one after another, edition by edition. A match only reads precomputed data, e.g. "who was at the club and fit on the match day". Only things within a single edition depend on results: the table, advancing to the next cup round, and Champions League qualification for the following season.

## Competitions covered

| Competition | Seasons | Format |
| --- | --- | --- |
| LaLiga, Serie A | 2024/25, 2025/26, 2026/27 | 20 clubs, home and away |
| Ekstraklasa | as above | 18 clubs, home and away |
| Copa del Rey, Coppa Italia, Polish Cup | as above | 32 clubs, single match in each round from the round of 32 |
| UEFA Champions League | as above | 32 clubs, 8 groups of 4, then two-legged ties and a final |
| Copa América | 2024 | 16 national teams, 4 groups of 4, then quarter-finals |

Seasons 2024/25 and 2025/26 are finished. Season 2026/27 is in progress: matches before "now" have been played, later ones are scheduled.

### Leagues

- The fixture list uses the round-robin method (Berger tables): everyone plays everyone, home and away.
- A win gives 3 points, a draw 1. Ranking is decided by points, goal difference and goals scored.
- After the season the bottom three clubs are relegated and replaced by three random clubs from the lower league (Segunda División, Serie B, I liga).

### Domestic cups

- The whole league takes part, plus random clubs from the lower league, 32 clubs in total.
- Each round is drawn only after the previous one is finished. A draw goes to extra time and then a penalty shoot-out.
- The final is played at a stadium from the country's final venue pool (Estadio de La Cartuja, PGE Narodowy). When there is no such stadium (Italy), the final is played at the stadium of a randomly drawn host.

### Champions League

- Participants are the top 4 clubs from each of the three leagues according to the previous season's table (in the first season, by squad strength) and 20 random clubs from other European countries.
- A **simplified group format** (8 groups of 4 teams, home and away) is used in all seasons, even though the real format has been different since 2024/25.
- The top two teams in each group advance to the round of 16. A group winner plays the second leg at home against the runner-up of the neighbouring group. Quarter-finals and semi-finals are drawn.
- Two-legged ties have no away goals rule. If the aggregate is level, the second leg goes to extra time and possibly penalties.
- The final is a single match at a stadium from the final venue pool, with extra time and penalties.

### Copa América 2024

- Group composition matches the real tournament; results are random.
- Groups are single round-robin. The top two teams advance to the quarter-finals. Semi-finals, a third-place match and a final are played.
- In the knockout stage a draw after 90 minutes goes straight to penalties. Extra time is played only in the final.
- Matches take place at stadiums from the tournament's US venue pool, with the final at Hard Rock Stadium.

## Fixture list

A date template is used in which collisions cannot occur:

- **Leagues** play on consecutive weekends from the first Saturday after 15 August, with a winter break (20 December–6 January). Matches of one matchday are spread across different times from Friday to Monday.
- **Champions League** plays on Tuesdays and Wednesdays of fixed weeks (6 group matchdays in autumn, knockout stage from February, final at the turn of May and June).
- **Domestic cups** play on Tuesdays, Wednesdays and Thursdays of weeks other than Champions League weeks.
- **Copa América** takes place in June and July, outside the club season.
- When choosing a kick-off time, the seeder checks that the stadium, both teams and the referee are free at that time. The uniqueness constraints of the `Match` table are therefore always satisfied.
- Every league matchday has Sunday matches at 17:00, 17:30 and 18:15. As a result, at "now" there are matches in every phase: first half, half-time and second half.

Rest periods between a team's matches in different competitions and international breaks are not modelled.

## People

### Clubs and players

- Every club in the catalogue (162 clubs) starts with 25 players: 3 goalkeepers, 8 defenders, 8 midfielders and 6 forwards.
- A player has the nationality of the club's country with 70% probability; otherwise a random one from the national team catalogue.
- Every player has a hidden "quality" drawn from a normal distribution, with a mean depending on the club's tier (elite, mid, small). Team strength is the average quality of its 11 best players.
- Height depends on position (normal distribution); preferred foot: approx. 77% right, 20% left, 3% both.

### National teams

- National teams are created only for Copa América participants. A squad has 26 players (3/8/8/7).
- The best club players of a given nationality are selected for the squad. Remaining places are filled with new players without a club in the database (playing for clubs outside the catalogue). Some of them lack height and foot, so that nullable columns contain `NULL` values.

### Transfers

- The squad at the start of the history has no `Transfer` rows.
- Transfers take place in the windows 1–31 July 2025 and 2026, before the season starts. A club's squad does not change during the season.
- A club changes approx. 15% of its players. In 55% of cases the destination club is from the same country.
- Transfer types: `permanent` (fee in the buying club's country currency), `free` (no fee or currency), `loan` (until 30 June of the following year, sometimes with a fee).
- A loaned player returns to the parent club in the next window, without a separate row.
- A club does not release a player if it would be left with fewer than 2 goalkeepers, 6 defenders, 6 midfielders or 4 forwards. A club does not accept a player if it already has 30.

### Injuries

- Injuries are drawn in advance: on average 0.35 per player per season (Poisson distribution). Type and duration come from an injury catalogue with frequency weights.
- A player's injuries do not overlap. An injury ongoing at "now" has an empty `end_date`.
- An injured player is not selected for a match squad.

### Coaches

- Every team has a coach from the start of the history. Changes happen on fixed dates: in summer (20% of clubs, 15% of national teams) and in November and February (6% of clubs).
- A dismissed coach goes into the pool of free coaches and may take over another team at the next change. A coach manages only one team at a time.
- `Team.coach_id` points to the coach at "now". The coach row in a match line-up points to the coach on the match day.

### Referees

Each competition has its own referee pool: one pool per country (shared by the league and the cup), a Champions League pool (referees from other European countries) and a Copa América pool (referees from countries of the Americas).

## Match simulation

- **Line-up:** 11 players in one of several formations (e.g. 4-4-2, 4-3-3, 3-5-2), exactly one goalkeeper, chosen by quality with random noise. The bench size follows the competition rules and includes a backup goalkeeper. Plus one coach row.
- **Shirt numbers** are fixed for a player at a given club in a given season (keeping the previous season's number when possible).
- **Score:** the number of goals comes from a Poisson distribution. The mean depends on the strength difference and on whether the match is played at the home team's stadium.
- **Goals:** the scorer is drawn with position weights (forwards most often). Approx. 70% of goals have an assist from another player of the same team. Approx. 4% of goals are own goals.
- **In-match penalties:** a foul by a player of the opposing team (most often a defender), and in the same minute either a penalty goal or a missed penalty.
- **Goals disallowed by VAR:** recorded as a goal with `is_cancelled = true` and a description. They do not count towards the score.
- **Cards:** on average 1.9 yellow cards per team. A second yellow gives a red in the same minute. Occasionally there is a straight red. A sent-off player leaves the pitch and is not replaced.
- **Substitutions:** 3–5 in regular time (in 1–3 windows), sometimes one extra in extra time. A substituted player does not return.
- **Time:** stoppage time of 1–5 minutes after the first half and 2–8 after the second. The times of halves, extra time and events are consistent with each other. Stoppage-time minutes are stored in `stoppage_minute`.
- **Penalty shoot-out:** period `penalties`, minute 120 (or 90 without extra time). First 5 rounds, then sudden death. The shoot-out ends as soon as it is decided. Shoot-out goals are not counted in `home_goals` and `away_goals`.
- **Who acts:** events involve only players who are on the pitch at that moment.
- `advancing_side` is set in deciding matches: a cup match, the second leg of a two-legged tie, and a final.

### Match statuses

| Status | When |
| --- | --- |
| `finished` | The match ended before "now" |
| `in_progress` | The match is ongoing at "now". Only events up to that moment are stored and `match_period` is set |
| `scheduled` | A future match, without line-ups or events |
| `postponed`, `cancelled` | A few fixed league matches of season 2026/27. They have no line-ups and do not count towards tables |

## Tables (`EditionParticipation`)

- Every participant of an edition has one row.
- Points come only from league and group matches. Goals include all played matches, excluding penalty shoot-outs.
- `stage_reached` is the name of the last stage in which the team played a match.
- `final_position` is the league table position; in cups and tournaments only medal positions (1–2, in Copa América 1–4). In ongoing editions the column is empty.

## Editors and permissions

- The first editor ("System Seeder") points to itself as the last editor. This is required by the non-null foreign key `last_edited_by_id`, so the identifier is fetched from the sequence before the row is inserted.
- The global administrator receives their permission from the system editor, and the remaining global permissions (core data, transfers, injuries) are granted by the administrator.
- For each edition, the global administrator grants the `competition_administrator` permission to one editor. That editor creates a `match_editor` permission for the edition and grants it to three match editors.
- Matches, line-ups and events are edited by one of the match editors of the given edition. Approx. 1% of finished matches are edited by a guest who received a permission for that single match only.
- In finished editions one editor has their permission revoked one month after the edition ends (`revoked_at`).
- A few accounts are blocked and their permissions are revoked. A few accounts have no permissions and some of them have never logged in.
- Passwords are random values in SHA-256 format that are not the hash of any known password. It is impossible to log in to the generated accounts.
- Who edits what: dictionaries and regions — the system editor; teams, people, stadiums and squads — the core data editor; transfers — the transfer editor; injuries — the injury editor; competitions and editions — the administrator; stages and tables — the competition administrator of the given edition.
- `created_at` and `updated_at` follow the history (e.g. a match is created when the fixture list is published, a line-up one hour before the match), not the moment the seeder is run.

## Coverage check

After the data is written but before the transaction is committed, queries are run to check that every variant occurs at least once: every match status, every phase of an ongoing match, every event type, a disallowed goal, extra time, a penalty shoot-out, both `advancing_side` variants, every transfer type, a transfer with and without a fee, a loan, an ongoing injury, every role and every permission scope, a revoked permission, a blocked account, every stage, competition and team type, as well as `NULL` and non-`NULL` values in selected columns. If any variant is missing, the seed is aborted and the transaction rolled back.

Finally, the row count of every table is printed.

## Consistency guarantees

The seeder's construction ensures the following data properties. Each of them can be verified by a query that should return zero violations:

- `home_goals` and `away_goals` equal the number of non-cancelled `goal`, `penalty_goal` and `own_goal` events (an own goal counts for the opposing team), excluding penalty shoot-outs;
- points in `EditionParticipation` follow from finished league and group matches;
- each knockout round contains only teams that advanced from the previous one;
- a player does not play in a match on a day when they are injured;
- a player plays for only one club in a given season;
- a player has no events after being substituted off or sent off, and a substitute has none before coming on;
- the match author has the `match_editor` permission for the edition or for that match;
- a coach does not manage two teams on the same day, and a team does not play two matches on the same day;
- an event's timestamp lies between the start and end of the match, and the match is created before it starts.

## Result for seed 42

| Table | Rows |
| --- | --- |
| Appearance | 135,310 |
| MatchEvent | 77,581 |
| Injury | 4,532 |
| TeamSquad | 4,466 |
| Player | 4,371 |
| Match | 3,834 |
| Transfer | 1,066 |
| EditionParticipation | 574 |
| Coach | 208 |
| Stadium | 178 |
| Team | 178 |
| PermissionAssignment | 141 |
| Region | 119 |
| Referee | 98 |
| Stage | 85 |
| Permission | 75 |
| Editor | 45 |
| Edition | 22 |

Finished matches average 2.95 goals, 22% end in a draw and 48% in a home win. Seeding takes approx. 25 seconds.

## Persistence

- Entities have `IDENTITY` keys, so a row is inserted into the database immediately on save. An entity must be complete when saved and is not modified afterwards.
- After every matchday or round the Hibernate session is cleared (`flush` and `clear`) so that it does not accumulate thousands of objects. Detached entities are still used as foreign key references.

## Code structure

The code lives in the `pl.football.seeder.random` package. Only the `RandomSeeder` class is public; it is called by `Main` (connection configuration, transaction and row count summary).

| Class | Responsibility |
| --- | --- |
| `RandomSeeder` | Runs the stages in a fixed order |
| `SeedTime` | Fixed "now", start of the history, list of seasons |
| `Rng` | The only source of randomness: numbers, choices, normal and Poisson distributions, weighted choice |
| `Db` | Saving entities with audit fields, clearing the session |
| `Catalog` | Loading CSV files (clubs, national teams, stadiums, competitions, injuries) |
| `Names` | First names and surnames by nationality |
| `Editors` | Editors and permissions, choosing the editor for a given kind of data |
| `Dictionaries` | Regions, dictionaries (feet, transfer types, currencies, event types), stadiums |
| `TeamInfo`, `PlayerInfo` | In-memory team and player state: squads per season, coaches, injuries, numbers |
| `People` | Teams, players, national teams, injuries, coaches, referees, final squads |
| `Transfers` | Transfer windows and saving transfers |
| `Calendar` | Date template and time slot reservations (stadium, teams, referee) |
| `RoundRobin` | Round-robin match pairings |
| `MatchEngine` | A single match: line-ups, simulation, status and saving |
| `Standings` | Points, goals and stage reached within one edition |
| `RunningEdition` | One edition in progress: stages, referees, playing matches, saving the table |
| `Competitions` | Competition formats: leagues, cups, Champions League, Copa América, promotion and relegation |
| `CoverageCheck` | Coverage check of data variants |

## Simplifications

The following simplifications do not break data consistency but reduce its realism:

- the fixture list comes from a template, not from real competition calendars;
- there are no card suspensions or required rest between a team's matches;
- injuries do not result from what happens in matches;
- transfers happen only in summer, and players do not retire;
- the Champions League uses the group format in all seasons;
- national teams appear in only one tournament;
- there is no check whether clubs sharing a stadium play at home on the same matchday (only time slot uniqueness is enforced).

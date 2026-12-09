# Football Competitions Database

The relational database was developed as part of a university course on database design. Some design decisions were dictated by the course curriculum.
The implemented database stores information about match details, football teams, and their players and coaches.

Administrators and editors with `different access levels` can edit, read and delete the sports data.
The database can hold detailed match information, including live updates on how a match is going. It can also store detailed information about the players themselves, including their history of transfers between clubs and their individual performance in single matches and across whole seasons or competitions.

The database is implemented in `PostgreSQL` 16, with `Adminer` as a web UI. Both run in Docker containers managed by Docker Compose. The seeder that fills the database with test data is written in `Java` 21 and built with `Maven`. It uses `Hibernate` through the `JPA API`, the PostgreSQL JDBC driver, and `Datafaker` to generate the data.

## Entity Diagram

![Entity diagram](entity_diagram.svg)

*Entities added by the schema modification are marked in blue. The relationships between each entity and `Editor` are left out for readability.*

## Setup

Create a `.env` file in the project root:

```env
POSTGRES_DB=football
POSTGRES_PASSWORD=change_me
```

`DB_PORT` and `ADMINER_PORT` are optional and set the ports published on your machine. They default to `5432` and `8080`.

## Usage

Start the containers:

```bash
docker compose up -d
```

Stop the containers and keep the data:

```bash
docker compose down
```

Stop the containers and delete the data:

```bash
docker compose down -v
```

## Seeding data

The seeder fills an empty database with random but consistent football data from June 2024 to 1 November 2026: real competitions, clubs and stadiums, with fictional people and matches. It uses Hibernate through the JPA API. The same seed always gives the same data; the seed is optional and defaults to 42. `seeder_specification.md` describes its rules and classes.

### In Docker

Only Docker is needed. The seeder is built and run in a container with the proper JDK version and Maven, and it connects to the `db` service inside the Docker network:

```bash
docker compose run --rm --build seeder        # seed 42
docker compose run --rm --build seeder 7      # seed 7
```

`run` starts the database if it is not running and waits until the schema is loaded. `--build` rebuilds the image after code changes; Docker's cache makes this quick when nothing changed. The seeder is in the `seed` profile, so `docker compose up` does not start it.

### Locally

This requires JDK 21 or newer; Maven is downloaded automatically by the wrapper. Start the database, then run the seeder from the project root:

```bash
docker compose up -d
./mvnw compile exec:java                      # seed 42
./mvnw compile exec:java -Dexec.args="7"      # seed 7
```

The connection settings come from `.env` or environment variables, with environment variables taking precedence. `POSTGRES_DB` and `POSTGRES_PASSWORD` are required. `DB_HOST`, `DB_PORT` and `DB_USER` default to `localhost`, `5432` and `postgres`. The seeder and `docker-compose.yml` read the same `DB_PORT`, so one value in `.env` sets both.

The seeder only runs on an empty database and otherwise exits without changing anything. To seed again, reset the database with `docker compose down -v`.

## Analytical queries

15 analytical queries were written for the database before the schema was altered, so they work on the original schema. They are in the `queries` directory. Each query was analysed with `EXPLAIN` and `EXPLAIN ANALYZE` and then optimised where possible; the optimised versions are in `queries/optimized`.

To check how indexes affect the execution time of the queries, `indexes.sql` adds indexes to the tables. It can be run on a seeded database, after which the queries can be analysed again.

Examples of the queries:

- `p_half_time_full_time.sql`: shows, from the home team's point of view, how often a half-time lead is turned into a win and how often the result is reversed.
- `k_player_hat_tricks_k.sql`: finds players who scored at least three goals in one match and ranks them by the number of hat-tricks.
- `j_home_advantage_analysis.sql`: compares the points and goals that teams earn at home and away in league matches, and labels each team by how much it depends on playing at home.

## Altering the schema

`ddl_alter.sql` changes the structure and constraints of the database to meet modified business rules, and moves the existing data to the new structure.

Run it after seeding, because it fills the new role tables using an existing `Editor` and the seeder only works with the original schema. In Docker:

```bash
docker compose run --rm --build seeder        # seed first
docker compose run --rm migrate               # then alter the schema
```

The `migrate` service is in the `migrate` profile, so `docker compose up` does not start it. It runs the script with `psql` inside the Docker network. Locally, with `psql` installed, you can run it yourself instead:

```bash
psql -h localhost -p 5432 -U postgres -d football -v ON_ERROR_STOP=1 -f ddl_alter.sql
```

The script runs in one transaction, so if any statement fails nothing is changed. It can only be applied once: a second run fails on the columns it already added. 

## Access

These are the default addresses. If you set `DB_PORT` or `ADMINER_PORT`, use those ports instead.

- PostgreSQL: `localhost:5432`
- Adminer: <http://localhost:8080> (System: `PostgreSQL`, Server: `db`, Username: `postgres`, and the password and database from `.env`). 

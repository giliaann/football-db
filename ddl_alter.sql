BEGIN;

ALTER TABLE Competition
    ADD COLUMN gender CHAR(1) NOT NULL DEFAULT 'M',
    ADD CONSTRAINT ck_competition_gender CHECK ( gender IN ('M', 'F') );
ALTER TABLE Competition
    ALTER COLUMN gender DROP DEFAULT,
    DROP CONSTRAINT uk_competition_name_region,
    ADD CONSTRAINT uk_competition_name_region_gender UNIQUE (name, region_id, gender);

ALTER TABLE Team
    ADD COLUMN gender CHAR(1) NOT NULL DEFAULT 'M',
    ADD CONSTRAINT ck_team_gender CHECK ( gender IN ('M', 'F') );
ALTER TABLE Team
    ALTER COLUMN gender DROP DEFAULT,
    DROP CONSTRAINT uk_team_name,
    ADD CONSTRAINT uk_team_name_gender UNIQUE (name, gender);

ALTER TABLE Player
    ADD COLUMN gender CHAR(1) NOT NULL DEFAULT 'M',
    ADD CONSTRAINT ck_player_gender CHECK ( gender IN ('M', 'F') );
ALTER TABLE Player
    ALTER COLUMN gender DROP DEFAULT;

ALTER TABLE MatchEvent
    ADD COLUMN var_status VARCHAR(20) NOT NULL DEFAULT 'none',
    ADD CONSTRAINT ck_match_event_var_status CHECK ( var_status IN ('none', 'confirmed', 'rejected', 'changed') ),
    ADD CONSTRAINT ck_match_event_var_cancelled CHECK ( var_status <> 'rejected' OR is_cancelled );

ALTER TABLE EditionParticipation
    DROP CONSTRAINT pk_edition_participation;
ALTER TABLE EditionParticipation
    ADD COLUMN edition_participation_id integer GENERATED ALWAYS AS IDENTITY,
    ADD CONSTRAINT pk_edition_participation PRIMARY KEY (edition_participation_id),
    ADD CONSTRAINT uk_edition_participation_team_edition UNIQUE (team_id, edition_id);

ALTER TABLE TeamSquad
    DROP CONSTRAINT pk_team_squad;
ALTER TABLE TeamSquad
    ADD COLUMN team_squad_id integer GENERATED ALWAYS AS IDENTITY,
    ADD CONSTRAINT pk_team_squad PRIMARY KEY (team_squad_id),
    ADD CONSTRAINT uk_team_squad_team_player UNIQUE (team_id, player_id);

CREATE TABLE CoachRole
(
    coach_role_id     integer GENERATED ALWAYS AS IDENTITY,
    name              VARCHAR(40) NOT NULL,
    created_at        TIMESTAMP   NOT NULL DEFAULT now(),
    updated_at        TIMESTAMP   NOT NULL DEFAULT now(),
    last_edited_by_id integer     NOT NULL,
    CONSTRAINT pk_coach_role PRIMARY KEY (coach_role_id),
    CONSTRAINT uk_coach_role_name UNIQUE (name)
);

ALTER TABLE CoachRole
    ADD CONSTRAINT fk_coach_role_last_edited_by FOREIGN KEY (last_edited_by_id)
        REFERENCES Editor (editor_id)
        ON DELETE RESTRICT ON UPDATE CASCADE;

INSERT INTO CoachRole (name, last_edited_by_id)
SELECT r.name, e.editor_id
FROM (VALUES ('head_coach'), ('assistant_coach'), ('goalkeeping_coach'), ('fitness_coach')) AS r (name)
         CROSS JOIN (SELECT min(editor_id) AS editor_id FROM Editor) AS e
WHERE e.editor_id IS NOT NULL;

CREATE TABLE StaffMember
(
    staff_member_id   integer GENERATED ALWAYS AS IDENTITY,
    team_id           integer   NOT NULL,
    coach_id          integer   NOT NULL,
    coach_role_id     integer   NOT NULL,
    created_at        TIMESTAMP NOT NULL DEFAULT now(),
    updated_at        TIMESTAMP NOT NULL DEFAULT now(),
    last_edited_by_id integer   NOT NULL,
    CONSTRAINT pk_staff_member PRIMARY KEY (staff_member_id),
    CONSTRAINT uk_staff_member_team_coach UNIQUE (team_id, coach_id)
);

ALTER TABLE StaffMember
    ADD CONSTRAINT fk_staff_member_team FOREIGN KEY (team_id)
        REFERENCES Team (team_id)
        ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE StaffMember
    ADD CONSTRAINT fk_staff_member_coach FOREIGN KEY (coach_id)
        REFERENCES Coach (coach_id)
        ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE StaffMember
    ADD CONSTRAINT fk_staff_member_coach_role FOREIGN KEY (coach_role_id)
        REFERENCES CoachRole (coach_role_id)
        ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE StaffMember
    ADD CONSTRAINT fk_staff_member_last_edited_by FOREIGN KEY (last_edited_by_id)
        REFERENCES Editor (editor_id)
        ON DELETE RESTRICT ON UPDATE CASCADE;

INSERT INTO StaffMember (team_id, coach_id, coach_role_id, last_edited_by_id)
SELECT t.team_id, t.coach_id, cr.coach_role_id, t.last_edited_by_id
FROM Team t
         JOIN CoachRole cr ON cr.name = 'head_coach'
WHERE t.coach_id IS NOT NULL;

ALTER TABLE Team
    DROP CONSTRAINT fk_team_coach,
    DROP COLUMN coach_id;

ALTER TABLE Appearance
    ADD COLUMN coach_role_id integer,
    ADD COLUMN coach_no      smallint;

UPDATE Appearance a
SET coach_role_id = cr.coach_role_id,
    coach_no      = n.coach_no
FROM (SELECT appearance_id,
             row_number() OVER (PARTITION BY match_id, team_id ORDER BY appearance_id) AS coach_no
      FROM Appearance
      WHERE coach_id IS NOT NULL) AS n,
     CoachRole cr
WHERE a.appearance_id = n.appearance_id
  AND cr.name = 'head_coach';

ALTER TABLE Appearance
    ADD CONSTRAINT uk_appearance_coach_no UNIQUE (match_id, team_id, coach_no),
    ADD CONSTRAINT ck_appearance_coach_no CHECK ( coach_no IS NULL OR coach_no BETWEEN 1 AND 3 ),
    ADD CONSTRAINT ck_appearance_coach_role CHECK ( (coach_id IS NULL AND coach_role_id IS NULL AND coach_no IS NULL) OR
                                                    (coach_id IS NOT NULL AND coach_role_id IS NOT NULL AND coach_no IS NOT NULL) );

ALTER TABLE Appearance
    ADD CONSTRAINT fk_appearance_coach_role FOREIGN KEY (coach_role_id)
        REFERENCES CoachRole (coach_role_id)
        ON DELETE RESTRICT ON UPDATE CASCADE;

CREATE TABLE PersonalCoach
(
    personal_coach_id integer GENERATED ALWAYS AS IDENTITY,
    player_id         integer   NOT NULL,
    coach_id          integer   NOT NULL,
    start_date        DATE      NOT NULL,
    end_date          DATE,
    created_at        TIMESTAMP NOT NULL DEFAULT now(),
    updated_at        TIMESTAMP NOT NULL DEFAULT now(),
    last_edited_by_id integer   NOT NULL,
    CONSTRAINT pk_personal_coach PRIMARY KEY (personal_coach_id),
    CONSTRAINT uk_personal_coach_player_coach_start UNIQUE (player_id, coach_id, start_date),
    CONSTRAINT ck_personal_coach_dates CHECK ( end_date IS NULL OR end_date >= start_date )
);

ALTER TABLE PersonalCoach
    ADD CONSTRAINT fk_personal_coach_player FOREIGN KEY (player_id)
        REFERENCES Player (player_id)
        ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE PersonalCoach
    ADD CONSTRAINT fk_personal_coach_coach FOREIGN KEY (coach_id)
        REFERENCES Coach (coach_id)
        ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE PersonalCoach
    ADD CONSTRAINT fk_personal_coach_last_edited_by FOREIGN KEY (last_edited_by_id)
        REFERENCES Editor (editor_id)
        ON DELETE RESTRICT ON UPDATE CASCADE;

CREATE TABLE RefereeRole
(
    referee_role_id   integer GENERATED ALWAYS AS IDENTITY,
    name              VARCHAR(40) NOT NULL,
    created_at        TIMESTAMP   NOT NULL DEFAULT now(),
    updated_at        TIMESTAMP   NOT NULL DEFAULT now(),
    last_edited_by_id integer     NOT NULL,
    CONSTRAINT pk_referee_role PRIMARY KEY (referee_role_id),
    CONSTRAINT uk_referee_role_name UNIQUE (name)
);

ALTER TABLE RefereeRole
    ADD CONSTRAINT fk_referee_role_last_edited_by FOREIGN KEY (last_edited_by_id)
        REFERENCES Editor (editor_id)
        ON DELETE RESTRICT ON UPDATE CASCADE;

INSERT INTO RefereeRole (name, last_edited_by_id)
SELECT r.name, e.editor_id
FROM (VALUES ('main_referee'), ('assistant_referee'), ('fourth_official'), ('var_referee'), ('assistant_var_referee')) AS r (name)
         CROSS JOIN (SELECT min(editor_id) AS editor_id FROM Editor) AS e
WHERE e.editor_id IS NOT NULL;

CREATE TABLE RefereeAssignment
(
    referee_assignment_id integer GENERATED ALWAYS AS IDENTITY,
    match_id              integer   NOT NULL,
    referee_id            integer   NOT NULL,
    referee_role_id       integer   NOT NULL,
    created_at            TIMESTAMP NOT NULL DEFAULT now(),
    updated_at            TIMESTAMP NOT NULL DEFAULT now(),
    last_edited_by_id     integer   NOT NULL,
    CONSTRAINT pk_referee_assignment PRIMARY KEY (referee_assignment_id),
    CONSTRAINT uk_referee_assignment_match_referee UNIQUE (match_id, referee_id)
);

ALTER TABLE RefereeAssignment
    ADD CONSTRAINT fk_referee_assignment_match FOREIGN KEY (match_id)
        REFERENCES Match (match_id)
        ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE RefereeAssignment
    ADD CONSTRAINT fk_referee_assignment_referee FOREIGN KEY (referee_id)
        REFERENCES Referee (referee_id)
        ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE RefereeAssignment
    ADD CONSTRAINT fk_referee_assignment_referee_role FOREIGN KEY (referee_role_id)
        REFERENCES RefereeRole (referee_role_id)
        ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE RefereeAssignment
    ADD CONSTRAINT fk_referee_assignment_last_edited_by FOREIGN KEY (last_edited_by_id)
        REFERENCES Editor (editor_id)
        ON DELETE RESTRICT ON UPDATE CASCADE;

INSERT INTO RefereeAssignment (match_id, referee_id, referee_role_id, last_edited_by_id)
SELECT m.match_id, m.referee_id, rr.referee_role_id, m.last_edited_by_id
FROM Match m
         JOIN RefereeRole rr ON rr.name = 'main_referee';

ALTER TABLE Match
    DROP CONSTRAINT uk_match_referee_scheduled_at,
    DROP CONSTRAINT fk_match_referee,
    DROP COLUMN referee_id;

COMMIT;

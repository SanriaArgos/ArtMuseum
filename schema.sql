DROP SCHEMA IF EXISTS art_museum CASCADE;
CREATE SCHEMA art_museum;
SET search_path TO art_museum, public;

CREATE TABLE styles (
    style_id SERIAL PRIMARY KEY,
    name     VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE artists (
    artist_id  SERIAL PRIMARY KEY,
    full_name  VARCHAR(200) NOT NULL,
    birth_year SMALLINT,
    death_year SMALLINT,
    biography  TEXT,
    CONSTRAINT chk_artists_birth_year CHECK (birth_year BETWEEN -3000 AND 2100),
    CONSTRAINT chk_artists_death_year CHECK (death_year BETWEEN -3000 AND 2100),
    CONSTRAINT chk_artists_years      CHECK (death_year IS NULL OR birth_year IS NULL OR death_year >= birth_year)
);

CREATE TABLE halls (
    hall_id     SERIAL PRIMARY KEY,
    hall_number INT NOT NULL UNIQUE CHECK (hall_number > 0),
    name        VARCHAR(100) NOT NULL,
    floor       INT NOT NULL,
    map_x       NUMERIC(8, 2),
    map_y       NUMERIC(8, 2),
    CONSTRAINT chk_halls_floor CHECK (floor BETWEEN -5 AND 50)
);

CREATE TABLE curators (
    curator_id SERIAL PRIMARY KEY,
    full_name  VARCHAR(200) NOT NULL
);

CREATE TABLE languages (
    language_id SERIAL PRIMARY KEY,
    name        VARCHAR(50) NOT NULL UNIQUE
);


CREATE TABLE arts (
    art_id                      SERIAL PRIMARY KEY,
    title                       VARCHAR(200) NOT NULL,
    creation_year               SMALLINT,
    technique                   VARCHAR(100) NOT NULL,
    height_cm                   NUMERIC(8, 2),
    width_cm                    NUMERIC(8, 2),
    depth_cm                    NUMERIC(8, 2),
    condition_score             SMALLINT NOT NULL,
    value_score                 SMALLINT NOT NULL,
    transport_allowed           BOOLEAN NOT NULL,
    viewing_time_minutes        INT NOT NULL,
    acquisition_date            DATE NOT NULL,
    last_restoration_date       DATE,
    restoration_interval_months INT NOT NULL,
    hall_id                     INT REFERENCES halls(hall_id),
    CONSTRAINT chk_arts_creation_year CHECK (creation_year BETWEEN -3000 AND 2100),
    CONSTRAINT chk_arts_technique     CHECK (technique IN ('painting', 'sculpture', 'installation')),
    CONSTRAINT chk_arts_height        CHECK (height_cm > 0),
    CONSTRAINT chk_arts_width         CHECK (width_cm > 0),
    CONSTRAINT chk_arts_depth         CHECK (depth_cm > 0),
    CONSTRAINT chk_arts_condition     CHECK (condition_score BETWEEN 1 AND 10),
    CONSTRAINT chk_arts_value         CHECK (value_score BETWEEN 1 AND 10),
    CONSTRAINT chk_arts_viewing_time  CHECK (viewing_time_minutes > 0),
    CONSTRAINT chk_arts_interval      CHECK (restoration_interval_months > 0)
);

CREATE TABLE arts_artists (
    art_id       INT REFERENCES arts(art_id),
    artist_id    INT REFERENCES artists(artist_id),
    contribution VARCHAR(100),
    PRIMARY KEY (art_id, artist_id)
);

CREATE TABLE arts_styles (
    art_id   INT REFERENCES arts(art_id),
    style_id INT REFERENCES styles(style_id),
    PRIMARY KEY (art_id, style_id)
);

CREATE TABLE artists_styles (
    artist_id INT REFERENCES artists(artist_id),
    style_id  INT REFERENCES styles(style_id),
    PRIMARY KEY (artist_id, style_id)
);


CREATE TABLE exhibitions (
    exhibition_id SERIAL PRIMARY KEY,
    name          VARCHAR(200) NOT NULL,
    theme         VARCHAR(200),
    start_date    DATE NOT NULL,
    end_date      DATE NOT NULL,
    curator_id    INT NOT NULL REFERENCES curators(curator_id),
    CONSTRAINT chk_exhibitions_dates CHECK (end_date >= start_date)
);

CREATE TABLE exhibition_arts (
    exhibition_id INT REFERENCES exhibitions(exhibition_id),
    art_id        INT REFERENCES arts(art_id),
    PRIMARY KEY (exhibition_id, art_id)
);


CREATE TABLE visitors (
    visitor_id SERIAL PRIMARY KEY,
    full_name  VARCHAR(200) NOT NULL,
    email      VARCHAR(254),
    phone      VARCHAR(30),
    CONSTRAINT chk_visitors_email CHECK (email IS NULL OR email LIKE '%_@_%._%')
);

CREATE TABLE tickets (
    ticket_id         SERIAL PRIMARY KEY,
    visitor_id        INT NOT NULL REFERENCES visitors(visitor_id),
    ticket_type       VARCHAR(8) NOT NULL,
    price             NUMERIC(8, 2) NOT NULL CHECK (price >= 0),
    visit_date        DATE NOT NULL,
    entry_time        TIME,
    exit_time         TIME,
    purchase_datetime TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_tickets_type  CHECK (ticket_type IN ('adult', 'child', 'discount')),
    CONSTRAINT chk_tickets_times CHECK (exit_time IS NULL OR
                                        (entry_time IS NOT NULL AND exit_time > entry_time)),
    CONSTRAINT chk_tickets_purchase CHECK (purchase_datetime::date <= visit_date),
    CONSTRAINT chk_tickets_entry CHECK (entry_time IS NULL OR purchase_datetime::date < visit_date
                                        OR purchase_datetime::time <= entry_time)
);


CREATE TABLE audio_guides (
    guide_id         SERIAL PRIMARY KEY,
    inventory_number VARCHAR(50) NOT NULL UNIQUE,
    status           VARCHAR(30) NOT NULL DEFAULT 'available',
    CONSTRAINT chk_guides_status CHECK (status IN ('available', 'issued', 'maintenance', 'written_off'))
);

CREATE TABLE guide_issues (
    issue_id    SERIAL PRIMARY KEY,
    guide_id    INT NOT NULL REFERENCES audio_guides(guide_id),
    ticket_id   INT NOT NULL REFERENCES tickets(ticket_id),
    issued_at   TIMESTAMP NOT NULL,
    returned_at TIMESTAMP,
    CONSTRAINT chk_issues_dates CHECK (returned_at IS NULL OR returned_at >= issued_at)
);

CREATE TABLE guide_arts (
    guide_id    INT REFERENCES audio_guides(guide_id),
    art_id      INT REFERENCES arts(art_id),
    language_id INT REFERENCES languages(language_id),
    description TEXT NOT NULL,
    PRIMARY KEY (guide_id, art_id, language_id)
);

CREATE TABLE exhibition_visits (
    visit_id      SERIAL PRIMARY KEY,
    exhibition_id INT NOT NULL REFERENCES exhibitions(exhibition_id),
    ticket_id     INT NOT NULL REFERENCES tickets(ticket_id),
    entry_time    TIMESTAMP NOT NULL,
    exit_time     TIMESTAMP,
    CONSTRAINT chk_exhibition_visits_times CHECK (exit_time IS NULL OR exit_time > entry_time)
);

CREATE TABLE exhibition_reviews (
    review_id SERIAL PRIMARY KEY,
    visit_id  INT NOT NULL UNIQUE REFERENCES exhibition_visits(visit_id),
    rating    SMALLINT NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment   TEXT
);

CREATE TABLE art_movements (
    movement_id   SERIAL PRIMARY KEY,
    art_id        INT NOT NULL REFERENCES arts(art_id),
    from_hall_id  INT NOT NULL REFERENCES halls(hall_id),
    to_hall_id    INT NOT NULL REFERENCES halls(hall_id),
    movement_date TIMESTAMP NOT NULL,
    CONSTRAINT chk_art_movements_halls CHECK (from_hall_id <> to_hall_id)
);

CREATE TABLE hall_connections (
    from_hall_id        INT REFERENCES halls(hall_id),
    to_hall_id          INT REFERENCES halls(hall_id),
    travel_time_minutes INT NOT NULL CHECK (travel_time_minutes > 0),
    PRIMARY KEY (from_hall_id, to_hall_id),
    CONSTRAINT chk_hall_connections_halls CHECK (from_hall_id <> to_hall_id)
);

CREATE TABLE art_views (
    view_id   SERIAL PRIMARY KEY,
    art_id    INT NOT NULL REFERENCES arts(art_id),
    ticket_id INT NOT NULL REFERENCES tickets(ticket_id),
    viewed_at TIMESTAMP NOT NULL
);

CREATE TABLE restorations (
    restoration_id SERIAL PRIMARY KEY,
    art_id         INT NOT NULL REFERENCES arts(art_id),
    planned_date   DATE NOT NULL,
    completed_date DATE,
    status         VARCHAR(20) NOT NULL DEFAULT 'planned',
    CONSTRAINT chk_restorations_status CHECK (status IN ('planned', 'in_progress', 'completed', 'cancelled')),
    CONSTRAINT chk_restorations_completed CHECK (status <> 'completed' OR completed_date IS NOT NULL),
    CONSTRAINT chk_restorations_date CHECK (completed_date IS NULL OR status = 'completed')
);
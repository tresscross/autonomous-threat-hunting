-- Reference tables for the hunt store. Written as plain SQL; adapt types and
-- engines to your database. Every table is append-only: a change is a new row
-- with a later updated_at, and readers take the latest row per id. That keeps
-- the writer simple and gives you history for free.

-- One row per hunt version.
CREATE TABLE hunts (
    hunt_id              VARCHAR      NOT NULL,   -- e.g. H-0001
    updated_at           TIMESTAMP    NOT NULL,
    title                VARCHAR      NOT NULL,
    hunter               VARCHAR      NOT NULL,   -- a person, or a fixed name for the loop
    trigger_type         VARCHAR,                 -- article | case | hypothesis
    trigger_url          VARCHAR,
    techniques           VARCHAR[],
    tactics              VARCHAR[],
    platform             VARCHAR[],
    data_sources         VARCHAR[],
    agent_status         VARCHAR,                 -- pending | done | failed
    finding              BOOLEAN,
    findings_summary     VARCHAR,
    closure              VARCHAR,                 -- see docs/closures.md
    coverage             VARCHAR,                 -- tested | partly_tested | untested
    control_query        VARCHAR,
    control_status       VARCHAR,                 -- passed | zero | sparse | missing | invalid | unrelated | error | skipped
    control_population   BIGINT,                  -- events the control counted
    control_days         INTEGER,                 -- the window measured
    control_requested    INTEGER,                 -- the window claimed
    control_bucket_pct   DOUBLE PRECISION,        -- share of days with events
    body                 TEXT,                    -- the write-up
    created              TIMESTAMP    NOT NULL
);

-- One row per query the hunt sent (role 'hunt') plus the control code ran
-- (role 'control'). Built from the session's tool-call record after the hunt,
-- not from what the model says it ran. Derive query_id from hunt_id, position
-- and text so a redelivered write replaces rows.
CREATE TABLE hunt_queries (
    hunt_id       VARCHAR   NOT NULL,
    query_id      UUID      NOT NULL,
    seq           INTEGER   NOT NULL,
    role          VARCHAR   NOT NULL,   -- hunt | control
    platform      VARCHAR   NOT NULL,   -- which query tool
    query         TEXT      NOT NULL,
    window_start  VARCHAR,
    window_end    VARCHAR,
    row_count     BIGINT,
    outcome       VARCHAR   NOT NULL,   -- ok | empty | error | timeout | refused | running
    error         VARCHAR,
    recorded_at   TIMESTAMP NOT NULL
);

-- The telemetry-gap register. One row per gap a hunt reported. `source` is
-- 'agent' (the hunter wrote it) or 'code' (added by the runner: no query run,
-- a sensor not swept, a control that did not pass).
CREATE TABLE hunt_telemetry_gaps (
    gap_id       UUID      NOT NULL,
    hunt_id      VARCHAR   NOT NULL,
    updated_at   TIMESTAMP NOT NULL,
    source       VARCHAR   NOT NULL,
    log_source   VARCHAR,
    gap          TEXT      NOT NULL,
    state        VARCHAR   NOT NULL,    -- open | accepted | in_progress | closed | wont_fix | duplicate
    owner        VARCHAR,
    ticket       VARCHAR,
    note         VARCHAR,
    reviewed_by  VARCHAR,
    opened       TIMESTAMP NOT NULL
);

-- The hypothesis backlog. hypothesis_id is derived from hypothesis_key
-- (technique, sorted log sources, normalised title words), so the same idea
-- proposed again cannot be filed twice. See docs/coverage-gaps.md.
CREATE TABLE hunt_hypotheses (
    hypothesis_id        UUID      NOT NULL,
    updated_at           TIMESTAMP NOT NULL,
    hypothesis_key       VARCHAR   NOT NULL,
    title                VARCHAR   NOT NULL,
    hypothesis           TEXT      NOT NULL,
    rationale            TEXT,
    technique            VARCHAR   NOT NULL,
    tactic               VARCHAR,
    log_sources          VARCHAR[],
    lookback_days        INTEGER,
    discriminator        TEXT      NOT NULL,
    expected_observable  TEXT,
    origin               VARCHAR   NOT NULL,   -- ti_article | prior_hunt | coverage_gap
    origin_ref           VARCHAR,
    priority             INTEGER,
    state                VARCHAR   NOT NULL,   -- proposed | approved | rejected | deferred | consumed | duplicate
    dedup_of             VARCHAR,              -- what it repeats or resembles
    hunt_id              VARCHAR,              -- set when a hunt was started from it
    reviewed_by          VARCHAR,
    review_note          VARCHAR,
    run_id               VARCHAR,
    created              TIMESTAMP NOT NULL
);

-- One row per generation attempt, including the ones backpressure stopped.
CREATE TABLE hunt_generation_runs (
    run_id      VARCHAR   NOT NULL,
    at          TIMESTAMP NOT NULL,
    status      VARCHAR   NOT NULL,   -- requested | generated | paused | failed
    reason      VARCHAR,              -- why it paused or failed
    trigger     VARCHAR,              -- schedule | manual
    proposed    INTEGER,
    duplicates  INTEGER,
    counts      VARCHAR               -- the review-queue counts at the time, as JSON
);

-- A snapshot of rule coverage per generator run: one row per technique and
-- rule repository. See docs/coverage-gaps.md.
CREATE TABLE rule_coverage (
    run_id      VARCHAR   NOT NULL,
    at          TIMESTAMP NOT NULL,
    technique   VARCHAR   NOT NULL,
    repository  VARCHAR   NOT NULL,
    rules       INTEGER   NOT NULL
);

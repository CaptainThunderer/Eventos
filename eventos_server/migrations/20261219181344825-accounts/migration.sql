BEGIN;

--
-- ACTION CREATE TABLE
--
CREATE TABLE "event_attempt" (
    "id" bigserial PRIMARY KEY,
    "subject" text NOT NULL,
    "since" timestamp without time zone NOT NULL,
    "hits" bigint NOT NULL
);

-- Indexes
CREATE UNIQUE INDEX "event_attempt_unique" ON "event_attempt" USING btree ("subject");

--
-- ACTION CREATE TABLE
--
CREATE TABLE "event_handle" (
    "id" bigserial PRIMARY KEY,
    "username" text NOT NULL,
    "account" text NOT NULL,
    "loginAddress" text NOT NULL,
    "fullName" text NOT NULL,
    "contact" text
);

-- Indexes
CREATE UNIQUE INDEX "event_username_unique" ON "event_handle" USING btree ("username");
CREATE UNIQUE INDEX "event_account_unique" ON "event_handle" USING btree ("account");


--
-- MIGRATION VERSION FOR eventos
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('eventos', '20261219181344825-accounts', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261219181344825-accounts', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod', '20261016112037532', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261016112037532', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod_auth_idp
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod_auth_idp', '20261125164232178', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261125164232178', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod_auth_core
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod_auth_core', '20261016112140362', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261016112140362', "timestamp" = now();


COMMIT;

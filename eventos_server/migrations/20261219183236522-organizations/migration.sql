BEGIN;

--
-- ACTION CREATE TABLE
--
CREATE TABLE "event_organization" (
    "id" bigserial PRIMARY KEY,
    "owner" text NOT NULL,
    "name" text NOT NULL,
    "canonical" text NOT NULL
);

-- Indexes
CREATE UNIQUE INDEX "event_organization_identity" ON "event_organization" USING btree ("owner", "canonical");


--
-- MIGRATION VERSION FOR eventos
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('eventos', '20261219183236522-organizations', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261219183236522-organizations', "timestamp" = now();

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

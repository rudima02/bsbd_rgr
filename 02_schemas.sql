BEGIN;

CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS pgaudit;

CREATE SCHEMA app AUTHORIZATION app_owner;
CREATE SCHEMA ref AUTHORIZATION app_owner;
CREATE SCHEMA audit AUTHORIZATION audit_owner;
CREATE SCHEMA stg AUTHORIZATION dml_admin;

COMMENT ON SCHEMA app IS
    'Основные данные образовательного учреждения';

COMMENT ON SCHEMA ref IS
    'Справочные данные';

COMMENT ON SCHEMA audit IS
    'Данные аудита и журналирования событий безопасности';

COMMENT ON SCHEMA stg IS
    'Временные, импортируемые и служебные данные';

REVOKE ALL ON SCHEMA app FROM PUBLIC;
REVOKE ALL ON SCHEMA ref FROM PUBLIC;
REVOKE ALL ON SCHEMA audit FROM PUBLIC;
REVOKE ALL ON SCHEMA stg FROM PUBLIC;

REVOKE CREATE ON SCHEMA public FROM PUBLIC;

COMMIT;
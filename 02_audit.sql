BEGIN;

CREATE ROLE lab4_audit_writer NOLOGIN NOINHERIT NOSUPERUSER NOBYPASSRLS;
COMMENT ON ROLE lab4_audit_writer IS 'Владелец функции записи построчного аудита';
ALTER DEFAULT PRIVILEGES FOR ROLE lab4_audit_writer REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;

SET LOCAL ROLE audit_owner;
CREATE TABLE audit.row_change_log (
    log_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    changed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    login_role name NOT NULL,
    session_role name NOT NULL,
    schema_name name NOT NULL,
    table_name name NOT NULL,
    operation text NOT NULL CHECK (operation IN ('UPDATE', 'DELETE')),
    row_id bigint NOT NULL,
    segment_id bigint NOT NULL,
    old_data jsonb NOT NULL,
    new_data jsonb,
    changed_fields text[] NOT NULL,
    CHECK ((operation = 'DELETE') = (new_data IS NULL))
);
COMMENT ON TABLE audit.row_change_log IS 'История UPDATE и DELETE с исключением чувствительных значений';
COMMENT ON COLUMN audit.row_change_log.login_role IS 'Роль, открывшая сессию';
COMMENT ON COLUMN audit.row_change_log.session_role IS 'Роль SET ROLE либо роль входа';
COMMENT ON COLUMN audit.row_change_log.changed_fields IS 'Имена полей, значения которых изменились';
REVOKE ALL ON audit.row_change_log FROM PUBLIC;
GRANT SELECT ON audit.row_change_log TO auditor;
GRANT USAGE ON SCHEMA audit TO lab4_audit_writer;
GRANT INSERT ON audit.row_change_log TO lab4_audit_writer;
RESET ROLE;

CREATE FUNCTION audit.log_row_change() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $function$
DECLARE
    id_key text;
    safe_keys text[];
    old_row jsonb := to_jsonb(OLD);
    new_row jsonb;
    old_snapshot jsonb;
    new_snapshot jsonb;
    changed text[] := ARRAY[]::text[];
BEGIN
    IF TG_TABLE_SCHEMA <> 'app' OR TG_OP NOT IN ('UPDATE', 'DELETE') THEN
        RAISE EXCEPTION 'Unexpected audit trigger context';
    END IF;
    CASE TG_TABLE_NAME
        WHEN 'student' THEN
            id_key := 'student_id';
            safe_keys := ARRAY[id_key, 'segment_id', 'group_id'];
        WHEN 'personal_file' THEN
            id_key := 'personal_file_id';
            safe_keys := ARRAY[id_key, 'segment_id', 'created_at'];
        WHEN 'grade' THEN
            id_key := 'grade_id';
            safe_keys := ARRAY[id_key, 'segment_id', 'enrollment_id',
                               'assessment_type_id', 'graded_at'];
        ELSE RAISE EXCEPTION 'Unexpected audited table: %', TG_TABLE_NAME;
    END CASE;

    -- Только поля из разрешённого списка попадают в снимок.
    SELECT jsonb_object_agg(k, old_row -> k) INTO old_snapshot
    FROM unnest(safe_keys) AS allowed(k);
    IF TG_OP = 'UPDATE' THEN
        new_row := to_jsonb(NEW);
        SELECT jsonb_object_agg(k, new_row -> k) INTO new_snapshot
        FROM unnest(safe_keys) AS allowed(k);
        SELECT ARRAY(SELECT k FROM jsonb_object_keys(old_row) AS fields(k)
                     WHERE (old_row -> k) IS DISTINCT FROM (new_row -> k)
                     ORDER BY k) INTO changed;
    END IF;

    -- SECURITY DEFINER меняет current_user. SET ROLE остаётся свойством сессии.
    INSERT INTO audit.row_change_log
        (login_role, session_role, schema_name, table_name, operation,
         row_id, segment_id, old_data, new_data, changed_fields)
    VALUES (session_user,
            COALESCE(NULLIF(current_setting('role'), 'none'), session_user::text)::name,
            TG_TABLE_SCHEMA, TG_TABLE_NAME, TG_OP, (old_row ->> id_key)::bigint,
            (old_row ->> 'segment_id')::bigint, old_snapshot, new_snapshot, changed);
    RETURN NULL;
END
$function$;
ALTER FUNCTION audit.log_row_change() OWNER TO lab4_audit_writer;
REVOKE ALL ON FUNCTION audit.log_row_change() FROM PUBLIC;
COMMENT ON FUNCTION audit.log_row_change() IS 'Построчный аудит с разрешённым списком полей';

CREATE TRIGGER trg_lab4_student_history AFTER UPDATE OR DELETE ON app.student
    FOR EACH ROW EXECUTE FUNCTION audit.log_row_change();
CREATE TRIGGER trg_lab4_personal_file_history AFTER UPDATE OR DELETE ON app.personal_file
    FOR EACH ROW EXECUTE FUNCTION audit.log_row_change();
CREATE TRIGGER trg_lab4_grade_history AFTER UPDATE OR DELETE ON app.grade
    FOR EACH ROW EXECUTE FUNCTION audit.log_row_change();
COMMENT ON TRIGGER trg_lab4_student_history ON app.student IS 'История изменений студента';
COMMENT ON TRIGGER trg_lab4_personal_file_history ON app.personal_file IS 'История изменений личного дела';
COMMENT ON TRIGGER trg_lab4_grade_history ON app.grade IS 'История изменений оценки';
COMMIT;

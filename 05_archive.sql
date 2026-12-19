BEGIN;
SET LOCAL ROLE audit_owner;
CREATE TABLE audit.row_change_log_archive (
    LIKE audit.row_change_log INCLUDING CONSTRAINTS,
    archived_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (log_id)
);
COMMENT ON TABLE audit.row_change_log_archive IS 'Архив записей построчного аудита';
REVOKE ALL ON audit.row_change_log_archive FROM PUBLIC;
GRANT SELECT ON audit.row_change_log_archive TO auditor;

CREATE FUNCTION audit.backup_audit_logs(days_interval integer) RETURNS bigint
LANGUAGE plpgsql SECURITY INVOKER
SET search_path = pg_catalog, pg_temp
AS $function$
DECLARE
    moved bigint;
BEGIN
    IF days_interval IS NULL OR days_interval < 1 THEN
        RAISE EXCEPTION 'Срок хранения должен быть положительным числом дней'
            USING ERRCODE = '22023';
    END IF;
    WITH removed AS (
        DELETE FROM audit.row_change_log
        WHERE changed_at < statement_timestamp() - make_interval(days => days_interval)
        RETURNING log_id, changed_at, login_role, session_role, schema_name,
                  table_name, operation, row_id, segment_id, old_data,
                  new_data, changed_fields
    )
    INSERT INTO audit.row_change_log_archive
        (log_id, changed_at, login_role, session_role, schema_name,
         table_name, operation, row_id, segment_id, old_data, new_data, changed_fields)
    SELECT log_id, changed_at, login_role, session_role, schema_name,
           table_name, operation, row_id, segment_id, old_data, new_data, changed_fields
    FROM removed;
    GET DIAGNOSTICS moved = ROW_COUNT;
    RETURN moved;
END
$function$;
REVOKE ALL ON FUNCTION audit.backup_audit_logs(integer) FROM PUBLIC;
COMMENT ON FUNCTION audit.backup_audit_logs(integer) IS 'Атомарный перенос журнала по сроку хранения';
COMMIT;

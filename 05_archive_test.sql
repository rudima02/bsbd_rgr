BEGIN;
CREATE TEMP TABLE lab4_archive_test (phase text, item bigint, age_days integer) ON COMMIT DROP;
INSERT INTO audit.row_change_log
    (changed_at, login_role, session_role, schema_name, table_name,
     operation, row_id, segment_id, old_data, changed_fields)
SELECT transaction_timestamp() - make_interval(days => age_days),
       session_user, current_user, 'app', 'lab4_archive_test',
       'DELETE', id, 1, jsonb_build_object('test_id', id), ARRAY[]::text[]
FROM (VALUES (1,45), (2,60), (3,5)) AS sample(id, age_days);

INSERT INTO lab4_archive_test (phase, item, age_days)
SELECT '1 Before', row_id, extract(day FROM transaction_timestamp() - changed_at)::int
FROM audit.row_change_log WHERE table_name = 'lab4_archive_test';
INSERT INTO lab4_archive_test (phase, item) SELECT '2 Moved', audit.backup_audit_logs(30);
INSERT INTO lab4_archive_test (phase, item, age_days)
SELECT '3 Active', row_id, extract(day FROM transaction_timestamp() - changed_at)::int
FROM audit.row_change_log WHERE table_name = 'lab4_archive_test'
UNION ALL
SELECT '4 Archive', row_id, extract(day FROM transaction_timestamp() - changed_at)::int
FROM audit.row_change_log_archive WHERE table_name = 'lab4_archive_test';
INSERT INTO lab4_archive_test (phase, item) SELECT '5 Repeated', audit.backup_audit_logs(30);

DO $verify$
BEGIN
    IF (SELECT item FROM lab4_archive_test WHERE phase = '2 Moved') <> 2
       OR (SELECT item FROM lab4_archive_test WHERE phase = '5 Repeated') <> 0
       OR (SELECT array_agg(item ORDER BY item) FROM lab4_archive_test
           WHERE phase = '4 Archive') IS DISTINCT FROM ARRAY[1,2]::bigint[]
       OR (SELECT array_agg(item) FROM lab4_archive_test
           WHERE phase = '3 Active') IS DISTINCT FROM ARRAY[3]::bigint[] THEN
        RAISE EXCEPTION 'Unexpected archive contents';
    END IF;
    BEGIN
        PERFORM audit.backup_audit_logs(0);
        RAISE EXCEPTION 'Invalid interval was accepted';
    EXCEPTION WHEN invalid_parameter_value THEN
        INSERT INTO lab4_archive_test (phase, item) VALUES ('6 SQLSTATE', 22023);
    END;
END
$verify$;
SELECT phase, item, age_days FROM lab4_archive_test ORDER BY phase, item;
ROLLBACK;

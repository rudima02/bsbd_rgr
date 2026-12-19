-- Выполнить весь первый блок, затем отдельно два контрольных SELECT.
BEGIN;
CREATE TEMP TABLE lab4_test_result (test text, result text) ON COMMIT DROP;
DO $test$
DECLARE
    affected bigint;
    target_id bigint;
    target_status varchar;
    file_id bigint;
    aggregate_a bigint;
    aggregate_b bigint;
    hidden_state text;
    direct_state text;
    check_state text;
    legacy_success boolean;
BEGIN
    SELECT student_id, status, personal_file_id
    INTO STRICT target_id, target_status, file_id
    FROM app.student WHERE segment_id = 1;

    SET LOCAL ROLE lab3_user1;
    UPDATE app.v_grade_work SET graded_at = graded_at - interval '1 minute'
    WHERE grade_id = 1;
    GET DIAGNOSTICS affected = ROW_COUNT;
    IF affected <> 1 THEN RAISE EXCEPTION 'Expected one updated grade'; END IF;
    BEGIN
        UPDATE app.v_grade_work SET graded_at = CURRENT_TIMESTAMP + interval '1 day'
        WHERE grade_id = 1;
        RAISE EXCEPTION 'CHECK OPTION should have rejected the update';
    EXCEPTION WHEN SQLSTATE '44000' THEN check_state := SQLSTATE;
    END;
    SELECT success INTO legacy_success FROM app.update_student_status(
        target_id, CASE WHEN target_status = 'ACTIVE' THEN 'ACADEMIC_LEAVE' ELSE 'ACTIVE' END::varchar
    );
    IF legacy_success IS DISTINCT FROM true THEN
        RAISE EXCEPTION 'Legacy update_student_status failed';
    END IF;
    DELETE FROM app.grade WHERE grade_id = 2;
    GET DIAGNOSTICS affected = ROW_COUNT;
    IF affected <> 0 THEN RAISE EXCEPTION 'RLS admitted a foreign row'; END IF;
    DELETE FROM app.grade WHERE grade_id = 1;
    GET DIAGNOSTICS affected = ROW_COUNT;
    IF affected <> 1 THEN RAISE EXCEPTION 'Own row was not deleted'; END IF;

    RESET ROLE;
    IF NOT EXISTS (SELECT 1 FROM app.grade WHERE grade_id = 2 AND segment_id = 2) THEN
        RAISE EXCEPTION 'Foreign grade not found by administrator';
    END IF;
    UPDATE app.personal_file SET phone = 'LAB4_TEST_PHONE' WHERE personal_file_id = file_id;

    SET LOCAL ROLE lab4_reporter;
    SELECT sum(student_count) INTO aggregate_a
    FROM app.v_student_statistics GROUP BY segment_id HAVING sum(student_count) > 0;
    SELECT student_count INTO aggregate_b FROM app.v_student_statistics
    WHERE segment_id IN (SELECT segment_id FROM app.v_student_statistics);
    IF aggregate_a IS DISTINCT FROM 1 OR aggregate_b IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'Unexpected aggregate';
    END IF;
    BEGIN
        PERFORM student_id FROM app.v_student_statistics;
        RAISE EXCEPTION 'View returned individual data';
    EXCEPTION WHEN undefined_column THEN hidden_state := SQLSTATE;
    END;
    BEGIN
        PERFORM student_id FROM app.student;
        RAISE EXCEPTION 'Base table allowed direct SELECT';
    EXCEPTION WHEN insufficient_privilege THEN direct_state := SQLSTATE;
    END;
    RESET ROLE;

    IF (SELECT count(*) FROM audit.row_change_log
        WHERE changed_at >= transaction_timestamp()) <> 4 THEN
        RAISE EXCEPTION 'Unexpected count of audited events';
    END IF;
    IF EXISTS (
        SELECT 1 FROM audit.row_change_log AS l
        WHERE l.changed_at >= transaction_timestamp()
          AND (l.old_data ?| ARRAY['student_card_number','status','last_name','first_name',
                                 'middle_name','birth_date','passport_series','passport_number',
                                 'registration_address','phone','email','numeric_value','text_value','comment']
               OR l.new_data ?| ARRAY['student_card_number','status','last_name','first_name',
                                 'middle_name','birth_date','passport_series','passport_number',
                                 'registration_address','phone','email','numeric_value','text_value','comment'])
    ) THEN RAISE EXCEPTION 'Sensitive values in journal'; END IF;

    INSERT INTO lab4_test_result (test, result) VALUES
        ('CHECK OPTION', 'UPDATE 1 / SQLSTATE ' || check_state),
        ('HAVING / subquery', aggregate_a || ' / ' || aggregate_b),
        ('Individual column / direct SELECT', hidden_state || ' / ' || direct_state),
        ('RLS: foreign / own', 'DELETE 0 / DELETE 1'),
        ('Foreign row after DELETE', 'grade_id 2 remains'),
        ('Legacy update_student_status', 'success = true'),
        ('Audit', '4 events, no sensitive keys');
END
$test$;

SELECT test, result FROM lab4_test_result ORDER BY test;

-- После фиксации сводки выполнить отдельно:
SELECT table_name::text AS relation, operation AS op, row_id,
       session_role::text AS role, changed_fields AS fields,
       new_data IS NULL AS new_null
FROM audit.row_change_log
WHERE changed_at >= transaction_timestamp() ORDER BY log_id;
SELECT login_role, row_id,
       to_char(changed_at, 'HH24:MI:SS.MS') AS logged_at,
       to_char((old_data->>'graded_at')::timestamptz, 'HH24:MI:SS') AS old_time,
       to_char((new_data->>'graded_at')::timestamptz, 'HH24:MI:SS') AS new_time
FROM audit.row_change_log
WHERE changed_at >= transaction_timestamp() AND table_name = 'grade'
ORDER BY log_id;
ROLLBACK;

BEGIN;
SET LOCAL ROLE lab3_user1;
UPDATE app.v_grade_work
SET graded_at = CURRENT_TIMESTAMP + interval '1 day'
WHERE grade_id = 1;
ROLLBACK;

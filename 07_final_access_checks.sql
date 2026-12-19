-- Ожидается SQLSTATE 42703. 
BEGIN;
SET LOCAL ROLE lab4_reporter;
SELECT student_id
FROM app.v_student_statistics;

-- Ожидается DELETE 0. Второй блок выполняется в той же транзакции.
BEGIN;
SET LOCAL ROLE lab3_user1;
DELETE FROM app.grade WHERE grade_id = 2;

RESET ROLE;
SELECT current_user AS checked_as, grade_id, segment_id
FROM app.grade
WHERE grade_id = 2;
-- ROLLBACK;

WITH ordinary AS (
  SELECT oid, rolname FROM pg_roles
  WHERE rolname IN ('app_reader','app_writer','dml_admin','ddl_admin','lab4_reporter')
     OR rolname ~ '^lab[12]_(reader|writer|dml_admin|ddl_admin)$'
     OR rolname IN ('lab3_user1','lab3_user2')
), checks AS (
  SELECT u.rolname, bool_or(
    has_any_column_privilege(r.oid,'audit.grade_change_log','SELECT,INSERT,UPDATE')
    OR has_table_privilege(r.oid,'audit.grade_change_log','DELETE,TRUNCATE')
    OR has_any_column_privilege(r.oid,'audit.row_change_log','INSERT,UPDATE')
    OR has_table_privilege(r.oid,'audit.row_change_log','DELETE,TRUNCATE')
    OR has_any_column_privilege(r.oid,'audit.row_change_log_archive','INSERT,UPDATE')
    OR has_table_privilege(r.oid,'audit.row_change_log_archive','DELETE,TRUNCATE')
    OR has_function_privilege(r.oid,'audit.backup_audit_logs(integer)','EXECUTE')
  ) AS unexpected
  FROM ordinary u CROSS JOIN pg_roles r
  WHERE u.oid=r.oid OR pg_has_role(u.oid,r.oid,'SET')
  GROUP BY u.rolname
)
SELECT count(*) AS tested_roles,
 count(*) FILTER (WHERE unexpected) AS unexpected_access,
 (SELECT count(*) FROM lab4_current_data a JOIN lab4_baseline b USING (relation)
  WHERE a.fingerprint IS NOT DISTINCT FROM b.fingerprint AND a.records=b.records) AS data_same,
 (SELECT count(*) FROM pg_class WHERE relnamespace='app'::regnamespace
  AND relname IN ('student','grade','personal_file','enrollment','department',
  'study_group','course_offering','teacher') AND relrowsecurity AND relforcerowsecurity) AS force_rls,
 (SELECT count(*) FROM pg_indexes WHERE schemaname='app'
  AND indexname IN ('idx_rls_student','idx_rls_grade')) AS lr3_indexes,
 to_regnamespace('lab4_bench') IS NULL AS bench_gone,
 (SELECT count(*) FROM audit.row_change_log) AS test_log,
 (SELECT count(*) FROM audit.row_change_log_archive) AS test_archive
FROM checks;

WITH checks(check_name, ok) AS (VALUES
 ('grade view RLS', (SELECT count(*)=2 FROM pg_policies
  WHERE schemaname='app' AND tablename='grade'
    AND roles=ARRAY['lab4_view_owner'::name]
    AND qual='(segment_id = app.current_segment_id())'
    AND ((policyname='lab4_grade_view_select' AND cmd='SELECT')
      OR (policyname='lab4_grade_view_update' AND cmd='UPDATE'
       AND with_check='(segment_id = app.current_segment_id())')))),
 ('view role rights', has_column_privilege('lab4_view_owner','app.grade','graded_at','UPDATE')
  AND has_column_privilege('lab4_view_owner','app.grade','grade_id','SELECT')
  AND has_function_privilege('lab4_view_owner','app.current_segment_id()','EXECUTE')
  AND has_table_privilege('lab3_user1','app.v_grade_work','SELECT')
  AND has_table_privilege('lab3_user2','app.v_grade_work','SELECT')
  AND has_column_privilege('lab3_user1','app.v_grade_work','graded_at','UPDATE')
  AND has_column_privilege('lab3_user2','app.v_grade_work','graded_at','UPDATE')
  AND NOT has_column_privilege('lab3_user1','app.v_grade_work','segment_id','UPDATE')),
 ('audit writer', (SELECT pg_get_userbyid(proowner)='lab4_audit_writer' AND prosecdef
  FROM pg_proc WHERE oid='audit.log_row_change()'::regprocedure)
  AND has_table_privilege('lab4_audit_writer','audit.row_change_log','INSERT')
  AND NOT has_table_privilege('lab4_audit_writer','audit.row_change_log','SELECT,UPDATE,DELETE')),
 ('archive role', (SELECT pg_get_userbyid(proowner)='audit_owner' AND NOT prosecdef
  FROM pg_proc WHERE oid='audit.backup_audit_logs(integer)'::regprocedure)
  AND has_function_privilege('audit_owner','audit.backup_audit_logs(integer)','EXECUTE')
  AND has_table_privilege('auditor','audit.row_change_log_archive','SELECT')
  AND NOT has_function_privilege('auditor','audit.backup_audit_logs(integer)','EXECUTE')),
 ('previous routines', to_regprocedure('app.enroll_student(bigint,bigint)') IS NOT NULL
  AND to_regprocedure('app.assign_grade(bigint,smallint,numeric,text)') IS NOT NULL
  AND to_regprocedure('app.update_student_status(bigint,character varying)') IS NOT NULL),
 ('previous grade triggers', (SELECT count(*)=2 FROM pg_trigger
  WHERE tgrelid='app.grade'::regclass
    AND tgname IN ('trg_grade_change_audit','trg_grade_validate_scale')
    AND tgenabled='O')),
 ('audit and archive empty', NOT EXISTS (SELECT 1 FROM audit.row_change_log)
  AND NOT EXISTS (SELECT 1 FROM audit.row_change_log_archive)),
 ('experiment gone', to_regnamespace('lab4_bench') IS NULL)
)
SELECT check_name, ok FROM checks;

-- После сверки:
DROP VIEW pg_temp.lab4_current_data;
DROP TABLE pg_temp.lab4_baseline;


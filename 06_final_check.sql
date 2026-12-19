ROLLBACK;
SELECT l.relation, l.records,
       l.fingerprint IS NOT DISTINCT FROM b.fingerprint AS same,
       c.relrowsecurity AS rls, c.relforcerowsecurity AS force
FROM lab4_current_data AS l
JOIN lab4_baseline AS b USING (relation)
JOIN pg_class AS c ON c.relname::text = l.relation
WHERE c.relnamespace = 'app'::regnamespace
ORDER BY l.relation;

SELECT
  has_table_privilege('lab4_reporter','app.v_student_statistics','SELECT') AS rpt,
  has_any_column_privilege('lab4_reporter','app.student','SELECT') AS base,
  has_column_privilege('lab3_user1','app.v_grade_work','graded_at','UPDATE') AS date_ok,
  has_column_privilege('lab3_user1','app.v_grade_work','segment_id','UPDATE') AS seg_upd,
  has_function_privilege('lab3_user1','audit.backup_audit_logs(integer)','EXECUTE') AS arch_exec,
  has_table_privilege('lab3_user1','audit.row_change_log','INSERT,UPDATE,DELETE') AS log_dml,
  to_regnamespace('lab4_bench') IS NULL AS clean,
  (SELECT count(*) FROM audit.row_change_log) AS active_log,
  (SELECT count(*) FROM audit.row_change_log_archive) AS archive;

DROP VIEW pg_temp.lab4_current_data;
DROP TABLE pg_temp.lab4_baseline;

-- Выполняется от postgres в базе bsbd после ЛР3.
BEGIN;

DO $setup$
BEGIN
    IF to_regclass('app.v_grade_work') IS NULL THEN
        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'lab4_view_owner') THEN
            CREATE ROLE lab4_view_owner NOLOGIN NOINHERIT NOSUPERUSER NOBYPASSRLS;
        END IF;
        GRANT USAGE ON SCHEMA app TO lab4_view_owner;
        GRANT EXECUTE ON FUNCTION app.current_segment_id() TO lab4_view_owner;
        GRANT SELECT (grade_id, enrollment_id, assessment_type_id, graded_at, segment_id),
              UPDATE (graded_at) ON app.grade TO lab4_view_owner;
        CREATE POLICY lab4_grade_view_select ON app.grade
            FOR SELECT TO lab4_view_owner USING (segment_id = app.current_segment_id());
        CREATE POLICY lab4_grade_view_update ON app.grade
            FOR UPDATE TO lab4_view_owner USING (segment_id = app.current_segment_id())
            WITH CHECK (segment_id = app.current_segment_id());
        CREATE VIEW app.v_grade_work WITH (security_barrier = true) AS
            SELECT grade_id, enrollment_id, assessment_type_id, graded_at, segment_id
            FROM app.grade WHERE graded_at <= CURRENT_TIMESTAMP
            WITH CASCADED CHECK OPTION;
        ALTER VIEW app.v_grade_work OWNER TO lab4_view_owner;
        COMMENT ON VIEW app.v_grade_work IS 'Неконфиденциальные реквизиты оценок';
        REVOKE ALL ON app.v_grade_work FROM PUBLIC;
        GRANT SELECT, UPDATE (graded_at) ON app.v_grade_work TO lab3_user1, lab3_user2;
    END IF;
END
$setup$;

CREATE ROLE lab4_reporter NOLOGIN NOINHERIT NOSUPERUSER NOBYPASSRLS;
COMMENT ON ROLE lab4_reporter IS 'Чтение статистики студентов своего сегмента';
LOCK TABLE ref.role_segment IN SHARE ROW EXCLUSIVE MODE;
INSERT INTO ref.role_segment (role_name, segment_id, actor_id)
SELECT 'lab4_reporter', 1, COALESCE(max(actor_id), 0) + 1
FROM ref.role_segment;

GRANT USAGE ON SCHEMA app TO lab4_reporter;
GRANT EXECUTE ON FUNCTION app.current_segment_id() TO lab4_reporter;
GRANT SELECT (student_id, segment_id) ON app.student TO lab4_view_owner;
CREATE POLICY lab4_student_view_select ON app.student
    FOR SELECT TO lab4_view_owner USING (segment_id = app.current_segment_id());
COMMENT ON POLICY lab4_student_view_select ON app.student IS
    'Студенты сегмента вызывающей роли для агрегирующего представления';

CREATE VIEW app.v_student_statistics WITH (security_barrier = true) AS
    SELECT segment_id, count(student_id) AS student_count
    FROM app.student
    GROUP BY segment_id;
ALTER VIEW app.v_student_statistics OWNER TO lab4_view_owner;
COMMENT ON VIEW app.v_student_statistics IS 'Количество студентов по доступному сегменту';
REVOKE ALL ON app.v_student_statistics FROM PUBLIC;
GRANT SELECT ON app.v_student_statistics TO lab4_reporter, lab3_user1, lab3_user2;

COMMIT;

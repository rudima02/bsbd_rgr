BEGIN;

CREATE SCHEMA lab4_bench;
CREATE TABLE lab4_bench.student (
    student_id bigint PRIMARY KEY, group_id bigint NOT NULL,
    segment_id bigint NOT NULL, status varchar(30) NOT NULL
);
CREATE TABLE lab4_bench.grade (
    grade_id bigint PRIMARY KEY, enrollment_id bigint NOT NULL,
    assessment_type_id smallint NOT NULL, segment_id bigint NOT NULL
);

INSERT INTO lab4_bench.student (student_id, group_id, segment_id, status)
SELECT g, 1 + (g / 10) % 80, 1 + g % 10,
       CASE WHEN (g / 10) % 100 = 0 THEN 'ACADEMIC_LEAVE' ELSE 'ACTIVE' END
FROM generate_series(1, 300000) AS data(g);
INSERT INTO lab4_bench.grade (grade_id, enrollment_id, assessment_type_id, segment_id)
SELECT g, 1 + (g / 10) % 1500, (1 + (g / 10) % 3)::smallint, 1 + g % 10
FROM generate_series(1, 300000) AS data(g);

CREATE UNIQUE INDEX idx_rls_student ON lab4_bench.student (segment_id, student_id);
CREATE INDEX idx_student_group_id ON lab4_bench.student (group_id);
CREATE INDEX idx_rls_grade ON lab4_bench.grade (segment_id, grade_id);
CREATE INDEX idx_grade_enrollment_id ON lab4_bench.grade (enrollment_id);
CREATE INDEX idx_grade_assessment_type_id ON lab4_bench.grade (assessment_type_id);

ANALYZE lab4_bench.student;
ANALYZE lab4_bench.grade;
GRANT USAGE ON SCHEMA lab4_bench TO lab3_user1;
GRANT SELECT ON lab4_bench.student, lab4_bench.grade TO lab3_user1;
CREATE POLICY segment_select ON lab4_bench.student FOR SELECT TO lab3_user1
    USING (segment_id = app.current_segment_id());
CREATE POLICY segment_select ON lab4_bench.grade FOR SELECT TO lab3_user1
    USING (segment_id = app.current_segment_id());

CREATE TABLE lab4_bench.measurement (
    test text NOT NULL, mode integer NOT NULL, run integer NOT NULL,
    plan jsonb NOT NULL, PRIMARY KEY (test, mode, run)
);

CREATE TABLE lab4_bench.demonstration_plan (
    test text NOT NULL, mode integer NOT NULL,
    plan_text text NOT NULL, PRIMARY KEY (test, mode)
);

DO $bench$
DECLARE
    mode_id integer;
    run_id integer;
    q record;
    suffix text;
    plan_doc json;
    plan_line text;
    plan_lines text[];
BEGIN
    FOR mode_id IN 1..4 LOOP
        IF mode_id = 2 THEN
            ALTER TABLE lab4_bench.student ENABLE ROW LEVEL SECURITY;
            ALTER TABLE lab4_bench.student FORCE ROW LEVEL SECURITY;
            ALTER TABLE lab4_bench.grade ENABLE ROW LEVEL SECURITY;
            ALTER TABLE lab4_bench.grade FORCE ROW LEVEL SECURITY;
        ELSIF mode_id = 3 THEN
            CREATE INDEX idx_student_segment_status ON lab4_bench.student (segment_id, status);
            CREATE INDEX idx_grade_segment_enrollment ON lab4_bench.grade (segment_id, enrollment_id);
        END IF;
        suffix := CASE WHEN mode_id < 4 THEN ' AND segment_id = 1' ELSE '' END;
        FOR q IN
            SELECT label, sql FROM (VALUES
                ('student', 'SELECT student_id FROM lab4_bench.student WHERE status = ''ACADEMIC_LEAVE'''),
                ('grade', 'SELECT grade_id FROM lab4_bench.grade WHERE enrollment_id = 42')
            ) AS queries(label, sql)
        LOOP
            FOR run_id IN 0..5 LOOP
                SET LOCAL ROLE lab3_user1;
                EXECUTE 'EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) ' || q.sql || suffix
                    INTO plan_doc;
                RESET ROLE;
                IF run_id > 0 THEN
                    INSERT INTO lab4_bench.measurement (test, mode, run, plan)
                    VALUES (q.label, mode_id, run_id, plan_doc::jsonb -> 0);
                END IF;
            END LOOP;

            -- отдельный план после пяти замеров
            IF mode_id <= 3 OR q.label = 'student' THEN
                plan_lines := ARRAY[]::text[];
                SET LOCAL ROLE lab3_user1;
                FOR plan_line IN EXECUTE 'EXPLAIN (ANALYZE, BUFFERS) ' || q.sql || suffix
                LOOP
                    plan_lines := array_append(plan_lines, plan_line);
                END LOOP;
                RESET ROLE;
                INSERT INTO lab4_bench.demonstration_plan (test, mode, plan_text)
                VALUES (q.label, mode_id, array_to_string(plan_lines, E'\n'));
            END IF;
        END LOOP;
    END LOOP;
END
$bench$;

CREATE VIEW lab4_bench.summary AS
WITH RECURSIVE nodes AS (
    SELECT test, mode, run, plan -> 'Plan' AS node FROM lab4_bench.measurement
    UNION ALL
    SELECT n.test, n.mode, n.run, p.node FROM nodes AS n
    CROSS JOIN LATERAL jsonb_array_elements(n.node -> 'Plans') AS p(node)
), scans AS (
    SELECT test, mode, run,
           string_agg(node ->> 'Node Type', ' + ') FILTER
               (WHERE node ->> 'Node Type' LIKE '%Scan') AS scan,
           string_agg(node ->> 'Index Name', ' + ') AS index_name
    FROM nodes GROUP BY test, mode, run
), stats AS (
    SELECT m.test, m.mode, m.run, s.scan, s.index_name,
           (m.plan ->> 'Planning Time')::numeric AS plan_ms,
           (m.plan ->> 'Execution Time')::numeric AS exec_ms,
           (m.plan #>> '{Plan,Actual Rows}')::integer AS rows,
           (m.plan #>> '{Plan,Shared Hit Blocks}')::integer AS hits,
           (m.plan #>> '{Plan,Shared Read Blocks}')::integer AS reads
    FROM lab4_bench.measurement AS m JOIN scans AS s USING (test, mode, run)
)
SELECT test, mode, min(scan) AS scan, min(index_name) AS index_name,
       percentile_disc(0.5) WITHIN GROUP (ORDER BY plan_ms) AS plan_ms,
       percentile_disc(0.5) WITHIN GROUP (ORDER BY exec_ms) AS exec_ms,
       min(rows) AS rows, min(rows) = max(rows) AS rows_stable,
       percentile_disc(0.5) WITHIN GROUP (ORDER BY hits) AS hits,
       percentile_disc(0.5) WITHIN GROUP (ORDER BY reads) AS reads,
       percentile_disc(0.5) WITHIN GROUP (ORDER BY hits + reads) AS buffers
FROM stats GROUP BY test, mode;

SELECT test AS query_name, mode, rows,
       plan_ms, exec_ms, hits, reads, buffers
FROM lab4_bench.summary ORDER BY test, mode;

-- медианы и планы по каждому режиму
SELECT 'median' AS result_type, test, mode, to_jsonb(s)::text AS payload
FROM lab4_bench.summary AS s
UNION ALL
SELECT 'plan', test, mode, plan_text
FROM lab4_bench.demonstration_plan
ORDER BY result_type, test, mode;

ROLLBACK;



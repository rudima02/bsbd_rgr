SET ROLE app_writer;
DELETE FROM app.grade WHERE grade_id = 1 AND false;

-- 03_request
RESET ROLE;
SET lc_messages = 'C';
SET ROLE app_writer;
SELECT current_user AS caller, app.current_segment_id() AS segment,
       localtime(0) AS requested,
       app.request_temp_privilege('delete_grade', 1)::time(0) AS expires;

-- 04_success
BEGIN;
SET LOCAL ROLE app_writer;
DO $$ BEGIN
 DELETE FROM app.grade WHERE grade_id = 1;
 RAISE NOTICE 'Удалено строк: %', FOUND::int;
 RAISE NOTICE 'Виден ли чужой сегмент: %',
   EXISTS(SELECT FROM app.grade WHERE segment_id = 2);
END $$;
ROLLBACK;

-- 05_expired
SET ROLE app_writer;
DO $$ BEGIN
 RAISE NOTICE 'Сейчас %, срок до %', clock_timestamp()::time(0),
   current_setting('app.temp_privilege_until')::timestamptz::time(0);
 DELETE FROM app.grade WHERE grade_id = 1;
 RAISE EXCEPTION 'Неожиданный успех, отмена изменений';
END $$;

-- 06_log
RESET ROLE;
SET ROLE auditor;
SELECT caller_role AS "Роль запроса", operation AS "Операция JIT",
       request_time::time(0) AS requested, expires_at::time(0) AS expires,
       expires_at > clock_timestamp() AS active
FROM audit.temp_access_log ORDER BY request_time DESC LIMIT 5;

-- 07_negative
RESET ROLE;
BEGIN;
SET LOCAL ROLE app_reader;
DO $$ BEGIN
 PERFORM app.request_temp_privilege('delete_grade',1);
 RAISE EXCEPTION 'Ошибка проверки роли';
EXCEPTION WHEN insufficient_privilege THEN
 RAISE NOTICE 'app_reader: отказ (%)', SQLSTATE;
END $$;
SET LOCAL ROLE app_writer;
DO $$ BEGIN
 BEGIN
  PERFORM app.request_temp_privilege('delete_student',1);
  RAISE EXCEPTION 'Ошибка проверки операции';
 EXCEPTION WHEN insufficient_privilege THEN
  RAISE NOTICE 'delete_student: отказ (%)',SQLSTATE;
 END;
 BEGIN
  PERFORM app.request_temp_privilege('delete_grade',0);
  RAISE EXCEPTION 'Ошибка проверки срока';
 EXCEPTION WHEN invalid_parameter_value THEN
  RAISE NOTICE 'Срок 0 минут: отказ (%)',SQLSTATE;
 END;
END $$;
SET LOCAL app.temp_privilege_until = '2099-01-01';
DO $$ BEGIN
 DELETE FROM app.grade WHERE grade_id=1;
 RAISE EXCEPTION 'Ошибка проверки GUC';
EXCEPTION WHEN insufficient_privilege THEN
 RAISE NOTICE 'Подмена срока: отказ (%)',SQLSTATE;
END $$;
ROLLBACK;

-- 08_final
RESET ROLE;
RESET lc_messages;
RESET app.jit_id;
RESET app.temp_privilege_until;
SELECT count(*) AS grades, bool_or(grade_id=1) AS restored,
 (SELECT count(*) FROM audit.temp_access_log) AS requests,
 (SELECT count(*) FROM audit.temp_access_log
  WHERE expires_at > clock_timestamp()) AS active,
 (SELECT count(*) FROM audit.row_change_log) AS changes
FROM app.grade;

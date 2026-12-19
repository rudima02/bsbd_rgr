BEGIN;
SET LOCAL lock_timeout='5s';
LOCK TABLE ref.role_segment IN SHARE ROW EXCLUSIVE MODE;
-- для демонстрации роль записи закреплена за кафедрой ИБ
INSERT INTO ref.role_segment(role_name,segment_id,actor_id)
SELECT 'app_writer',1,max(actor_id)+1 FROM ref.role_segment;
GRANT USAGE ON SCHEMA app TO app_writer;
GRANT EXECUTE ON FUNCTION app.current_segment_id() TO app_writer;
CREATE POLICY jit_writer_read ON app.grade FOR SELECT TO app_writer
 USING (segment_id=app.current_segment_id());
CREATE POLICY jit_writer_delete ON app.grade FOR DELETE TO app_writer
 USING (segment_id=app.current_segment_id());

CREATE TABLE audit.temp_access_log(
 request_time timestamptz NOT NULL,
 caller_role name NOT NULL,
 operation text NOT NULL CHECK(operation='delete_grade'),
 expires_at timestamptz NOT NULL CHECK(expires_at>request_time),
 login_role name NOT NULL,
 backend_pid int NOT NULL,
 segment_id bigint NOT NULL,
 request_id uuid PRIMARY KEY DEFAULT gen_random_uuid()
);
REVOKE ALL ON audit.temp_access_log FROM PUBLIC,app_writer,app_reader;
GRANT SELECT ON audit.temp_access_log TO auditor;
GRANT USAGE ON SCHEMA audit,app TO lab3_ctx_owner;
GRANT SELECT,INSERT ON audit.temp_access_log TO lab3_ctx_owner;
GRANT EXECUTE ON FUNCTION app.current_segment_id() TO lab3_ctx_owner;

CREATE FUNCTION app.request_temp_privilege(operation_name text,duration_min int)
RETURNS timestamptz LANGUAGE plpgsql SECURITY DEFINER
SET search_path=pg_catalog,pg_temp AS $$
DECLARE
 who name:=coalesce(nullif(current_setting('role'),'none'),session_user::text);
 t timestamptz:=clock_timestamp();
 deadline timestamptz;
 seg bigint:=app.current_segment_id();
 token uuid;
BEGIN
 IF who <> 'app_writer' OR operation_name IS DISTINCT FROM 'delete_grade'
    OR seg IS NULL THEN
   RAISE EXCEPTION 'Операция запрещена для роли %',who USING ERRCODE='42501';
 END IF;
 IF duration_min IS NULL OR duration_min NOT BETWEEN 1 AND 60 THEN
   RAISE EXCEPTION 'Допустимый срок от 1 до 60 минут' USING ERRCODE='22023';
 END IF;
 deadline:=t+make_interval(mins=>duration_min);
 INSERT INTO audit.temp_access_log(request_time,caller_role,operation,
   expires_at,login_role,backend_pid,segment_id)
 VALUES(t,who,operation_name,deadline,session_user,pg_backend_pid(),seg)
 RETURNING request_id INTO token;
 PERFORM set_config('app.temp_privilege_until',deadline::text,false);
 PERFORM set_config('app.jit_id',token::text,false);
 RETURN deadline;
END $$;
ALTER FUNCTION app.request_temp_privilege(text,int) OWNER TO lab3_ctx_owner;
REVOKE ALL ON FUNCTION app.request_temp_privilege(text,int) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION app.request_temp_privilege(text,int) TO app_writer;

-- проверяем также запись защищённого журнала
CREATE FUNCTION app.guard_grade_delete() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,pg_temp AS $$
DECLARE
 who name:=coalesce(nullif(current_setting('role'),'none'),session_user::text);
 seg bigint:=app.current_segment_id();
BEGIN
 IF who='postgres' AND session_user='postgres' THEN
   IF TG_LEVEL='ROW' THEN RETURN OLD; END IF;
   RETURN NULL;
 END IF;
 IF who <> 'app_writer' OR NOT EXISTS (
   SELECT FROM audit.temp_access_log l
   WHERE l.request_id=nullif(current_setting('app.jit_id',true),'')::uuid
   AND l.caller_role=who AND l.operation='delete_grade'
   AND l.login_role=session_user AND l.backend_pid=pg_backend_pid()
   AND l.segment_id=seg AND l.expires_at>clock_timestamp()
   AND l.expires_at=nullif(current_setting('app.temp_privilege_until',true),'')::timestamptz
 ) THEN
   RAISE EXCEPTION 'DELETE запрещён: временное право отсутствует или истекло'
     USING ERRCODE='42501';
 END IF;
 IF TG_LEVEL='ROW' THEN
   IF OLD.segment_id IS DISTINCT FROM seg THEN
     RAISE EXCEPTION 'Чужой сегмент' USING ERRCODE='42501';
   END IF;
   RETURN OLD;
 END IF;
 RETURN NULL;
END $$;
ALTER FUNCTION app.guard_grade_delete() OWNER TO lab3_ctx_owner;
REVOKE ALL ON FUNCTION app.guard_grade_delete() FROM PUBLIC;
CREATE TRIGGER jit_delete_stmt BEFORE DELETE ON app.grade
 FOR EACH STATEMENT EXECUTE FUNCTION app.guard_grade_delete();
CREATE TRIGGER jit_delete_row BEFORE DELETE ON app.grade
 FOR EACH ROW EXECUTE FUNCTION app.guard_grade_delete();
COMMIT;
SELECT tgname,tgenabled FROM pg_trigger
WHERE tgrelid='app.grade'::regclass AND tgname LIKE 'jit_%';
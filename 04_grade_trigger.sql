CREATE FUNCTION app.validate_grade_scale()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $grade_scale$
DECLARE
    v_scale text;
BEGIN
    SELECT a.grading_scale INTO v_scale
    FROM ref.assessment_type AS a
    WHERE a.assessment_type_id = NEW.assessment_type_id;

    IF NOT FOUND THEN
        RETURN NEW;
    END IF;

    IF (
        (v_scale = 'FIVE_POINT' AND NEW.numeric_value IN (2,3,4,5) AND NEW.text_value IS NULL)
        OR (v_scale = 'PERCENT' AND NEW.numeric_value BETWEEN 0 AND 100 AND NEW.text_value IS NULL)
        OR (v_scale = 'PASS_FAIL' AND NEW.numeric_value IS NULL
            AND NEW.text_value IN ('Зачтено','Не зачтено'))
    ) IS NOT TRUE THEN
        RAISE EXCEPTION 'Оценка не соответствует шкале %', v_scale
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$grade_scale$;

ALTER FUNCTION app.validate_grade_scale() OWNER TO lab2_function_owner;
REVOKE ALL ON FUNCTION app.validate_grade_scale() FROM PUBLIC;

CREATE TRIGGER trg_grade_validate_scale
BEFORE INSERT OR UPDATE ON app.grade
FOR EACH ROW EXECUTE FUNCTION app.validate_grade_scale();

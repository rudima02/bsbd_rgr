BEGIN;

SET LOCAL ROLE app_owner;


INSERT INTO app.enrollment (
    student_id,
    offering_id,
    enrolled_at
)
VALUES
    (
        (
            SELECT student_id
            FROM app.student
            WHERE student_card_number = '2026-0001'
        ),
        (
            SELECT co.offering_id
            FROM app.course_offering AS co
            JOIN app.discipline AS d
                ON d.discipline_id = co.discipline_id
            JOIN app.study_group AS g
                ON g.group_id = co.group_id
            WHERE d.code = 'DB'
              AND g.group_code = 'ИБ-26-01'
        ),
        DATE '2026-09-01'
    ),
    (
        (
            SELECT student_id
            FROM app.student
            WHERE student_card_number = '2026-0002'
        ),
        (
            SELECT co.offering_id
            FROM app.course_offering AS co
            JOIN app.discipline AS d
                ON d.discipline_id = co.discipline_id
            JOIN app.study_group AS g
                ON g.group_id = co.group_id
            WHERE d.code = 'PROG'
              AND g.group_code = 'ПИ-26-01'
        ),
        DATE '2026-09-01'
    ),
    (
        (
            SELECT student_id
            FROM app.student
            WHERE student_card_number = '2026-0003'
        ),
        (
            SELECT co.offering_id
            FROM app.course_offering AS co
            JOIN app.discipline AS d
                ON d.discipline_id = co.discipline_id
            JOIN app.study_group AS g
                ON g.group_id = co.group_id
            WHERE d.code = 'NET'
              AND g.group_code = 'ТК-26-01'
        ),
        DATE '2026-09-01'
    ),
    (
        (
            SELECT student_id
            FROM app.student
            WHERE student_card_number = '2026-0004'
        ),
        (
            SELECT co.offering_id
            FROM app.course_offering AS co
            JOIN app.discipline AS d
                ON d.discipline_id = co.discipline_id
            JOIN app.study_group AS g
                ON g.group_id = co.group_id
            WHERE d.code = 'IS'
              AND g.group_code = 'ЗИ-26-01'
        ),
        DATE '2026-09-01'
    ),
    (
        (
            SELECT student_id
            FROM app.student
            WHERE student_card_number = '2026-0005'
        ),
        (
            SELECT co.offering_id
            FROM app.course_offering AS co
            JOIN app.discipline AS d
                ON d.discipline_id = co.discipline_id
            JOIN app.study_group AS g
                ON g.group_id = co.group_id
            WHERE d.code = 'SE'
              AND g.group_code = 'ПИ-26-02'
        ),
        DATE '2026-09-01'
    ),
    (
        (
            SELECT student_id
            FROM app.student
            WHERE student_card_number = '2026-0006'
        ),
        (
            SELECT co.offering_id
            FROM app.course_offering AS co
            JOIN app.discipline AS d
                ON d.discipline_id = co.discipline_id
            JOIN app.study_group AS g
                ON g.group_id = co.group_id
            WHERE d.code = 'OS'
              AND g.group_code = 'ВТ-26-01'
        ),
        DATE '2026-09-01'
    ),
    (
        (
            SELECT student_id
            FROM app.student
            WHERE student_card_number = '2026-0007'
        ),
        (
            SELECT co.offering_id
            FROM app.course_offering AS co
            JOIN app.discipline AS d
                ON d.discipline_id = co.discipline_id
            JOIN app.study_group AS g
                ON g.group_id = co.group_id
            WHERE d.code = 'WEB'
              AND g.group_code = 'ЦТ-26-01'
        ),
        DATE '2026-09-01'
    ),
    (
        (
            SELECT student_id
            FROM app.student
            WHERE student_card_number = '2026-0008'
        ),
        (
            SELECT co.offering_id
            FROM app.course_offering AS co
            JOIN app.discipline AS d
                ON d.discipline_id = co.discipline_id
            JOIN app.study_group AS g
                ON g.group_id = co.group_id
            WHERE d.code = 'ALG'
              AND g.group_code = 'ИС-26-01'
        ),
        DATE '2026-09-01'
    ),
    (
        (
            SELECT student_id
            FROM app.student
            WHERE student_card_number = '2026-0009'
        ),
        (
            SELECT co.offering_id
            FROM app.course_offering AS co
            JOIN app.discipline AS d
                ON d.discipline_id = co.discipline_id
            JOIN app.study_group AS g
                ON g.group_id = co.group_id
            WHERE d.code = 'CRYPTO'
              AND g.group_code = 'ИТ-26-01'
        ),
        DATE '2026-09-01'
    ),
    (
        (
            SELECT student_id
            FROM app.student
            WHERE student_card_number = '2026-0010'
        ),
        (
            SELECT co.offering_id
            FROM app.course_offering AS co
            JOIN app.discipline AS d
                ON d.discipline_id = co.discipline_id
            JOIN app.study_group AS g
                ON g.group_id = co.group_id
            WHERE d.code = 'DATA'
              AND g.group_code = 'УД-26-01'
        ),
        DATE '2026-09-01'
    );


INSERT INTO app.grade (
    enrollment_id,
    assessment_type_id,
    numeric_value,
    text_value
)
VALUES
    (
        (
            SELECT e.enrollment_id
            FROM app.enrollment AS e
            JOIN app.student AS s
                ON s.student_id = e.student_id
            WHERE s.student_card_number = '2026-0001'
        ),
        (
            SELECT assessment_type_id
            FROM ref.assessment_type
            WHERE code = 'EXAM'
        ),
        5,
        NULL
    ),
    (
        (
            SELECT e.enrollment_id
            FROM app.enrollment AS e
            JOIN app.student AS s
                ON s.student_id = e.student_id
            WHERE s.student_card_number = '2026-0002'
        ),
        (
            SELECT assessment_type_id
            FROM ref.assessment_type
            WHERE code = 'EXAM'
        ),
        4,
        NULL
    ),
    (
        (
            SELECT e.enrollment_id
            FROM app.enrollment AS e
            JOIN app.student AS s
                ON s.student_id = e.student_id
            WHERE s.student_card_number = '2026-0003'
        ),
        (
            SELECT assessment_type_id
            FROM ref.assessment_type
            WHERE code = 'TEST'
        ),
        87,
        NULL
    ),
    (
        (
            SELECT e.enrollment_id
            FROM app.enrollment AS e
            JOIN app.student AS s
                ON s.student_id = e.student_id
            WHERE s.student_card_number = '2026-0004'
        ),
        (
            SELECT assessment_type_id
            FROM ref.assessment_type
            WHERE code = 'CREDIT'
        ),
        NULL,
        'Зачтено'
    ),
    (
        (
            SELECT e.enrollment_id
            FROM app.enrollment AS e
            JOIN app.student AS s
                ON s.student_id = e.student_id
            WHERE s.student_card_number = '2026-0005'
        ),
        (
            SELECT assessment_type_id
            FROM ref.assessment_type
            WHERE code = 'COURSEWORK'
        ),
        5,
        NULL
    ),
    (
        (
            SELECT e.enrollment_id
            FROM app.enrollment AS e
            JOIN app.student AS s
                ON s.student_id = e.student_id
            WHERE s.student_card_number = '2026-0006'
        ),
        (
            SELECT assessment_type_id
            FROM ref.assessment_type
            WHERE code = 'EXAM'
        ),
        4,
        NULL
    ),
    (
        (
            SELECT e.enrollment_id
            FROM app.enrollment AS e
            JOIN app.student AS s
                ON s.student_id = e.student_id
            WHERE s.student_card_number = '2026-0007'
        ),
        (
            SELECT assessment_type_id
            FROM ref.assessment_type
            WHERE code = 'CREDIT'
        ),
        NULL,
        'Зачтено'
    ),
    (
        (
            SELECT e.enrollment_id
            FROM app.enrollment AS e
            JOIN app.student AS s
                ON s.student_id = e.student_id
            WHERE s.student_card_number = '2026-0008'
        ),
        (
            SELECT assessment_type_id
            FROM ref.assessment_type
            WHERE code = 'TEST'
        ),
        91,
        NULL
    ),
    (
        (
            SELECT e.enrollment_id
            FROM app.enrollment AS e
            JOIN app.student AS s
                ON s.student_id = e.student_id
            WHERE s.student_card_number = '2026-0009'
        ),
        (
            SELECT assessment_type_id
            FROM ref.assessment_type
            WHERE code = 'EXAM'
        ),
        5,
        NULL
    ),
    (
        (
            SELECT e.enrollment_id
            FROM app.enrollment AS e
            JOIN app.student AS s
                ON s.student_id = e.student_id
            WHERE s.student_card_number = '2026-0010'
        ),
        (
            SELECT assessment_type_id
            FROM ref.assessment_type
            WHERE code = 'COURSEWORK'
        ),
        4,
        NULL
    );


COMMIT;
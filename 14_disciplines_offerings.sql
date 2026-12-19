BEGIN;

SET LOCAL ROLE app_owner;


INSERT INTO app.discipline (
    code,
    name,
    hours_total,
    credits
)
VALUES
    (
        'DB',
        'Базы данных',
        144,
        4.0
    ),
    (
        'IS',
        'Информационная безопасность',
        144,
        4.0
    ),
    (
        'NET',
        'Компьютерные сети',
        108,
        3.0
    ),
    (
        'PROG',
        'Программирование',
        180,
        5.0
    ),
    (
        'OS',
        'Операционные системы',
        144,
        4.0
    ),
    (
        'CRYPTO',
        'Криптографические методы защиты информации',
        108,
        3.0
    ),
    (
        'WEB',
        'Веб-технологии',
        108,
        3.0
    ),
    (
        'DATA',
        'Управление данными',
        144,
        4.0
    ),
    (
        'ALG',
        'Алгоритмы и структуры данных',
        144,
        4.0
    ),
    (
        'SE',
        'Проектирование программных систем',
        108,
        3.0
    );


INSERT INTO app.course_offering (
    discipline_id,
    teacher_id,
    group_id,
    semester,
    academic_year_start
)
VALUES
    (
        (
            SELECT discipline_id
            FROM app.discipline
            WHERE code = 'DB'
        ),
        (
            SELECT teacher_id
            FROM app.teacher
            WHERE personnel_number = 'T-0001'
        ),
        (
            SELECT group_id
            FROM app.study_group
            WHERE group_code = 'ИБ-26-01'
        ),
        1,
        2026
    ),
    (
        (
            SELECT discipline_id
            FROM app.discipline
            WHERE code = 'PROG'
        ),
        (
            SELECT teacher_id
            FROM app.teacher
            WHERE personnel_number = 'T-0002'
        ),
        (
            SELECT group_id
            FROM app.study_group
            WHERE group_code = 'ПИ-26-01'
        ),
        1,
        2026
    ),
    (
        (
            SELECT discipline_id
            FROM app.discipline
            WHERE code = 'NET'
        ),
        (
            SELECT teacher_id
            FROM app.teacher
            WHERE personnel_number = 'T-0003'
        ),
        (
            SELECT group_id
            FROM app.study_group
            WHERE group_code = 'ТК-26-01'
        ),
        1,
        2026
    ),
    (
        (
            SELECT discipline_id
            FROM app.discipline
            WHERE code = 'IS'
        ),
        (
            SELECT teacher_id
            FROM app.teacher
            WHERE personnel_number = 'T-0004'
        ),
        (
            SELECT group_id
            FROM app.study_group
            WHERE group_code = 'ЗИ-26-01'
        ),
        1,
        2026
    ),
    (
        (
            SELECT discipline_id
            FROM app.discipline
            WHERE code = 'SE'
        ),
        (
            SELECT teacher_id
            FROM app.teacher
            WHERE personnel_number = 'T-0005'
        ),
        (
            SELECT group_id
            FROM app.study_group
            WHERE group_code = 'ПИ-26-02'
        ),
        1,
        2026
    ),
    (
        (
            SELECT discipline_id
            FROM app.discipline
            WHERE code = 'OS'
        ),
        (
            SELECT teacher_id
            FROM app.teacher
            WHERE personnel_number = 'T-0006'
        ),
        (
            SELECT group_id
            FROM app.study_group
            WHERE group_code = 'ВТ-26-01'
        ),
        1,
        2026
    ),
    (
        (
            SELECT discipline_id
            FROM app.discipline
            WHERE code = 'WEB'
        ),
        (
            SELECT teacher_id
            FROM app.teacher
            WHERE personnel_number = 'T-0007'
        ),
        (
            SELECT group_id
            FROM app.study_group
            WHERE group_code = 'ЦТ-26-01'
        ),
        1,
        2026
    ),
    (
        (
            SELECT discipline_id
            FROM app.discipline
            WHERE code = 'ALG'
        ),
        (
            SELECT teacher_id
            FROM app.teacher
            WHERE personnel_number = 'T-0008'
        ),
        (
            SELECT group_id
            FROM app.study_group
            WHERE group_code = 'ИС-26-01'
        ),
        1,
        2026
    ),
    (
        (
            SELECT discipline_id
            FROM app.discipline
            WHERE code = 'CRYPTO'
        ),
        (
            SELECT teacher_id
            FROM app.teacher
            WHERE personnel_number = 'T-0009'
        ),
        (
            SELECT group_id
            FROM app.study_group
            WHERE group_code = 'ИТ-26-01'
        ),
        1,
        2026
    ),
    (
        (
            SELECT discipline_id
            FROM app.discipline
            WHERE code = 'DATA'
        ),
        (
            SELECT teacher_id
            FROM app.teacher
            WHERE personnel_number = 'T-0010'
        ),
        (
            SELECT group_id
            FROM app.study_group
            WHERE group_code = 'УД-26-01'
        ),
        1,
        2026
    );


COMMIT;
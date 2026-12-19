BEGIN;

SET LOCAL ROLE app_owner;


INSERT INTO app.student (
    personal_file_id,
    group_id,
    student_card_number,
    admission_date,
    status
)
VALUES
    (
        (
            SELECT personal_file_id
            FROM app.personal_file
            WHERE passport_series = 'ST-01'
              AND passport_number = '000001'
        ),
        (
            SELECT group_id
            FROM app.study_group
            WHERE group_code = 'ИБ-26-01'
        ),
        '2026-0001',
        DATE '2026-09-01',
        'ACTIVE'
    ),
    (
        (
            SELECT personal_file_id
            FROM app.personal_file
            WHERE passport_series = 'ST-02'
              AND passport_number = '000002'
        ),
        (
            SELECT group_id
            FROM app.study_group
            WHERE group_code = 'ПИ-26-01'
        ),
        '2026-0002',
        DATE '2026-09-01',
        'ACTIVE'
    ),
    (
        (
            SELECT personal_file_id
            FROM app.personal_file
            WHERE passport_series = 'ST-03'
              AND passport_number = '000003'
        ),
        (
            SELECT group_id
            FROM app.study_group
            WHERE group_code = 'ТК-26-01'
        ),
        '2026-0003',
        DATE '2026-09-01',
        'ACTIVE'
    ),
    (
        (
            SELECT personal_file_id
            FROM app.personal_file
            WHERE passport_series = 'ST-04'
              AND passport_number = '000004'
        ),
        (
            SELECT group_id
            FROM app.study_group
            WHERE group_code = 'ЗИ-26-01'
        ),
        '2026-0004',
        DATE '2026-09-01',
        'ACTIVE'
    ),
    (
        (
            SELECT personal_file_id
            FROM app.personal_file
            WHERE passport_series = 'ST-05'
              AND passport_number = '000005'
        ),
        (
            SELECT group_id
            FROM app.study_group
            WHERE group_code = 'ПИ-26-02'
        ),
        '2026-0005',
        DATE '2026-09-01',
        'ACTIVE'
    ),
    (
        (
            SELECT personal_file_id
            FROM app.personal_file
            WHERE passport_series = 'ST-06'
              AND passport_number = '000006'
        ),
        (
            SELECT group_id
            FROM app.study_group
            WHERE group_code = 'ВТ-26-01'
        ),
        '2026-0006',
        DATE '2026-09-01',
        'ACTIVE'
    ),
    (
        (
            SELECT personal_file_id
            FROM app.personal_file
            WHERE passport_series = 'ST-07'
              AND passport_number = '000007'
        ),
        (
            SELECT group_id
            FROM app.study_group
            WHERE group_code = 'ЦТ-26-01'
        ),
        '2026-0007',
        DATE '2026-09-01',
        'ACTIVE'
    ),
    (
        (
            SELECT personal_file_id
            FROM app.personal_file
            WHERE passport_series = 'ST-08'
              AND passport_number = '000008'
        ),
        (
            SELECT group_id
            FROM app.study_group
            WHERE group_code = 'ИС-26-01'
        ),
        '2026-0008',
        DATE '2026-09-01',
        'ACTIVE'
    ),
    (
        (
            SELECT personal_file_id
            FROM app.personal_file
            WHERE passport_series = 'ST-09'
              AND passport_number = '000009'
        ),
        (
            SELECT group_id
            FROM app.study_group
            WHERE group_code = 'ИТ-26-01'
        ),
        '2026-0009',
        DATE '2026-09-01',
        'ACTIVE'
    ),
    (
        (
            SELECT personal_file_id
            FROM app.personal_file
            WHERE passport_series = 'ST-10'
              AND passport_number = '000010'
        ),
        (
            SELECT group_id
            FROM app.study_group
            WHERE group_code = 'УД-26-01'
        ),
        '2026-0010',
        DATE '2026-09-01',
        'ACTIVE'
    );


INSERT INTO app.teacher (
    personal_file_id,
    department_id,
    personnel_number,
    position,
    hire_date
)
VALUES
    (
        (
            SELECT personal_file_id
            FROM app.personal_file
            WHERE passport_series = 'TC-01'
              AND passport_number = '100001'
        ),
        (
            SELECT d.department_id
            FROM app.department AS d
            JOIN app.educational_institution AS i
                ON i.institution_id = d.institution_id
            WHERE i.short_name = 'СТУ'
              AND d.code = 'IB'
        ),
        'T-0001',
        'Доцент',
        DATE '2012-09-01'
    ),
    (
        (
            SELECT personal_file_id
            FROM app.personal_file
            WHERE passport_series = 'TC-02'
              AND passport_number = '100002'
        ),
        (
            SELECT d.department_id
            FROM app.department AS d
            JOIN app.educational_institution AS i
                ON i.institution_id = d.institution_id
            WHERE i.short_name = 'НИИТ'
              AND d.code = 'SE'
        ),
        'T-0002',
        'Старший преподаватель',
        DATE '2015-09-01'
    ),
    (
        (
            SELECT personal_file_id
            FROM app.personal_file
            WHERE passport_series = 'TC-03'
              AND passport_number = '100003'
        ),
        (
            SELECT d.department_id
            FROM app.department AS d
            JOIN app.educational_institution AS i
                ON i.institution_id = d.institution_id
            WHERE i.short_name = 'СУТ'
              AND d.code = 'TC'
        ),
        'T-0003',
        'Профессор',
        DATE '2008-09-01'
    ),
    (
        (
            SELECT personal_file_id
            FROM app.personal_file
            WHERE passport_series = 'TC-04'
              AND passport_number = '100004'
        ),
        (
            SELECT d.department_id
            FROM app.department AS d
            JOIN app.educational_institution AS i
                ON i.institution_id = d.institution_id
            WHERE i.short_name = 'ИЦБ'
              AND d.code = 'IS'
        ),
        'T-0004',
        'Доцент',
        DATE '2016-02-01'
    ),
    (
        (
            SELECT personal_file_id
            FROM app.personal_file
            WHERE passport_series = 'TC-05'
              AND passport_number = '100005'
        ),
        (
            SELECT d.department_id
            FROM app.department AS d
            JOIN app.educational_institution AS i
                ON i.institution_id = d.institution_id
            WHERE i.short_name = 'САПН'
              AND d.code = 'AI'
        ),
        'T-0005',
        'Профессор',
        DATE '2005-09-01'
    ),
    (
        (
            SELECT personal_file_id
            FROM app.personal_file
            WHERE passport_series = 'TC-06'
              AND passport_number = '100006'
        ),
        (
            SELECT d.department_id
            FROM app.department AS d
            JOIN app.educational_institution AS i
                ON i.institution_id = d.institution_id
            WHERE i.short_name = 'ТИС'
              AND d.code = 'CE'
        ),
        'T-0006',
        'Доцент',
        DATE '2013-09-01'
    ),
    (
        (
            SELECT personal_file_id
            FROM app.personal_file
            WHERE passport_series = 'TC-07'
              AND passport_number = '100007'
        ),
        (
            SELECT d.department_id
            FROM app.department AS d
            JOIN app.educational_institution AS i
                ON i.institution_id = d.institution_id
            WHERE i.short_name = 'АИЦТ'
              AND d.code = 'DT'
        ),
        'T-0007',
        'Старший преподаватель',
        DATE '2017-09-01'
    ),
    (
        (
            SELECT personal_file_id
            FROM app.personal_file
            WHERE passport_series = 'TC-08'
              AND passport_number = '100008'
        ),
        (
            SELECT d.department_id
            FROM app.department AS d
            JOIN app.educational_institution AS i
                ON i.institution_id = d.institution_id
            WHERE i.short_name = 'КИУ'
              AND d.code = 'ES'
        ),
        'T-0008',
        'Доцент',
        DATE '2014-09-01'
    ),
    (
        (
            SELECT personal_file_id
            FROM app.personal_file
            WHERE passport_series = 'TC-09'
              AND passport_number = '100009'
        ),
        (
            SELECT d.department_id
            FROM app.department AS d
            JOIN app.educational_institution AS i
                ON i.institution_id = d.institution_id
            WHERE i.short_name = 'ОУИС'
              AND d.code = 'IT'
        ),
        'T-0009',
        'Профессор',
        DATE '2010-09-01'
    ),
    (
        (
            SELECT personal_file_id
            FROM app.personal_file
            WHERE passport_series = 'TC-10'
              AND passport_number = '100010'
        ),
        (
            SELECT d.department_id
            FROM app.department AS d
            JOIN app.educational_institution AS i
                ON i.institution_id = d.institution_id
            WHERE i.short_name = 'СИУД'
              AND d.code = 'DM'
        ),
        'T-0010',
        'Доцент',
        DATE '2011-09-01'
    );


COMMIT;
DROP TABLE IF EXISTS students;
DROP TABLE IF EXISTS courses;
DROP TABLE IF EXISTS enrollments;
DROP TABLE IF EXISTS notifications;

-----------------TABLE  KIRITISH------------------
CREATE TABLE students (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100)NOT NULL,
    birth_date DATE NOT NULL
);

CREATE TABLE courses (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100)NOT NULL
);

CREATE TABLE enrollments (
    id SERIAL PRIMARY KEY,
    student_id INT NOT NULL REFERENCES students(id),
    course_id INT NOT NULL REFERENCES courses(id),
    grade INT DEFAULT 0,
    enrollment_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE notifications(
    id SERIAL PRIMARY KEY,
    student_id INT,
    message TEXT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);



------------------MALUMOTLAR QO'SHISH------------

INSERT INTO students (name, birth_date) VALUES
('Ali', '2001-12-1'),
('Vali', '2002-11-10'),
('Hasan', '2003-2-22'),
('Husan', '2007-3-4'),
('Olim', '2112-4-7');


INSERT INTO courses (name) VALUES
('Math'),
('English'),
('Physics' ),
('Math' ),
('English' ),
('Physics' ),
('Math' ),
('English' );

-------------------TALABALAR YOSHINI HISOBLASH----------------
CREATE OR REPLACE FUNCTION calculate_age(birth_date DATE)
RETURNS INT AS $$
BEGIN
    RETURN extract(YEAR FROM age(birth_date));
END;
$$ LANGUAGE plpgsql;

SELECT NAME ,calculate_age(birth_date) AS age FROM students;


-------------------KURSGA RO'YXATGA QO'SHISH--------------------
CREATE OR REPLACE FUNCTION enroll_students(course_id INT, studentList TEXT)
RETURNS VOID AS $$
DECLARE
    studentID INT;
    cur CURSOR FOR 
        SELECT (jsonb_array_elements_text(studentList::jsonb))::INT;
BEGIN
    OPEN cur;
    LOOP
        FETCH cur INTO studentID;
        EXIT WHEN NOT FOUND;

        INSERT INTO enrollments(student_id, course_id, enrollment_at)
        VALUES (studentID, course_id, CURRENT_TIMESTAMP);
    END LOOP;
    CLOSE cur;
END;
$$ LANGUAGE plpgsql;

----------------------TALABALARGA XABAR YUBORISH------------------
CREATE OR REPLACE FUNCTION grade_update_notification()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.grade < OLD.grade THEN
        INSERT INTO notifications(student_id,message,created_at)
        VALUES (NEW.student_id,  'Sening bahoying pasaydi kop oqi yuravermay' || NEW.grade,CURRENT_TIMESTAMP);
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER grade_update_trigger
AFTER UPDATE ON enrollments
FOR EACH ROW
EXECUTE FUNCTION grade_update_notification();

--------------------------------TALABALAR BAHOSINI HISOBLASH------------------
CREATE OR REPLACE FUNCTION avg_grade(p_student_id INT)
RETURNS NUMERIC AS $$
DECLARE
    result NUMERIC;
BEGIN
    SELECT AVG(grade)
    INTO result
    FROM enrollments
    WHERE student_id = p_student_id;

    RETURN result;
END;
$$ LANGUAGE plpgsql;

SELECT name, avg_grade(id) FROM students;

---------------------------RO'YXATDAN O'TGAN TALABALARNI TEKSHIRISH----------------

CREATE OR REPLACE FUNCTION prevent_duplicate_enrollment()
RETURNS TRIGGER AS $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM enrollments
        WHERE student_id = NEW.student_id
        AND course_id = NEW.course_id
    ) THEN
        RAISE EXCEPTION 'Talaba bu kursga allaqachon yozilgan';
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER prevent_duplicate
BEFORE INSERT ON enrollments
FOR EACH ROW
EXECUTE FUNCTION prevent_duplicate_enrollment();



---------------- 2-TOPSHIRIQ---------------------------

--------------------ENG YAXSHI TALABA---------------------

CREATE OR REPLACE FUNCTION best_student(p_course_id INT)
RETURNS TABLE(name TEXT, grade INT, enrolled_at TIMESTAMP) AS $$
BEGIN
    RETURN QUERY
    SELECT s.name, e.grade, e.enrolled_at
    FROM enrollments e
    JOIN students s ON s.id = e.student_id
    WHERE e.course_id = p_course_id
    ORDER BY e.grade DESC
    LIMIT 1;
END;
$$ LANGUAGE plpgsql;


---------------------TALABALAR SONINI HISOBLASH------------------
CREATE OR REPLACE PROCEDURE count_students(
    p_course_id INT,
    OUT total INT
)
LANGUAGE plpgsql
AS $$
BEGIN
    SELECT COUNT(*)
    INTO total
    FROM enrollments
    WHERE course_id = p_course_id;
END;
$$;


-----------------------QO'SHILGAN TALABAGA XABAR YUBORISH---------------
CREATE OR REPLACE FUNCTION notify_new_enrollment()
RETURNS TRIGGER AS $$
BEGIN
INSERT INTO notifications(student_id, message)
VALUES (NEW.student_id, 'Royxatdan otish muvaffaqiyatli bajarildi');

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
CREATE TRIGGER new_enrollment_trigger
AFTER INSERT ON enrollments
FOR EACH ROW
EXECUTE FUNCTION notify_new_enrollment();
-- Lab 04: SQL Database (Idempotent Script)
-- Target: PostgreSQL 16.16, Database/User: sareen

-- 1. Schema (3NF + Constraints)
CREATE TABLE IF NOT EXISTS students (
  student_id SERIAL PRIMARY KEY,
  student_code VARCHAR(20) NOT NULL UNIQUE,
  full_name VARCHAR(120) NOT NULL,
  email VARCHAR(120) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS courses (
  course_id SERIAL PRIMARY KEY,
  course_code VARCHAR(20) NOT NULL UNIQUE,
  title VARCHAR(120) NOT NULL,
  credits INT NOT NULL CHECK (credits BETWEEN 1 AND 6)
);

CREATE TABLE IF NOT EXISTS enrollments (
  enrollment_id SERIAL PRIMARY KEY,
  student_id INT NOT NULL REFERENCES students(student_id),
  course_id INT NOT NULL REFERENCES courses(course_id),
  enrolled_at DATE NOT NULL DEFAULT CURRENT_DATE,
  grade VARCHAR(2) CHECK (grade IN ('A','B+','B','C+','C','D+','D','F','W')),
  UNIQUE (student_id, course_id)
);

CREATE TABLE IF NOT EXISTS enrollment_logs (
  log_id SERIAL PRIMARY KEY,
  student_code VARCHAR(20) NOT NULL,
  score INT NOT NULL
);

-- 2. Seed Data (safe to re-run)
INSERT INTO students (student_code, full_name, email) VALUES
  ('6760506001','นักศึกษา 01','s01@pnu.ac.th'),
  ('6760506002','นักศึกษา 02','s02@pnu.ac.th'),
  ('6760506003','นักศึกษา 03','s03@pnu.ac.th'),
  ('6760506004','นักศึกษา 04','s04@pnu.ac.th'),
  ('6760506005','นักศึกษา 05','s05@pnu.ac.th'),
  ('6760506006','นักศึกษา 06','s06@pnu.ac.th'),
  ('6760506007','นักศึกษา 07','s07@pnu.ac.th'),
  ('6760506008','นักศึกษา 08','s08@pnu.ac.th'),
  ('6760506009','นักศึกษา 09','s09@pnu.ac.th'),
  ('6760506010','นักศึกษา 10','s10@pnu.ac.th')
ON CONFLICT (student_code) DO NOTHING;

INSERT INTO courses (course_code, title, credits) VALUES
  ('CS101','Programming 1',3),
  ('CS102','Data Structures',3),
  ('CS201','Database Systems',3),
  ('CS202','Operating Systems',3),
  ('CS203','Computer Networks',3),
  ('CS301','Software Engineering',3),
  ('CS302','AI Basics',3),
  ('CS303','Web Development',3),
  ('MA101','Calculus 1',4),
  ('MA102','Discrete Math',3)
ON CONFLICT (course_code) DO NOTHING;

INSERT INTO enrollments (student_id, course_id, grade)
SELECT s.student_id, c.course_id, v.grade
FROM (VALUES
  ('6760506001','CS101','A'),
  ('6760506001','CS201','B+'),
  ('6760506002','CS101','B'),
  ('6760506002','CS102','A'),
  ('6760506003','CS201','A'),
  ('6760506004','CS202','A'),
  ('6760506005','CS203','B'),
  ('6760506006','CS301','B+'),
  ('6760506007','CS302','A'),
  ('6760506008','CS303','B'),
  ('6760506009','MA101','C')
) AS v(student_code, course_code, grade)
JOIN students s ON s.student_code = v.student_code
JOIN courses c ON c.course_code = v.course_code
ON CONFLICT (student_id, course_id) DO NOTHING;

INSERT INTO enrollment_logs (student_code, score)
SELECT 'STD' || LPAD(g::text, 4, '0'), (g % 100)
FROM generate_series(1, 1000) AS g
WHERE NOT EXISTS (SELECT 1 FROM enrollment_logs);

-- 3. Transaction Verification (rolls back so data stays unchanged)
BEGIN;
UPDATE courses SET credits = 5 WHERE course_code = 'CS101';
SELECT course_code, credits FROM courses WHERE course_code = 'CS101';
ROLLBACK;

-- 4. CRUD Checks (idempotent)
SELECT * FROM students WHERE student_code = '6760506001';

UPDATE enrollments e
SET grade = 'A'
FROM students s, courses c
WHERE e.student_id = s.student_id
  AND e.course_id = c.course_id
  AND s.student_code = '6760506004'
  AND c.course_code = 'CS202';

DELETE FROM enrollments e
USING students s, courses c
WHERE e.student_id = s.student_id
  AND e.course_id = c.course_id
  AND s.student_code = '6760506010'
  AND c.course_code = 'MA102';

-- 5. VIEW, CTE, JOIN, GROUP BY / HAVING
CREATE OR REPLACE VIEW v_student_enrollments AS
SELECT s.student_code, s.full_name, c.course_code, c.title, c.credits, e.grade
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
JOIN courses c ON e.course_id = c.course_id;

WITH course_counts AS (
  SELECT course_id, COUNT(*) AS total_enrolled
  FROM enrollments
  GROUP BY course_id
  HAVING COUNT(*) >= 1
)
SELECT c.course_code, cc.total_enrolled
FROM course_counts cc
JOIN courses c ON c.course_id = cc.course_id
ORDER BY c.course_code;

-- 6. Index & Performance Check
CREATE INDEX IF NOT EXISTS idx_logs_student_code ON enrollment_logs(student_code);
ANALYZE enrollment_logs;
EXPLAIN ANALYZE SELECT * FROM enrollment_logs WHERE student_code = 'STD0999';

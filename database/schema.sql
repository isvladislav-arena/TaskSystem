-- ============================================================
-- Информационная система учёта и контроля задач сотрудников
-- Схема базы данных (MySQL / MariaDB, InnoDB, utf8mb4)
-- ============================================================

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- ------------------------------------------------------------
-- Сотрудники
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS employees (
  id            INT UNSIGNED NOT NULL AUTO_INCREMENT,
  full_name     VARCHAR(200) NOT NULL                COMMENT 'Ф.И.О.',
  position      VARCHAR(150) NOT NULL DEFAULT ''     COMMENT 'Должность',
  phone         VARCHAR(50)  NOT NULL DEFAULT ''     COMMENT 'Телефон',
  email         VARCHAR(150) NOT NULL DEFAULT ''     COMMENT 'E-mail',
  login         VARCHAR(50)  NOT NULL                COMMENT 'Логин для входа',
  password_hash VARCHAR(255) NOT NULL                COMMENT 'Хэш пароля (password_hash)',
  photo         VARCHAR(255) NOT NULL DEFAULT ''     COMMENT 'Файл фото (photos/<имя>)',
  created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_employees_login (login)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ------------------------------------------------------------
-- Проекты
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS projects (
  id          INT UNSIGNED NOT NULL AUTO_INCREMENT,
  name        VARCHAR(200) NOT NULL,
  description TEXT,
  created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ------------------------------------------------------------
-- Задачи (карточка задания)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS tasks (
  id           INT UNSIGNED NOT NULL AUTO_INCREMENT,
  project_id   INT UNSIGNED DEFAULT NULL            COMMENT 'Проект (ссылка на projects.id)',
  name         VARCHAR(255) NOT NULL                COMMENT 'Наименование',
  date_created DATE NOT NULL                         COMMENT 'Дата постановки',
  deadline_plan DATE DEFAULT NULL                   COMMENT 'Дата окончания (план)',
  deadline_fact DATE DEFAULT NULL                   COMMENT 'Дата окончания (факт)',
  description  TEXT                                  COMMENT 'Описание',
  priority     ENUM('low','medium','high','critical') NOT NULL DEFAULT 'medium'
                                                       COMMENT 'Приоритет: low/medium/high/critical',
  progress     TINYINT UNSIGNED NOT NULL DEFAULT 0   COMMENT 'Процент выполнения 0..100',
  created_at   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_tasks_project (project_id),
  KEY idx_tasks_deadline_plan (deadline_plan),
  KEY idx_tasks_priority (priority),
  CONSTRAINT fk_tasks_project FOREIGN KEY (project_id)
      REFERENCES projects (id) ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT chk_tasks_progress CHECK (progress BETWEEN 0 AND 100)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ------------------------------------------------------------
-- Связь «задача — ответственные сотрудники» (M:N)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS task_employees (
  task_id     INT UNSIGNED NOT NULL,
  employee_id INT UNSIGNED NOT NULL,
  PRIMARY KEY (task_id, employee_id),
  KEY idx_te_employee (employee_id),
  CONSTRAINT fk_te_task FOREIGN KEY (task_id)
      REFERENCES tasks (id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_te_employee FOREIGN KEY (employee_id)
      REFERENCES employees (id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ------------------------------------------------------------
-- API-токены для мобильного приложения
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS api_tokens (
  token       VARCHAR(64) NOT NULL,
  employee_id INT UNSIGNED NOT NULL,
  created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  expires_at  TIMESTAMP NOT NULL,
  PRIMARY KEY (token),
  KEY idx_tokens_employee (employee_id),
  CONSTRAINT fk_tokens_employee FOREIGN KEY (employee_id)
      REFERENCES employees (id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

SET FOREIGN_KEY_CHECKS = 1;

-- ------------------------------------------------------------
-- Представление: задача с проектом и ответственными
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW v_tasks AS
SELECT
  t.id,
  t.project_id,
  p.name AS project_name,
  t.name,
  t.date_created,
  t.deadline_plan,
  t.deadline_fact,
  t.description,
  t.priority,
  t.progress,
  t.created_at,
  t.updated_at,
  (SELECT GROUP_CONCAT(e.full_name ORDER BY e.full_name SEPARATOR ', ')
     FROM task_employees te JOIN employees e ON e.id = te.employee_id
    WHERE te.task_id = t.id) AS employees
FROM tasks t
LEFT JOIN projects p ON p.id = t.project_id;

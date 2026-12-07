# Database Schema (PostgreSQL)

### 1. Database & Role Setup
- **Database Name**: `students_db`
- **Port**: `5432`

### 2. Table: `students`
| Column | Type | Constraints | Description |
| :--- | :--- | :--- | :--- |
| `id` | `SERIAL` | `PRIMARY KEY` | Auto-increment internal ID |
| `registration_number` | `VARCHAR(50)` | `UNIQUE NOT NULL` | Numéro d'inscription |
| `last_name` | `VARCHAR(100)` | `NOT NULL` | Nom de l'étudiant |
| `first_name` | `VARCHAR(100)` | `NOT NULL` | Prénom de l'étudiant |
| `specialty` | `VARCHAR(100)` | `NOT NULL` | Spécialité académique |
| `created_at` | `TIMESTAMP` | `DEFAULT CURRENT_TIMESTAMP` | Record creation timestamp |

### 3. Initialization Script (`database/init.sql`)
```sql
CREATE TABLE IF NOT EXISTS students (
    id SERIAL PRIMARY KEY,
    registration_number VARCHAR(50) UNIQUE NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    first_name VARCHAR(100) NOT NULL,
    specialty VARCHAR(100) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_students_specialty ON students(specialty);

INSERT INTO students (registration_number, last_name, first_name, specialty)
VALUES
    ('ING-2026-001', 'Hammami', 'Hayethem', 'Cloud Computing'),
    ('ING-2026-002', 'Trabelsi', 'Amira', 'Data Security'),
    ('ING-2026-003', 'Gharbi', 'Youssef', 'Cloud Computing')
ON CONFLICT (registration_number) DO NOTHING;
```
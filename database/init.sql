-- ============================================================================
-- University Student Management System - 3-Tier Cloud Project
-- Tier 3: PostgreSQL schema + seed data
--
-- Database: students_db
-- Run with:
--   psql -U postgres -h localhost -d students_db -f database/init.sql
--
-- This script is idempotent: it can be re-run safely.
-- ============================================================================

-- 1. Students table -----------------------------------------------------------
CREATE TABLE IF NOT EXISTS students (
    id SERIAL PRIMARY KEY,
    registration_number VARCHAR(50) UNIQUE NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    first_name VARCHAR(100) NOT NULL,
    specialty VARCHAR(100) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 2. Index used by the specialty filter endpoint -----------------------------
CREATE INDEX IF NOT EXISTS idx_students_specialty ON students(specialty);

-- 3. Seed rows (skipped automatically when the registration number exists) ----
INSERT INTO students (registration_number, last_name, first_name, specialty)
VALUES
    ('ING-2026-001', 'Hammami', 'Hayethem', 'Cloud Computing'),
    ('ING-2026-002', 'Trabelsi', 'Amira', 'Data Security'),
    ('ING-2026-003', 'Gharbi', 'Youssef', 'Cloud Computing')
ON CONFLICT (registration_number) DO NOTHING;

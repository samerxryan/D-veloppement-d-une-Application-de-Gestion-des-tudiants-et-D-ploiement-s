# Test Plan & Defense Demonstration Checklist

### 1. Backend API Unit/Integration Tests
| Test ID | Action | Endpoint | Expected Result |
| :--- | :--- | :--- | :--- |
| `T-01` | Health check | `GET /api/health` | `200 OK`, `database: connected` |
| `T-02` | Create valid student | `POST /api/students` | `201 Created`, returns ID |
| `T-03` | Create duplicate reg. number | `POST /api/students` | `409 Conflict`, clear error message |
| `T-04` | Fetch all students | `GET /api/students` | `200 OK`, JSON array returned |
| `T-05` | Filter by specialty | `GET /api/students?specialty=Cloud%20Computing` | Returns only matching specialty |
| `T-06` | Update student | `PUT /api/students/1` | `200 OK`, updated fields persisted |
| `T-07` | Delete student | `DELETE /api/students/1` | `200 OK`, removed from DB |

### 2. End-to-End 3-Tier Verification (Required for All 4 Environments)
1. Open Frontend URL in browser -> verify status badge shows **Backend & DB Connected**.
2. Add a new student via UI form -> confirm row appears in table and verify via `psql`: `SELECT * FROM students;`.
3. Filter by specialty -> confirm table updates dynamically via API call (`Network` tab in DevTools).
4. Edit student specialty -> refresh browser -> confirm persistence in PostgreSQL.
5. Delete student -> confirm removal from UI and PostgreSQL.
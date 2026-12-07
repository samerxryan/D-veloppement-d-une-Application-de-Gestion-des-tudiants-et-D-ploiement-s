# REST API Specification

**Base URL**: `http://<BACKEND_HOST>:5000/api`
**Content-Type**: `application/json`

### 1. Health Check
- **GET `/api/health`**
  - **Response `200 OK`**:
    ```json
    { "status": "ok", "database": "connected" }
    ```

### 2. List / Filter Students
- **GET `/api/students`**
- **Optional Query Parameter**: `?specialty=Cloud%20Computing`
  - **Response `200 OK`**:
    ```json
    [
      {
        "id": 1,
        "registration_number": "ETU-2026-001",
        "last_name": "Hammami",
        "first_name": "Hayethem",
        "specialty": "Cloud Computing",
        "created_at": "2026-12-06T20:00:00Z"
      }
    ]
    ```

### 3. Get Single Student
- **GET `/api/students/<int:id>`**
  - **Response `200 OK`**: Student JSON object.
  - **Response `404 Not Found`**: `{"error": "Student not found"}`

### 4. Create Student
- **POST `/api/students`**
  - **Request Body**:
    ```json
    {
      "registration_number": "ETU-2026-002",
      "last_name": "Ben Ali",
      "first_name": "Sami",
      "specialty": "Data Security"
    }
    ```
  - **Response `201 Created`**: Created student JSON object.
  - **Response `400 Bad Request`**: Missing required fields.
  - **Response `409 Conflict`**: `{"error": "Registration number already exists"}`

### 5. Update Student
- **PUT `/api/students/<int:id>`**
  - **Request Body**:
    ```json
    {
      "registration_number": "ETU-2026-002",
      "last_name": "Ben Ali",
      "first_name": "Sami",
      "specialty": "Cloud Computing"
    }
    ```
  - **Response `200 OK`**: Updated student JSON object.
  - **Response `404 Not Found` / `409 Conflict`**.

### 6. Delete Student
- **DELETE `/api/students/<int:id>`**
  - **Response `200 OK`**: `{"message": "Student deleted successfully"}`
  - **Response `404 Not Found`**: `{"error": "Student not found"}`

### 7. List Distinct Specialties
- **GET `/api/specialties`**
  - **Response `200 OK`**: `["Cloud Computing", "Data Security"]`
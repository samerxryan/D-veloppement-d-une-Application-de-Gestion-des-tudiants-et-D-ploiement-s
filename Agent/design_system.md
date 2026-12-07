# Design System & UI Specifications

### 1. Visual Direction
Clean, modern **Academic Admin Dashboard** aesthetic—high readability, crisp contrast, responsive layout, and zero external CSS framework dependencies.

### 2. Color Palette (CSS Variables)
```css
:root {
  --bg-page: #f4f6f9;
  --bg-surface: #ffffff;
  --primary: #1e40af;         /* Deep Academic Blue */
  --primary-hover: #1d4ed8;
  --secondary: #475569;       /* Slate Gray */
  --success: #15803d;         /* Status / Feedback Green */
  --danger: #b91c1c;          /* Delete / Error Red */
  --danger-hover: #991b1b;
  --warning: #b45309;         /* Edit Amber */
  --text-main: #0f172a;
  --text-muted: #64748b;
  --border-color: #e2e8f0;
  --radius: 8px;
  --shadow: 0 2px 8px rgba(15, 23, 42, 0.06);
}
```

### 3. Typography
- **Font Family**: `'Inter', system-ui, -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif`
- **Monospace (Registration Numbers)**: `'JetBrains Mono', 'Consolas', monospace`
- **Scale**: Page Title `1.5rem` (700), Section Headers `1.125rem` (600), Body/Table `0.95rem` (400), Labels `0.85rem` (500).

### 4. Layout & Components
- **Header Bar**: University title ("Gestion des Étudiants — Cloud 3-Tier"), live backend health status indicator badge (`Connected` / `Disconnected`).
- **Control Bar**:
  - Specialty Filter Dropdown (`All Specialties`, `Cloud Computing`, `Data Security`, `Software Engineering`, `Networks & Telecom`, plus dynamic options from existing records).
  - Search input by name or registration number.
  - Primary CTA Button: `+ Ajouter un étudiant`.
- **Student Form (Card or Modal)**:
  - Fields: `Numéro d'inscription`, `Nom`, `Prénom`, `Spécialité`.
  - Supports both **Create** mode and **Edit** mode cleanly.
- **Data Table**:
  - Columns: `N° Inscription`, `Nom`, `Prénom`, `Spécialité`, `Actions` (`Modifier`, `Supprimer`).
  - Empty state message when no students match the filter.
- **Toast Notifications**: Non-blocking alert banner for success/error feedback.
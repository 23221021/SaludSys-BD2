# SaludSys — Sistema de Gestión Clínica y Hospitalaria

Proyecto de **Base de Datos II** (Grupo 5) con base de datos en **SQL Server (`SaludSysDB`)** e interfaz web local en **Python (Flask)** conectada en tiempo real mediante ODBC.

## Contenido del Repositorio

- `SaludSysDB.sql` — Script T-SQL completo (esquemas `Admision`, `Clinica`, `Seguridad`, tablas, triggers de auditoría e inmutabilidad, procedimientos almacenados ACID, roles y datos iniciales).
- `SaludSysDB.bak` — Archivo de respaldo nativo de SQL Server Management Studio (SSMS).
- `app.py` — Servidor backend Flask conectado a `.\SQLEXPRESS` → `SaludSysDB`.
- `templates/index.html` — Interfaz web (Panel & Camas, Pacientes con registro y edición, Farmacia & Recetas, Auditoría).

## Cómo ejecutar

### 1. Base de datos (SQL Server Management Studio)
- Opción A: Abrir `SaludSysDB.sql` en SSMS y ejecutarlo.
- Opción B: En SSMS hacer clic derecho en **Databases → Restore Database...** y seleccionar `SaludSysDB.bak`.

### 2. Interfaz Web (Localhost)
```bash
pip install flask pyodbc
python app.py
```
Abrir en el navegador: `http://127.0.0.1:5000`

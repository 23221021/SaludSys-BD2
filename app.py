from flask import Flask, jsonify, render_template, request
import pyodbc

app = Flask(__name__)

CONN_STR = (
    "DRIVER={ODBC Driver 18 for SQL Server};"
    "SERVER=.\\SQLEXPRESS;"
    "DATABASE=SaludSysDB;"
    "Trusted_Connection=yes;"
    "TrustServerCertificate=yes;"
)


def get_conn():
    return pyodbc.connect(CONN_STR, autocommit=False)


def rows_to_dicts(cursor):
    cols = [col[0] for col in cursor.description]
    result = []
    for row in cursor.fetchall():
        item = {}
        for col, val in zip(cols, row):
            if hasattr(val, "isoformat"):
                item[col] = val.isoformat()
            elif hasattr(val, "__float__") and type(val).__name__ == "Decimal":
                item[col] = float(val)
            else:
                item[col] = val
        result.append(item)
    return result


@app.route("/")
def index():
    return render_template("index.html")


@app.route("/api/dashboard")
def api_dashboard():
    with get_conn() as conn:
        cur = conn.cursor()

        cur.execute("SELECT * FROM Admision.vw_DisponibilidadCamas ORDER BY CodigoCama")
        camas = rows_to_dicts(cur)

        cur.execute("""
            SELECT h.IdHospitalizacion, p.IdPaciente, p.NumeroDocumento, p.NombresApellidos,
                   c.IdCama, c.CodigoCama, c.AreaHospitalaria, c.TarifaDiaria,
                   h.FechaIngreso, h.EstadoIngreso
            FROM Admision.Hospitalizacion h
            INNER JOIN Admision.Paciente p ON p.IdPaciente = h.IdPaciente
            INNER JOIN Admision.Cama c ON c.IdCama = h.IdCama
            WHERE h.EstadoIngreso = 'ACTIVO'
            ORDER BY h.FechaIngreso DESC
        """)
        hospitalizaciones = rows_to_dicts(cur)

        cur.execute("SELECT COUNT(*) FROM Admision.Paciente")
        total_pacientes = cur.fetchone()[0]

        cur.execute("SELECT COUNT(*) FROM Clinica.RecetaMedica WHERE EstadoReceta = 'PENDIENTE'")
        recetas_pendientes = cur.fetchone()[0]

        cur.execute("""
            SELECT IdPersonal, Nombres, EspecialidadCargo, RolSistema, ColegiaturaCMP, Activo
            FROM Seguridad.PersonalSalud
            WHERE Activo = 1
            ORDER BY RolSistema, Nombres
        """)
        personal = rows_to_dicts(cur)

        cur.execute("SELECT IdPaciente, NumeroDocumento, NombresApellidos, GrupoSanguineo FROM Admision.Paciente ORDER BY NombresApellidos")
        pacientes = rows_to_dicts(cur)

        return jsonify({
            "camas": camas,
            "hospitalizaciones": hospitalizaciones,
            "total_pacientes": total_pacientes,
            "recetas_pendientes": recetas_pendientes,
            "personal": personal,
            "pacientes": pacientes,
        })


@app.route("/api/pacientes", methods=["GET", "POST"])
def api_pacientes():
    with get_conn() as conn:
        cur = conn.cursor()
        if request.method == "GET":
            cur.execute("""
                SELECT IdPaciente, NumeroDocumento, NombresApellidos, FechaNacimiento,
                       GrupoSanguineo, Direccion, Telefono, FechaRegistro
                FROM Admision.Paciente
                ORDER BY IdPaciente DESC
            """)
            return jsonify(rows_to_dicts(cur))

        data = request.get_json(force=True)
        try:
            cur.execute("""
                INSERT INTO Admision.Paciente (NumeroDocumento, NombresApellidos, FechaNacimiento, GrupoSanguineo, Direccion, Telefono)
                VALUES (?, ?, ?, ?, ?, ?)
            """, (
                data["NumeroDocumento"],
                data["NombresApellidos"],
                data["FechaNacimiento"],
                data["GrupoSanguineo"],
                data.get("Direccion") or None,
                data.get("Telefono") or None,
            ))
            conn.commit()
            return jsonify({"ok": True, "message": "Paciente registrado correctamente."})
        except pyodbc.Error as e:
            conn.rollback()
            return jsonify({"ok": False, "error": str(e)}), 400


@app.route("/api/pacientes/<int:id_paciente>", methods=["PUT"])
def api_editar_paciente(id_paciente):
    data = request.get_json(force=True)
    with get_conn() as conn:
        cur = conn.cursor()
        try:
            cur.execute("""
                UPDATE Admision.Paciente
                SET NumeroDocumento = ?,
                    NombresApellidos = ?,
                    FechaNacimiento = ?,
                    GrupoSanguineo = ?,
                    Direccion = ?,
                    Telefono = ?
                WHERE IdPaciente = ?
            """, (
                data["NumeroDocumento"],
                data["NombresApellidos"],
                data["FechaNacimiento"],
                data["GrupoSanguineo"],
                data.get("Direccion") or None,
                data.get("Telefono") or None,
                id_paciente,
            ))
            conn.commit()
            return jsonify({"ok": True, "message": "Datos del paciente actualizados."})
        except pyodbc.Error as e:
            conn.rollback()
            return jsonify({"ok": False, "error": str(e)}), 400


@app.route("/api/camas/asignar", methods=["POST"])
def api_asignar_cama():
    data = request.get_json(force=True)
    with get_conn() as conn:
        cur = conn.cursor()
        try:
            cur.execute("""
                EXEC Admision.usp_AsignarCama
                    @IdPaciente = ?,
                    @IdCama = ?,
                    @IdPersonalIngreso = ?,
                    @IdMedicoGuardia = ?,
                    @DiagnosticoIngreso = ?
            """, (
                int(data["IdPaciente"]),
                int(data["IdCama"]),
                int(data["IdPersonalIngreso"]),
                int(data["IdMedicoGuardia"]),
                data["DiagnosticoIngreso"],
            ))
            conn.commit()
            return jsonify({"ok": True, "message": "Cama asignada y hospitalización iniciada."})
        except pyodbc.Error as e:
            conn.rollback()
            return jsonify({"ok": False, "error": str(e)}), 400



@app.route("/api/camas/liberar", methods=["POST"])
def api_liberar_cama():
    data = request.get_json(force=True)
    with get_conn() as conn:
        cur = conn.cursor()
        try:
            cur.execute("EXEC Admision.usp_LiberarCamaLimpieza @IdCama = ?", (int(data["IdCama"]),))
            conn.commit()
            return jsonify({"ok": True, "message": "Cama habilitada como DISPONIBLE."})
        except pyodbc.Error as e:
            conn.rollback()
            return jsonify({"ok": False, "error": str(e)}), 400



@app.route("/api/farmacia")
def api_farmacia():
    with get_conn() as conn:
        cur = conn.cursor()
        cur.execute("""
            SELECT IdMedicamento, CodigoSKU, NombreGenerico, UnidadMedida, PrecioVenta, StockActual, EsControlado
            FROM Clinica.vw_Vademecum
            ORDER BY NombreGenerico
        """)
        medicamentos = rows_to_dicts(cur)

        cur.execute("""
            SELECT r.IdReceta, r.IdAtencion, r.FechaPrescripcion, r.Observaciones, r.EstadoReceta,
                   p.NombresApellidos AS Paciente, ps.Nombres AS Medico, a.CodigoCIE10, a.Diagnostico
            FROM Clinica.RecetaMedica r
            INNER JOIN Clinica.AtencionClinica a ON a.IdAtencion = r.IdAtencion
            INNER JOIN Admision.Paciente p ON p.IdPaciente = a.IdPaciente
            INNER JOIN Seguridad.PersonalSalud ps ON ps.IdPersonal = a.IdMedico
            ORDER BY CASE WHEN r.EstadoReceta = 'PENDIENTE' THEN 0 ELSE 1 END, r.FechaPrescripcion DESC
        """)
        recetas = rows_to_dicts(cur)

        return jsonify({"medicamentos": medicamentos, "recetas": recetas})


@app.route("/api/farmacia/despachar", methods=["POST"])
def api_despachar():
    data = request.get_json(force=True)
    with get_conn() as conn:
        cur = conn.cursor()
        try:
            cur.execute(
                "EXEC Clinica.usp_DespacharReceta @IdAtencion = ?, @IdPersonalFarmacia = ?",
                (int(data["IdAtencion"]), int(data["IdPersonalFarmacia"])),
            )
            conn.commit()
            return jsonify({"ok": True, "message": "Receta despachada y stock actualizado en Kardex."})
        except pyodbc.Error as e:
            conn.rollback()
            return jsonify({"ok": False, "error": str(e)}), 400



@app.route("/api/farmacia/ingresar", methods=["POST"])
def api_ingresar_med():
    data = request.get_json(force=True)
    with get_conn() as conn:
        cur = conn.cursor()
        try:
            cur.execute(
                "EXEC Clinica.usp_IngresarMedicamento @IdMedicamento = ?, @IdPersonal = ?, @Cantidad = ?, @Observacion = ?",
                (
                    int(data["IdMedicamento"]),
                    int(data["IdPersonal"]),
                    float(data["Cantidad"]),
                    data.get("Observacion") or "Ingreso desde interfaz web",
                ),
            )
            conn.commit()
            return jsonify({"ok": True, "message": "Stock ingresado correctamente."})
        except pyodbc.Error as e:
            conn.rollback()
            return jsonify({"ok": False, "error": str(e)}), 400



@app.route("/api/bitacoras")
def api_bitacoras():
    with get_conn() as conn:
        cur = conn.cursor()
        cur.execute("SELECT TOP 15 IdBitacoraCama, CodigoCama, Accion, UsuarioSQL, FechaEvento, ValoresAnteriores, ValoresNuevos FROM Seguridad.BitacoraCamas ORDER BY IdBitacoraCama DESC")
        camas = rows_to_dicts(cur)

        cur.execute("SELECT TOP 15 IdBitacoraFarm, IdAtencion, IdMedicamento, DetalleEvento, UsuarioSQL, FechaEvento FROM Seguridad.BitacoraFarmacia ORDER BY IdBitacoraFarm DESC")
        farmacia = rows_to_dicts(cur)

        cur.execute("SELECT TOP 15 IdBitacoraFact, SerieNumero, Accion, MontoTotal, UsuarioSQL, FechaEvento FROM Seguridad.BitacoraFacturacion ORDER BY IdBitacoraFact DESC")
        facturacion = rows_to_dicts(cur)

        return jsonify({"camas": camas, "farmacia": farmacia, "facturacion": facturacion})


if __name__ == "__main__":
    app.run(host="127.0.0.1", port=5000, debug=False)

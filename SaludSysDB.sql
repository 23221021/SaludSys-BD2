/* =========================================================================================
   PROYECTO: SISTEMA DE GESTIÓN CLÍNICA Y HOSPITALARIA (SALUDSYS) - GRUPO 5
   INTEGRANTES:
     - LAUCATA MAMANI, RINJAR
     - LOPEZ ALBORNOZ, JOSE MIGUEL
     - CCAHUANA QUISPE, GUIDO RONALDO
   CURSO: Base de Datos II
   ENTORNO: SQL Server 2019 o superior (T-SQL)
========================================================================================= */

USE master;
GO

IF DB_ID('SaludSysDB') IS NOT NULL
BEGIN
    ALTER DATABASE SaludSysDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE SaludSysDB;
END
GO

CREATE DATABASE SaludSysDB;
GO

USE SaludSysDB;
GO

/* =========================================================================================
   FASE 1: DELIMITACIÓN DE ESQUEMAS Y GOBERNANZA (CREACIÓN DE ESQUEMAS)
========================================================================================= */
CREATE SCHEMA Admision;
GO
CREATE SCHEMA Clinica;
GO
CREATE SCHEMA Seguridad;
GO

/* =========================================================================================
   FASE 3: MODELO ENTIDAD-RELACIÓN CORE Y TABLAS COMPLEMENTARIAS POR ESQUEMA
========================================================================================= */

-- -----------------------------------------------------------------------------------------
-- 1. ESQUEMA SEGURIDAD: Personal asistencial/administrativo y bitácoras inmutables
-- -----------------------------------------------------------------------------------------
CREATE TABLE Seguridad.PersonalSalud (
    IdPersonal        INT IDENTITY(1,1) PRIMARY KEY,
    DNI               VARCHAR(12)  NOT NULL UNIQUE,
    ColegiaturaCMP    VARCHAR(20)  NULL, -- Requerido para médicos que prescriben controlados (RN-04)
    Nombres           VARCHAR(120) NOT NULL,
    EspecialidadCargo VARCHAR(60)  NOT NULL,
    RolSistema        VARCHAR(30)  NOT NULL CHECK (RolSistema IN ('ADMISION', 'MEDICO', 'FARMACIA', 'AUDITOR')),
    LoginSQL          VARCHAR(50)  NOT NULL UNIQUE,
    Activo            BIT          NOT NULL DEFAULT 1,
    FechaRegistro     DATETIME2    NOT NULL DEFAULT SYSDATETIME()
);
GO

CREATE TABLE Seguridad.HistorialClinicoLog (
    IdLog             INT IDENTITY(1,1) PRIMARY KEY,
    IdAtencion        INT          NOT NULL,
    Accion            VARCHAR(30)  NOT NULL,
    UsuarioSQL        SYSNAME      NOT NULL DEFAULT ORIGINAL_LOGIN(),
    HostEquipo        NVARCHAR(128) NOT NULL DEFAULT HOST_NAME(),
    FechaEvento       DATETIME2    NOT NULL DEFAULT SYSDATETIME(),
    ValoresAnteriores NVARCHAR(MAX) NULL CHECK (ValoresAnteriores IS NULL OR ISJSON(ValoresAnteriores) = 1),
    ValoresNuevos     NVARCHAR(MAX) NULL CHECK (ValoresNuevos IS NULL OR ISJSON(ValoresNuevos) = 1)
);
GO

CREATE TABLE Seguridad.BitacoraCamas (
    IdBitacoraCama    INT IDENTITY(1,1) PRIMARY KEY,
    IdCama            INT          NOT NULL,
    CodigoCama        VARCHAR(15)  NOT NULL,
    Accion            VARCHAR(40)  NOT NULL,
    UsuarioSQL        SYSNAME      NOT NULL DEFAULT ORIGINAL_LOGIN(),
    HostEquipo        NVARCHAR(128) NOT NULL DEFAULT HOST_NAME(),
    FechaEvento       DATETIME2    NOT NULL DEFAULT SYSDATETIME(),
    ValoresAnteriores NVARCHAR(MAX) NULL CHECK (ValoresAnteriores IS NULL OR ISJSON(ValoresAnteriores) = 1),
    ValoresNuevos     NVARCHAR(MAX) NULL CHECK (ValoresNuevos IS NULL OR ISJSON(ValoresNuevos) = 1)
);
GO

CREATE TABLE Seguridad.BitacoraFarmacia (
    IdBitacoraFarm    INT IDENTITY(1,1) PRIMARY KEY,
    IdMovimiento      INT          NULL,
    IdAtencion        INT          NULL,
    IdMedicamento     INT          NOT NULL,
    DetalleEvento     VARCHAR(200) NOT NULL,
    UsuarioSQL        SYSNAME      NOT NULL DEFAULT ORIGINAL_LOGIN(),
    HostEquipo        NVARCHAR(128) NOT NULL DEFAULT HOST_NAME(),
    FechaEvento       DATETIME2    NOT NULL DEFAULT SYSDATETIME(),
    DatosJSON         NVARCHAR(MAX) NULL CHECK (DatosJSON IS NULL OR ISJSON(DatosJSON) = 1)
);
GO

CREATE TABLE Seguridad.BitacoraFacturacion (
    IdBitacoraFact    INT IDENTITY(1,1) PRIMARY KEY,
    IdFactura         INT          NOT NULL,
    SerieNumero       VARCHAR(20)  NOT NULL,
    Accion            VARCHAR(40)  NOT NULL,
    MontoTotal        DECIMAL(10,2) NOT NULL,
    UsuarioSQL        SYSNAME      NOT NULL DEFAULT ORIGINAL_LOGIN(),
    HostEquipo        NVARCHAR(128) NOT NULL DEFAULT HOST_NAME(),
    FechaEvento       DATETIME2    NOT NULL DEFAULT SYSDATETIME(),
    DatosJSON         NVARCHAR(MAX) NULL CHECK (DatosJSON IS NULL OR ISJSON(DatosJSON) = 1)
);
GO

-- -----------------------------------------------------------------------------------------
-- 2. ESQUEMA ADMISION: Pacientes, camas, hospitalización, citas y facturación
-- -----------------------------------------------------------------------------------------
CREATE TABLE Admision.Paciente (
    IdPaciente        INT IDENTITY(1,1) PRIMARY KEY,
    NumeroDocumento   VARCHAR(15)  NOT NULL UNIQUE,
    NombresApellidos  VARCHAR(120) NOT NULL,
    FechaNacimiento   DATE         NOT NULL,
    GrupoSanguineo    VARCHAR(5)   NOT NULL CHECK (GrupoSanguineo IN ('O+','O-','A+','A-','B+','B-','AB+','AB-')),
    Direccion         VARCHAR(200) NULL, -- Denegado a rol_farmacia
    Telefono          VARCHAR(20)  NULL, -- Denegado a rol_farmacia
    FechaRegistro     DATETIME2    NOT NULL DEFAULT SYSDATETIME()
);
GO

CREATE TABLE Admision.Cama (
    IdCama            INT IDENTITY(1,1) PRIMARY KEY,
    CodigoCama        VARCHAR(15)   NOT NULL UNIQUE,
    AreaHospitalaria  VARCHAR(50)   NOT NULL,
    TarifaDiaria      DECIMAL(10,2) NOT NULL CHECK (TarifaDiaria > 0),
    EstadoCama        VARCHAR(25)   NOT NULL DEFAULT 'DISPONIBLE'
                      CHECK (EstadoCama IN ('DISPONIBLE', 'OCUPADA', 'MANTENIMIENTO_LIMPIEZA'))
);
GO

CREATE TABLE Admision.Hospitalizacion (
    IdHospitalizacion INT IDENTITY(1,1) PRIMARY KEY,
    IdPaciente        INT          NOT NULL,
    IdCama            INT          NOT NULL,
    IdPersonalIngreso INT          NOT NULL,
    FechaIngreso      DATETIME2    NOT NULL DEFAULT SYSDATETIME(),
    FechaAlta         DATETIME2    NULL,
    EstadoIngreso     VARCHAR(20)  NOT NULL DEFAULT 'ACTIVO'
                      CHECK (EstadoIngreso IN ('ACTIVO', 'ALTA_MEDICA', 'CANCELADO')),
    CONSTRAINT FK_Hosp_Paciente FOREIGN KEY (IdPaciente) REFERENCES Admision.Paciente(IdPaciente),
    CONSTRAINT FK_Hosp_Cama     FOREIGN KEY (IdCama)     REFERENCES Admision.Cama(IdCama),
    CONSTRAINT FK_Hosp_Personal FOREIGN KEY (IdPersonalIngreso) REFERENCES Seguridad.PersonalSalud(IdPersonal)
);
GO

-- RN-02: Índice único filtrado que impide dos hospitalizaciones ACTIVAS para el mismo paciente
CREATE UNIQUE INDEX UX_Paciente_HospitalizacionActiva
ON Admision.Hospitalizacion (IdPaciente)
WHERE EstadoIngreso = 'ACTIVO';
GO

CREATE TABLE Admision.CitaMedica (
    IdCita            INT IDENTITY(1,1) PRIMARY KEY,
    IdPaciente        INT          NOT NULL,
    IdMedico          INT          NOT NULL,
    FechaCita         DATETIME2    NOT NULL,
    MotivoConsulta    VARCHAR(200) NOT NULL,
    EstadoCita        VARCHAR(20)  NOT NULL DEFAULT 'PROGRAMADA'
                      CHECK (EstadoCita IN ('PROGRAMADA', 'ATENDIDA', 'CANCELADA')),
    CONSTRAINT FK_Cita_Paciente FOREIGN KEY (IdPaciente) REFERENCES Admision.Paciente(IdPaciente),
    CONSTRAINT FK_Cita_Medico   FOREIGN KEY (IdMedico)   REFERENCES Seguridad.PersonalSalud(IdPersonal)
);
GO

CREATE TABLE Admision.FacturaHospitalaria (
    IdFactura         INT IDENTITY(1,1) PRIMARY KEY,
    SerieNumero       VARCHAR(20)   NOT NULL UNIQUE, -- Formato B001-000412 o F001-000105
    TipoComprobante   VARCHAR(15)   NOT NULL CHECK (TipoComprobante IN ('BOLETA', 'FACTURA')),
    IdPaciente        INT           NOT NULL,
    IdHospitalizacion INT           NULL,
    IdPersonal        INT           NOT NULL,
    FechaEmision      DATETIME2     NOT NULL DEFAULT SYSDATETIME(),
    SubtotalCamas     DECIMAL(10,2) NOT NULL DEFAULT 0,
    SubtotalAtenciones DECIMAL(10,2) NOT NULL DEFAULT 0,
    SubtotalFarmacia  DECIMAL(10,2) NOT NULL DEFAULT 0,
    TotalFacturado    DECIMAL(10,2) NOT NULL CHECK (TotalFacturado >= 0),
    EstadoComprobante VARCHAR(20)   NOT NULL DEFAULT 'EMITIDO'
                      CHECK (EstadoComprobante IN ('EMITIDO', 'ANULADO_NC')),
    CONSTRAINT CHK_FormatoSerieNumero CHECK (SerieNumero LIKE '[BF][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]'),
    CONSTRAINT FK_Fact_Paciente FOREIGN KEY (IdPaciente) REFERENCES Admision.Paciente(IdPaciente),
    CONSTRAINT FK_Fact_Hosp     FOREIGN KEY (IdHospitalizacion) REFERENCES Admision.Hospitalizacion(IdHospitalizacion),
    CONSTRAINT FK_Fact_Personal FOREIGN KEY (IdPersonal) REFERENCES Seguridad.PersonalSalud(IdPersonal)
);
GO

CREATE TABLE Admision.Pago (
    IdPago            INT IDENTITY(1,1) PRIMARY KEY,
    IdFactura         INT           NOT NULL,
    MetodoPago        VARCHAR(30)   NOT NULL CHECK (MetodoPago IN ('EFECTIVO', 'TARJETA_CREDITO', 'TARJETA_DEBITO', 'TRANSFERENCIA')),
    MontoPagado       DECIMAL(10,2) NOT NULL CHECK (MontoPagado > 0),
    FechaPago         DATETIME2     NOT NULL DEFAULT SYSDATETIME(),
    ReferenciaOperacion VARCHAR(50) NULL,
    CONSTRAINT FK_Pago_Factura FOREIGN KEY (IdFactura) REFERENCES Admision.FacturaHospitalaria(IdFactura)
);
GO

-- -----------------------------------------------------------------------------------------
-- 3. ESQUEMA CLINICA: Atenciones médicas, diagnósticos CIE-10, recetas y farmacia
-- -----------------------------------------------------------------------------------------
CREATE TABLE Clinica.DiagnosticoCIE10 (
    CodigoCIE10       VARCHAR(10)  PRIMARY KEY,
    Descripcion       VARCHAR(200) NOT NULL,
    Categoria         VARCHAR(80)  NOT NULL
);
GO

CREATE TABLE Clinica.AtencionClinica (
    IdAtencion        INT IDENTITY(1,1) PRIMARY KEY,
    IdPaciente        INT           NOT NULL,
    IdHospitalizacion INT           NULL,
    IdMedico          INT           NOT NULL,
    CodigoCIE10       VARCHAR(10)   NOT NULL,
    Diagnostico       VARCHAR(150)  NOT NULL,
    CostoConsulta     DECIMAL(10,2) NOT NULL DEFAULT 80.00,
    FechaAtencion     DATETIME2     NOT NULL DEFAULT SYSDATETIME(),
    EstadoAtencion    VARCHAR(20)   NOT NULL DEFAULT 'ACTIVA'
                      CHECK (EstadoAtencion IN ('ACTIVA', 'CERRADA', 'ANULADA')),
    CONSTRAINT FK_Atencion_Paciente FOREIGN KEY (IdPaciente)        REFERENCES Admision.Paciente(IdPaciente),
    CONSTRAINT FK_Atencion_Hosp     FOREIGN KEY (IdHospitalizacion) REFERENCES Admision.Hospitalizacion(IdHospitalizacion),
    CONSTRAINT FK_Atencion_Medico   FOREIGN KEY (IdMedico)          REFERENCES Seguridad.PersonalSalud(IdPersonal),
    CONSTRAINT FK_Atencion_CIE10    FOREIGN KEY (CodigoCIE10)       REFERENCES Clinica.DiagnosticoCIE10(CodigoCIE10)
);
GO

CREATE TABLE Clinica.RecetaMedica (
    IdReceta          INT IDENTITY(1,1) PRIMARY KEY,
    IdAtencion        INT          NOT NULL UNIQUE,
    FechaPrescripcion DATETIME2    NOT NULL DEFAULT SYSDATETIME(),
    Observaciones     VARCHAR(250) NULL,
    EstadoReceta      VARCHAR(20)  NOT NULL DEFAULT 'PENDIENTE'
                      CHECK (EstadoReceta IN ('PENDIENTE', 'DESPACHADA', 'ANULADA')),
    CONSTRAINT FK_Receta_Atencion FOREIGN KEY (IdAtencion) REFERENCES Clinica.AtencionClinica(IdAtencion)
);
GO

CREATE TABLE Clinica.Medicamento (
    IdMedicamento     INT IDENTITY(1,1) PRIMARY KEY,
    CodigoSKU         VARCHAR(20)   NOT NULL UNIQUE,
    NombreGenerico    VARCHAR(100)  NOT NULL,
    UnidadMedida      VARCHAR(25)   NOT NULL DEFAULT 'UNIDAD',
    PrecioCosto       DECIMAL(10,2) NOT NULL CHECK (PrecioCosto >= 0), -- Denegado a rol_medico
    PrecioVenta       DECIMAL(10,2) NOT NULL CHECK (PrecioVenta > 0),
    StockActual       DECIMAL(10,3) NOT NULL CHECK (StockActual >= 0), -- RN-03: Nunca negativo, precisión fraccionada
    EsControlado      BIT           NOT NULL DEFAULT 0                 -- RN-04: Exige CMP válido del prescriptor
);
GO

CREATE TABLE Clinica.DetalleReceta (
    IdDetalleReceta   INT IDENTITY(1,1) PRIMARY KEY,
    IdAtencion        INT           NOT NULL,
    IdMedicamento     INT           NOT NULL,
    Cantidad          DECIMAL(10,3) NOT NULL CHECK (Cantidad > 0),
    PrecioUnitario    DECIMAL(10,2) NOT NULL CHECK (PrecioUnitario >= 0), -- Desnormalización controlada (precio histórico)
    DosisIndicada     VARCHAR(100)  NOT NULL,
    EstadoDespacho    VARCHAR(20)   NOT NULL DEFAULT 'PENDIENTE'
                      CHECK (EstadoDespacho IN ('PENDIENTE', 'DESPACHADO', 'CANCELADO')),
    CONSTRAINT FK_DetRec_Atencion    FOREIGN KEY (IdAtencion)    REFERENCES Clinica.AtencionClinica(IdAtencion),
    CONSTRAINT FK_DetRec_Medicamento FOREIGN KEY (IdMedicamento) REFERENCES Clinica.Medicamento(IdMedicamento)
);
GO

CREATE TABLE Clinica.MovimientoFarmacia (
    IdMovimiento      INT IDENTITY(1,1) PRIMARY KEY,
    IdMedicamento     INT           NOT NULL,
    IdAtencion        INT           NULL,
    IdPersonal        INT           NOT NULL,
    TipoMovimiento    VARCHAR(15)   NOT NULL CHECK (TipoMovimiento IN ('ENTRADA', 'SALIDA', 'AJUSTE')),
    Cantidad          DECIMAL(10,3) NOT NULL CHECK (Cantidad > 0),
    StockAnterior     DECIMAL(10,3) NOT NULL,
    StockNuevo        DECIMAL(10,3) NOT NULL,
    FechaMovimiento   DATETIME2     NOT NULL DEFAULT SYSDATETIME(),
    Observacion       VARCHAR(200)  NULL,
    CONSTRAINT FK_MovFarm_Med      FOREIGN KEY (IdMedicamento) REFERENCES Clinica.Medicamento(IdMedicamento),
    CONSTRAINT FK_MovFarm_Atencion FOREIGN KEY (IdAtencion)    REFERENCES Clinica.AtencionClinica(IdAtencion),
    CONSTRAINT FK_MovFarm_Personal FOREIGN KEY (IdPersonal)    REFERENCES Seguridad.PersonalSalud(IdPersonal)
);
GO

-- Claves foráneas de auditoría cruzada
ALTER TABLE Seguridad.HistorialClinicoLog
ADD CONSTRAINT FK_Log_Atencion FOREIGN KEY (IdAtencion) REFERENCES Clinica.AtencionClinica(IdAtencion);
GO
ALTER TABLE Seguridad.BitacoraCamas
ADD CONSTRAINT FK_BitCama_Cama FOREIGN KEY (IdCama) REFERENCES Admision.Cama(IdCama);
GO

/* =========================================================================================
   VISTAS SEGURAS PARA CONSULTA CONTROLADA POR ROLES
========================================================================================= */
CREATE OR ALTER VIEW Admision.vw_DisponibilidadCamas
AS
SELECT
    IdCama,
    CodigoCama,
    AreaHospitalaria,
    TarifaDiaria,
    EstadoCama
FROM Admision.Cama;
GO

CREATE OR ALTER VIEW Clinica.vw_Vademecum
AS
SELECT
    IdMedicamento,
    CodigoSKU,
    NombreGenerico,
    UnidadMedida,
    PrecioVenta,
    StockActual,
    EsControlado
FROM Clinica.Medicamento;
GO

/* =========================================================================================
   FASE 2: ESTRATEGIA DE AUDITORÍA E INMUTABILIDAD (TRIGGERS AFTER / INSTEAD OF)
========================================================================================= */

-- 1. RN-08: Inmutabilidad de Clinica.AtencionClinica (No se permite DELETE físico)
CREATE OR ALTER TRIGGER Clinica.trg_Atencion_NoDelete
ON Clinica.AtencionClinica
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;
    THROW 50081, 'RN-08 VIOLACIÓN DE INMUTABILIDAD: La historia clínica es un documento médico-legal y no puede eliminarse.', 1;
END;
GO

-- 2. RN-09: Auditoría JSON ante cambios en diagnóstico o estado en Clinica.AtencionClinica
CREATE OR ALTER TRIGGER Clinica.trg_Atencion_Auditoria
ON Clinica.AtencionClinica
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO Seguridad.HistorialClinicoLog (IdAtencion, Accion, UsuarioSQL, HostEquipo, FechaEvento, ValoresAnteriores, ValoresNuevos)
    SELECT
        i.IdAtencion,
        'ENMIENDA_CLINICA',
        ORIGINAL_LOGIN(),
        HOST_NAME(),
        SYSDATETIME(),
        (SELECT d.CodigoCIE10, d.Diagnostico, d.EstadoAtencion FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
        (SELECT i.CodigoCIE10, i.Diagnostico, i.EstadoAtencion FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
    FROM inserted i
    INNER JOIN deleted d ON i.IdAtencion = d.IdAtencion
    WHERE i.CodigoCIE10 <> d.CodigoCIE10
       OR i.Diagnostico <> d.Diagnostico
       OR i.EstadoAtencion <> d.EstadoAtencion;
END;
GO

-- 3. RN-08: Inmutabilidad estricta del Kardex (Solo INSERT permitido en Clinica.MovimientoFarmacia)
CREATE OR ALTER TRIGGER Clinica.trg_KardexFarmacia_SoloInsert
ON Clinica.MovimientoFarmacia
INSTEAD OF UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    THROW 50082, 'RN-08 VIOLACIÓN DE INMUTABILIDAD: El Kardex de farmacia es inmutable (solo inserción). Registre un movimiento de AJUSTE.', 1;
END;
GO

-- 4. Auditoría de despacho de medicamentos controlados en Seguridad.BitacoraFarmacia
CREATE OR ALTER TRIGGER Clinica.trg_MovimientoFarmacia_Auditoria
ON Clinica.MovimientoFarmacia
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO Seguridad.BitacoraFarmacia (IdMovimiento, IdAtencion, IdMedicamento, DetalleEvento, UsuarioSQL, HostEquipo, FechaEvento, DatosJSON)
    SELECT
        i.IdMovimiento,
        i.IdAtencion,
        i.IdMedicamento,
        CASE WHEN m.EsControlado = 1
             THEN 'DESPACHO DE MEDICAMENTO CONTROLADO: ' + m.NombreGenerico
             ELSE 'MOVIMIENTO KARDEX (' + i.TipoMovimiento + '): ' + m.NombreGenerico
        END,
        ORIGINAL_LOGIN(),
        HOST_NAME(),
        SYSDATETIME(),
        (SELECT i.TipoMovimiento, m.CodigoSKU, m.EsControlado, i.Cantidad, i.StockAnterior, i.StockNuevo FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
    FROM inserted i
    INNER JOIN Clinica.Medicamento m ON m.IdMedicamento = i.IdMedicamento;
END;
GO

-- 5. RN-09: Rastreo estricto de disponibilidad y tarifa en Admision.Cama
CREATE OR ALTER TRIGGER Admision.trg_Cama_EstadoTarifa
ON Admision.Cama
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO Seguridad.BitacoraCamas (IdCama, CodigoCama, Accion, UsuarioSQL, HostEquipo, FechaEvento, ValoresAnteriores, ValoresNuevos)
    SELECT
        i.IdCama,
        i.CodigoCama,
        'CAMBIO_ESTADO_O_TARIFA',
        ORIGINAL_LOGIN(),
        HOST_NAME(),
        SYSDATETIME(),
        (SELECT d.EstadoCama, d.TarifaDiaria FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
        (SELECT i.EstadoCama, i.TarifaDiaria FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
    FROM inserted i
    INNER JOIN deleted d ON i.IdCama = d.IdCama
    WHERE i.EstadoCama <> d.EstadoCama OR i.TarifaDiaria <> d.TarifaDiaria;
END;
GO

-- 6. RN-08: Inmutabilidad de comprobantes tributarios (Admision.FacturaHospitalaria y Admision.Pago)
CREATE OR ALTER TRIGGER Admision.trg_Factura_Bloqueo
ON Admision.FacturaHospitalaria
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;
    THROW 50083, 'RN-08 VIOLACIÓN DE INMUTABILIDAD: Los comprobantes hospitalarios emitidos no pueden eliminarse.', 1;
END;
GO

CREATE OR ALTER TRIGGER Admision.trg_Pago_Bloqueo
ON Admision.Pago
INSTEAD OF UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    THROW 50084, 'RN-08 VIOLACIÓN DE INMUTABILIDAD: Los registros de pago son inmutables.', 1;
END;
GO

-- Auditoría financiera al emitir factura
CREATE OR ALTER TRIGGER Admision.trg_Factura_Auditoria
ON Admision.FacturaHospitalaria
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO Seguridad.BitacoraFacturacion (IdFactura, SerieNumero, Accion, MontoTotal, UsuarioSQL, HostEquipo, FechaEvento, DatosJSON)
    SELECT
        i.IdFactura,
        i.SerieNumero,
        'EMISION_COMPROBANTE',
        i.TotalFacturado,
        ORIGINAL_LOGIN(),
        HOST_NAME(),
        SYSDATETIME(),
        (SELECT i.TipoComprobante, i.SerieNumero, i.IdPaciente, i.IdHospitalizacion, i.SubtotalCamas, i.SubtotalAtenciones, i.SubtotalFarmacia, i.TotalFacturado FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
    FROM inserted i;
END;
GO

-- 7. RN-08: Inmutabilidad absoluta de las tablas de bitácora en Seguridad
CREATE OR ALTER TRIGGER Seguridad.trg_BitacoraClinica_Bloqueo
ON Seguridad.HistorialClinicoLog
INSTEAD OF UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    THROW 50085, 'RN-08 VIOLACIÓN DE INMUTABILIDAD: Las bitácoras de seguridad son evidencia inalterable.', 1;
END;
GO

CREATE OR ALTER TRIGGER Seguridad.trg_BitacoraCamas_Bloqueo
ON Seguridad.BitacoraCamas
INSTEAD OF UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    THROW 50086, 'RN-08 VIOLACIÓN DE INMUTABILIDAD: La bitácora de camas es inalterable.', 1;
END;
GO

CREATE OR ALTER TRIGGER Seguridad.trg_BitacoraFarmacia_Bloqueo
ON Seguridad.BitacoraFarmacia
INSTEAD OF UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    THROW 50087, 'RN-08 VIOLACIÓN DE INMUTABILIDAD: La bitácora de farmacia es inalterable.', 1;
END;
GO

CREATE OR ALTER TRIGGER Seguridad.trg_BitacoraFacturacion_Bloqueo
ON Seguridad.BitacoraFacturacion
INSTEAD OF UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    THROW 50088, 'RN-08 VIOLACIÓN DE INMUTABILIDAD: La bitácora de facturación es inalterable.', 1;
END;
GO

/* =========================================================================================
   FASE 2: PROCEDIMIENTOS ALMACENADOS TRANSACCIONALES (OPERACIONES ACID)
========================================================================================= */

-- -----------------------------------------------------------------------------------------
-- OPERACIÓN 1: Asignación de cama hospitalaria (Admision.usp_AsignarCama)
-- -----------------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE Admision.usp_AsignarCama
    @IdPaciente         INT,
    @IdCama             INT,
    @IdPersonalIngreso  INT,
    @IdMedicoGuardia    INT,
    @DiagnosticoIngreso VARCHAR(150)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Validar existencia de paciente
        IF NOT EXISTS (SELECT 1 FROM Admision.Paciente WHERE IdPaciente = @IdPaciente)
            THROW 50003, 'El paciente indicado no existe en el padrón hospitalario.', 1;

        -- Validar médico de guardia activo
        IF NOT EXISTS (
            SELECT 1 FROM Seguridad.PersonalSalud
            WHERE IdPersonal = @IdMedicoGuardia AND RolSistema = 'MEDICO' AND Activo = 1
        )
            THROW 50004, 'El médico de guardia asignado no existe o se encuentra inactivo (Activo = 0).', 1;

        -- RN-01: Bloqueo pesimista sobre la cama para evitar doble asignación concurrente
        IF NOT EXISTS (
            SELECT 1 FROM Admision.Cama WITH (UPDLOCK, ROWLOCK)
            WHERE IdCama = @IdCama AND EstadoCama = 'DISPONIBLE'
        )
            THROW 50001, 'RN-01: La cama seleccionada no se encuentra DISPONIBLE.', 1;

        -- RN-02: Verificar que el paciente no tenga internamiento activo
        IF EXISTS (
            SELECT 1 FROM Admision.Hospitalizacion
            WHERE IdPaciente = @IdPaciente AND EstadoIngreso = 'ACTIVO'
        )
            THROW 50002, 'RN-02: El paciente ya posee una hospitalización ACTIVA.', 1;

        -- 1. Actualizar estado de cama (dispara trg_Cama_EstadoTarifa -> Seguridad.BitacoraCamas)
        UPDATE Admision.Cama
        SET EstadoCama = 'OCUPADA'
        WHERE IdCama = @IdCama;

        -- 2. Registrar hospitalización
        INSERT INTO Admision.Hospitalizacion (IdPaciente, IdCama, IdPersonalIngreso, FechaIngreso, EstadoIngreso)
        VALUES (@IdPaciente, @IdCama, @IdPersonalIngreso, SYSDATETIME(), 'ACTIVO');

        DECLARE @IdHosp INT = SCOPE_IDENTITY();

        -- 3. Registrar nota inicial de atención médica en esquema Clinica
        INSERT INTO Clinica.AtencionClinica (IdPaciente, IdHospitalizacion, IdMedico, CodigoCIE10, Diagnostico, CostoConsulta, FechaAtencion, EstadoAtencion)
        VALUES (@IdPaciente, @IdHosp, @IdMedicoGuardia, 'Z00.0', @DiagnosticoIngreso, 120.00, SYSDATETIME(), 'ACTIVA');

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- Habilitar cama luego de mantenimiento/limpieza
CREATE OR ALTER PROCEDURE Admision.usp_LiberarCamaLimpieza
    @IdCama INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (
            SELECT 1 FROM Admision.Cama WITH (UPDLOCK, ROWLOCK)
            WHERE IdCama = @IdCama AND EstadoCama = 'MANTENIMIENTO_LIMPIEZA'
        )
            THROW 50005, 'La cama no está en estado MANTENIMIENTO_LIMPIEZA.', 1;

        UPDATE Admision.Cama
        SET EstadoCama = 'DISPONIBLE'
        WHERE IdCama = @IdCama;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- -----------------------------------------------------------------------------------------
-- OPERACIÓN COMPLEMENTARIA: Registro de Atención Clínica y Prescripción
-- -----------------------------------------------------------------------------------------
CREATE TYPE Clinica.TipoDetalleReceta AS TABLE (
    IdMedicamento INT,
    Cantidad      DECIMAL(10,3),
    DosisIndicada VARCHAR(100)
);
GO

CREATE OR ALTER PROCEDURE Clinica.usp_RegistrarAtencion
    @IdPaciente        INT,
    @IdHospitalizacion INT = NULL,
    @IdMedico          INT,
    @CodigoCIE10       VARCHAR(10),
    @Diagnostico       VARCHAR(150),
    @Observaciones     VARCHAR(250) = NULL,
    @ItemsReceta       Clinica.TipoDetalleReceta READONLY
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM Seguridad.PersonalSalud WHERE IdPersonal = @IdMedico AND Activo = 1)
            THROW 50010, 'El médico prescriptor no está activo en el sistema.', 1;

        INSERT INTO Clinica.AtencionClinica (IdPaciente, IdHospitalizacion, IdMedico, CodigoCIE10, Diagnostico, FechaAtencion, EstadoAtencion)
        VALUES (@IdPaciente, @IdHospitalizacion, @IdMedico, @CodigoCIE10, @Diagnostico, SYSDATETIME(), 'ACTIVA');

        DECLARE @IdAtencion INT = SCOPE_IDENTITY();

        IF EXISTS (SELECT 1 FROM @ItemsReceta)
        BEGIN
            INSERT INTO Clinica.RecetaMedica (IdAtencion, FechaPrescripcion, Observaciones, EstadoReceta)
            VALUES (@IdAtencion, SYSDATETIME(), @Observaciones, 'PENDIENTE');

            INSERT INTO Clinica.DetalleReceta (IdAtencion, IdMedicamento, Cantidad, PrecioUnitario, DosisIndicada, EstadoDespacho)
            SELECT
                @IdAtencion,
                ir.IdMedicamento,
                ir.Cantidad,
                m.PrecioVenta,
                ir.DosisIndicada,
                'PENDIENTE'
            FROM @ItemsReceta ir
            INNER JOIN Clinica.Medicamento m ON m.IdMedicamento = ir.IdMedicamento;
        END

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- -----------------------------------------------------------------------------------------
-- OPERACIÓN 2: Despacho de receta médica en farmacia (Clinica.usp_DespacharReceta)
-- -----------------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE Clinica.usp_DespacharReceta
    @IdAtencion          INT,
    @IdPersonalFarmacia  INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Verificar que la atención exista y no esté anulada
        DECLARE @IdMedicoPrescriptor INT, @EstadoAtencion VARCHAR(20);
        SELECT @IdMedicoPrescriptor = IdMedico, @EstadoAtencion = EstadoAtencion
        FROM Clinica.AtencionClinica
        WHERE IdAtencion = @IdAtencion;

        IF @IdMedicoPrescriptor IS NULL
            THROW 50020, 'La atención clínica especificada no existe.', 1;

        IF @EstadoAtencion = 'ANULADA'
            THROW 50021, 'No se puede despachar una receta de una atención ANULADA.', 1;

        -- Verificar que existan ítems pendientes de despacho
        IF NOT EXISTS (
            SELECT 1 FROM Clinica.DetalleReceta
            WHERE IdAtencion = @IdAtencion AND EstadoDespacho = 'PENDIENTE'
        )
            THROW 50022, 'La receta ya fue despachada previamente o no contiene ítems pendientes.', 1;

        -- RN-04: Si algún medicamento es EsControlado = 1, exigir ColegiaturaCMP válida del médico
        IF EXISTS (
            SELECT 1
            FROM Clinica.DetalleReceta dr
            INNER JOIN Clinica.Medicamento m ON m.IdMedicamento = dr.IdMedicamento
            WHERE dr.IdAtencion = @IdAtencion
              AND dr.EstadoDespacho = 'PENDIENTE'
              AND m.EsControlado = 1
        )
        BEGIN
            DECLARE @CMP VARCHAR(20);
            SELECT @CMP = ColegiaturaCMP
            FROM Seguridad.PersonalSalud
            WHERE IdPersonal = @IdMedicoPrescriptor AND Activo = 1;

            IF @CMP IS NULL OR LEN(LTRIM(RTRIM(@CMP))) < 4
                THROW 50023, 'RN-04: Medicamento CONTROLADO requiere colegiatura CMP válida y activa del médico prescriptor.', 1;
        END

        -- RN-03: Bloqueo pesimista sobre los medicamentos involucrados y validación de stock
        IF EXISTS (
            SELECT 1
            FROM Clinica.DetalleReceta dr
            INNER JOIN Clinica.Medicamento m WITH (UPDLOCK, ROWLOCK)
                ON m.IdMedicamento = dr.IdMedicamento
            WHERE dr.IdAtencion = @IdAtencion
              AND dr.EstadoDespacho = 'PENDIENTE'
              AND m.StockActual < dr.Cantidad
        )
            THROW 50024, 'RN-03: StockActual insuficiente en farmacia para uno o más medicamentos de la receta.', 1;

        -- Registrar movimientos de SALIDA en Kardex (dispara auditoría en Seguridad.BitacoraFarmacia)
        INSERT INTO Clinica.MovimientoFarmacia (
            IdMedicamento, IdAtencion, IdPersonal, TipoMovimiento, Cantidad, StockAnterior, StockNuevo, FechaMovimiento, Observacion
        )
        SELECT
            dr.IdMedicamento,
            @IdAtencion,
            @IdPersonalFarmacia,
            'SALIDA',
            dr.Cantidad,
            m.StockActual,
            m.StockActual - dr.Cantidad,
            SYSDATETIME(),
            'Despacho de receta médica Atención #' + CAST(@IdAtencion AS VARCHAR(10))
        FROM Clinica.DetalleReceta dr
        INNER JOIN Clinica.Medicamento m ON m.IdMedicamento = dr.IdMedicamento
        WHERE dr.IdAtencion = @IdAtencion AND dr.EstadoDespacho = 'PENDIENTE';

        -- Descontar stock en Clinica.Medicamento
        UPDATE m
        SET m.StockActual = m.StockActual - dr.Cantidad
        FROM Clinica.Medicamento m
        INNER JOIN Clinica.DetalleReceta dr ON dr.IdMedicamento = m.IdMedicamento
        WHERE dr.IdAtencion = @IdAtencion AND dr.EstadoDespacho = 'PENDIENTE';

        -- Actualizar estado de despacho en DetalleReceta y cabecera RecetaMedica (RN-05: queda listo para liquidación)
        UPDATE Clinica.DetalleReceta
        SET EstadoDespacho = 'DESPACHADO'
        WHERE IdAtencion = @IdAtencion AND EstadoDespacho = 'PENDIENTE';

        UPDATE Clinica.RecetaMedica
        SET EstadoReceta = 'DESPACHADA'
        WHERE IdAtencion = @IdAtencion;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- Ingreso de stock a farmacia (Kardex)
CREATE OR ALTER PROCEDURE Clinica.usp_IngresarMedicamento
    @IdMedicamento INT,
    @IdPersonal    INT,
    @Cantidad      DECIMAL(10,3),
    @Observacion   VARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Cantidad <= 0
            THROW 50025, 'La cantidad de ingreso debe ser mayor a cero.', 1;

        DECLARE @StockActual DECIMAL(10,3);
        SELECT @StockActual = StockActual
        FROM Clinica.Medicamento WITH (UPDLOCK, ROWLOCK)
        WHERE IdMedicamento = @IdMedicamento;

        IF @StockActual IS NULL
            THROW 50026, 'El medicamento especificado no existe.', 1;

        INSERT INTO Clinica.MovimientoFarmacia (
            IdMedicamento, IdAtencion, IdPersonal, TipoMovimiento, Cantidad, StockAnterior, StockNuevo, FechaMovimiento, Observacion
        )
        VALUES (
            @IdMedicamento, NULL, @IdPersonal, 'ENTRADA', @Cantidad, @StockActual, @StockActual + @Cantidad, SYSDATETIME(), @Observacion
        );

        UPDATE Clinica.Medicamento
        SET StockActual = StockActual + @Cantidad
        WHERE IdMedicamento = @IdMedicamento;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- -----------------------------------------------------------------------------------------
-- OPERACIÓN 3: Alta médica y facturación hospitalaria (Admision.usp_ProcesarAltaFacturacion)
-- -----------------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE Admision.usp_ProcesarAltaFacturacion
    @IdHospitalizacion  INT,
    @IdPersonalCaja     INT,
    @TipoComprobante    VARCHAR(15), -- 'BOLETA' o 'FACTURA'
    @SerieNumero        VARCHAR(20), -- Ej: 'B001-000412' o 'F001-000105'
    @MetodoPago         VARCHAR(30),
    @MontoPagado        DECIMAL(10,2),
    @ReferenciaPago     VARCHAR(50) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @IdPaciente INT, @IdCama INT, @FechaIngreso DATETIME2, @EstadoIngreso VARCHAR(20), @TarifaDiaria DECIMAL(10,2);

        SELECT
            @IdPaciente = h.IdPaciente,
            @IdCama = h.IdCama,
            @FechaIngreso = h.FechaIngreso,
            @EstadoIngreso = h.EstadoIngreso,
            @TarifaDiaria = c.TarifaDiaria
        FROM Admision.Hospitalizacion h WITH (UPDLOCK, ROWLOCK)
        INNER JOIN Admision.Cama c ON c.IdCama = h.IdCama
        WHERE h.IdHospitalizacion = @IdHospitalizacion;

        IF @IdPaciente IS NULL
            THROW 50030, 'La hospitalización especificada no existe.', 1;

        IF @EstadoIngreso <> 'ACTIVO'
            THROW 50031, 'La hospitalización ya fue cerrada o no se encuentra ACTIVA.', 1;

        -- Verificar que no existan recetas pendientes sin despachar
        IF EXISTS (
            SELECT 1
            FROM Clinica.AtencionClinica a
            INNER JOIN Clinica.DetalleReceta dr ON dr.IdAtencion = a.IdAtencion
            WHERE a.IdHospitalizacion = @IdHospitalizacion
              AND dr.EstadoDespacho = 'PENDIENTE'
        )
            THROW 50032, 'Existen recetas médicas pendientes de despacho en farmacia para esta hospitalización.', 1;

        -- Cálculo de liquidación total: Días de cama (mínimo 1 día) + Atenciones + Farmacia despachada (RN-05)
        DECLARE @DiasEstancia INT = CASE WHEN DATEDIFF(DAY, @FechaIngreso, SYSDATETIME()) < 1 THEN 1 ELSE DATEDIFF(DAY, @FechaIngreso, SYSDATETIME()) END;
        DECLARE @SubtotalCamas DECIMAL(10,2) = @DiasEstancia * @TarifaDiaria;

        DECLARE @SubtotalAtenciones DECIMAL(10,2) = ISNULL((
            SELECT SUM(CostoConsulta)
            FROM Clinica.AtencionClinica
            WHERE IdHospitalizacion = @IdHospitalizacion AND EstadoAtencion <> 'ANULADA'
        ), 0);

        DECLARE @SubtotalFarmacia DECIMAL(10,2) = ISNULL((
            SELECT SUM(dr.Cantidad * dr.PrecioUnitario)
            FROM Clinica.AtencionClinica a
            INNER JOIN Clinica.DetalleReceta dr ON dr.IdAtencion = a.IdAtencion
            WHERE a.IdHospitalizacion = @IdHospitalizacion AND dr.EstadoDespacho = 'DESPACHADO'
        ), 0);

        DECLARE @TotalLiquidado DECIMAL(10,2) = @SubtotalCamas + @SubtotalAtenciones + @SubtotalFarmacia;

        -- RN-06: El pago recibido debe cubrir el 100% del total facturado
        IF @MontoPagado <> @TotalLiquidado
            THROW 50033, 'RN-06: El monto pagado debe cubrir exactamente el 100% del total liquidado.', 1;

        -- 1. Actualizar Hospitalización a ALTA_MEDICA
        UPDATE Admision.Hospitalizacion
        SET FechaAlta = SYSDATETIME(),
            EstadoIngreso = 'ALTA_MEDICA'
        WHERE IdHospitalizacion = @IdHospitalizacion;

        -- 2. RN-07: Cambiar estado de la cama inmediatamente a MANTENIMIENTO_LIMPIEZA
        UPDATE Admision.Cama
        SET EstadoCama = 'MANTENIMIENTO_LIMPIEZA'
        WHERE IdCama = @IdCama;

        -- 3. Emitir FacturaHospitalaria (dispara trg_Factura_Auditoria -> Seguridad.BitacoraFacturacion)
        INSERT INTO Admision.FacturaHospitalaria (
            SerieNumero, TipoComprobante, IdPaciente, IdHospitalizacion, IdPersonal,
            FechaEmision, SubtotalCamas, SubtotalAtenciones, SubtotalFarmacia, TotalFacturado, EstadoComprobante
        )
        VALUES (
            @SerieNumero, @TipoComprobante, @IdPaciente, @IdHospitalizacion, @IdPersonalCaja,
            SYSDATETIME(), @SubtotalCamas, @SubtotalAtenciones, @SubtotalFarmacia, @TotalLiquidado, 'EMITIDO'
        );

        DECLARE @IdFactura INT = SCOPE_IDENTITY();

        -- 4. Registrar Pago
        INSERT INTO Admision.Pago (IdFactura, MetodoPago, MontoPagado, FechaPago, ReferenciaOperacion)
        VALUES (@IdFactura, @MetodoPago, @MontoPagado, SYSDATETIME(), @ReferenciaPago);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* =========================================================================================
   FASE 1: ROLES DE BASE DE DATOS Y PERMISOS CON DENY EXPLÍCITO
========================================================================================= */
CREATE ROLE rol_admision;
CREATE ROLE rol_medico;
CREATE ROLE rol_farmacia;
CREATE ROLE rol_auditor;
GO

-- 1. ROL ADMISION: Asigna camas y factura, nunca lee diagnósticos ni auditoría
GRANT EXECUTE ON Admision.usp_AsignarCama TO rol_admision;
GRANT EXECUTE ON Admision.usp_LiberarCamaLimpieza TO rol_admision;
GRANT EXECUTE ON Admision.usp_ProcesarAltaFacturacion TO rol_admision;
GRANT SELECT ON Admision.vw_DisponibilidadCamas TO rol_admision;
GRANT SELECT ON Admision.Paciente TO rol_admision;
GRANT SELECT ON Admision.Hospitalizacion TO rol_admision;
GRANT SELECT ON Admision.FacturaHospitalaria TO rol_admision;
GRANT SELECT ON Admision.Pago TO rol_admision;

DENY SELECT ON Clinica.AtencionClinica TO rol_admision;
DENY SELECT ON Clinica.DiagnosticoCIE10 TO rol_admision;
DENY SELECT ON Clinica.RecetaMedica TO rol_admision;
DENY SELECT ON Clinica.DetalleReceta TO rol_admision;
DENY UPDATE, DELETE ON Admision.FacturaHospitalaria TO rol_admision;
DENY UPDATE, DELETE ON Admision.Pago TO rol_admision;
DENY SELECT ON SCHEMA::Seguridad TO rol_admision;
GO

-- 2. ROL MEDICO: Registra atención clínica, sin acceso a pagos ni costos de compra de farmacia
GRANT EXECUTE ON Clinica.usp_RegistrarAtencion TO rol_medico;
GRANT SELECT ON Admision.Paciente TO rol_medico;
GRANT SELECT ON Admision.Hospitalizacion TO rol_medico;
GRANT SELECT ON Clinica.AtencionClinica TO rol_medico;
GRANT SELECT ON Clinica.DiagnosticoCIE10 TO rol_medico;
GRANT SELECT ON Clinica.RecetaMedica TO rol_medico;
GRANT SELECT ON Clinica.DetalleReceta TO rol_medico;
GRANT SELECT ON Clinica.vw_Vademecum TO rol_medico;

DENY SELECT ON Admision.FacturaHospitalaria TO rol_medico;
DENY SELECT ON Admision.Pago TO rol_medico;
DENY SELECT ON Clinica.Medicamento (PrecioCosto) TO rol_medico;
DENY DELETE ON Clinica.AtencionClinica TO rol_medico;
GO

-- 3. ROL FARMACIA: Despacha recetas e ingresa stock, sin ver dirección/teléfono de paciente ni pagos
GRANT EXECUTE ON Clinica.usp_DespacharReceta TO rol_farmacia;
GRANT EXECUTE ON Clinica.usp_IngresarMedicamento TO rol_farmacia;
GRANT SELECT ON SCHEMA::Clinica TO rol_farmacia;
GRANT SELECT (IdPaciente, NumeroDocumento, NombresApellidos, FechaNacimiento, GrupoSanguineo) ON Admision.Paciente TO rol_farmacia;

DENY SELECT (Direccion, Telefono) ON Admision.Paciente TO rol_farmacia;
DENY SELECT ON Admision.Pago TO rol_farmacia;
DENY SELECT ON Admision.FacturaHospitalaria TO rol_farmacia;
DENY DELETE ON Clinica.MovimientoFarmacia TO rol_farmacia;
GO

-- 4. ROL AUDITOR: Solo lectura en los tres esquemas (Admision, Clinica, Seguridad)
GRANT SELECT ON SCHEMA::Admision TO rol_auditor;
GRANT SELECT ON SCHEMA::Clinica TO rol_auditor;
GRANT SELECT ON SCHEMA::Seguridad TO rol_auditor;

DENY INSERT, UPDATE, DELETE ON SCHEMA::Admision TO rol_auditor;
DENY INSERT, UPDATE, DELETE ON SCHEMA::Clinica TO rol_auditor;
DENY INSERT, UPDATE, DELETE ON SCHEMA::Seguridad TO rol_auditor;
DENY EXECUTE ON SCHEMA::Admision TO rol_auditor;
DENY EXECUTE ON SCHEMA::Clinica TO rol_auditor;
GO

/* =========================================================================================
   DATOS INICIALES DE PRUEBA (SEED DATA)
========================================================================================= */
INSERT INTO Seguridad.PersonalSalud (DNI, ColegiaturaCMP, Nombres, EspecialidadCargo, RolSistema, LoginSQL, Activo) VALUES
('45128934', NULL,       'Laucata Mamani, Rinjar',       'Jefe de Admisión y Caja',    'ADMISION', 'usr_admision_rinjar', 1),
('46892310', 'CMP-54821','Lopez Albornoz, Jose Miguel',  'Medicina Interna / Guardia', 'MEDICO',   'usr_medico_jose',     1),
('47102938', 'CMP-61904','Ccahuana Quispe, Guido Ronaldo','Químico Farmacéutico Jefe', 'FARMACIA', 'usr_farmacia_guido',  1),
('41239876', 'CMP-38910','Dra. Mendoza Ríos, Valeria',   'Auditoría Médica y Control', 'AUDITOR',  'usr_auditor_valeria', 1),
('48912345', NULL,       'Dr. Salazar Vega, Héctor',     'Médico Residente (Sin CMP)', 'MEDICO',   'usr_medico_hector',   1),
('40981234', 'CMP-29102','Dr. Paredes Luna, Ernesto',    'Cirugía General (Inactivo)', 'MEDICO',   'usr_medico_ernesto',  0);
GO

INSERT INTO Admision.Paciente (NumeroDocumento, NombresApellidos, FechaNacimiento, GrupoSanguineo, Direccion, Telefono) VALUES
('72849102', 'Quispe Huamán, María Elena',   '1988-04-15', 'O+', 'Av. León Velarde 450, Puerto Maldonado', '982451209'),
('41928374', 'Rojas Sánchez, Carlos Alberto','1975-11-22', 'A+', 'Jr. Fitzcarrald 218, Tambopata',        '974128934'),
('76123984', 'Torres Vela, Lucía Fernanda',  '1996-08-03', 'B+', 'Av. Ernesto Rivero 890, Puerto Maldonado','951827364'),
('10293847', 'Chávez Díaz, Jorge Luis',      '1964-01-30', 'O-', 'Jr. Piura 112, Tambopata',               '984716253');
GO

INSERT INTO Admision.Cama (CodigoCama, AreaHospitalaria, TarifaDiaria, EstadoCama) VALUES
('MED-101', 'Medicina Interna',  250.00, 'DISPONIBLE'),
('MED-102', 'Medicina Interna',  250.00, 'OCUPADA'),
('CIR-201', 'Cirugía General',   380.00, 'DISPONIBLE'),
('UCI-301', 'Cuidados Intensivos',850.00,'MANTENIMIENTO_LIMPIEZA');
GO

INSERT INTO Clinica.DiagnosticoCIE10 (CodigoCIE10, Descripcion, Categoria) VALUES
('Z00.0', 'Examen médico general / Ingreso hospitalario', 'Factores de salud'),
('J18.9', 'Neumonía, no especificada',                    'Sistema respiratorio'),
('K35.8', 'Apendicitis aguda, otra y no especificada',    'Sistema digestivo'),
('I10',   'Hipertensión esencial (primaria)',             'Sistema circulatorio'),
('E11.9', 'Diabetes mellitus tipo 2 sin complicaciones',  'Endocrino y metabólico');
GO

INSERT INTO Clinica.Medicamento (CodigoSKU, NombreGenerico, UnidadMedida, PrecioCosto, PrecioVenta, StockActual, EsControlado) VALUES
('MED-PAR500', 'Paracetamol 500 mg Tableta',       'UNIDAD',    0.25,  1.50, 250.000, 0),
('MED-AMX250', 'Amoxicilina 250mg/5mL Suspensión', 'MILILITRO', 8.50, 18.00, 600.000, 0),
('MED-MOR010', 'Morfina Clorhidrato 10mg/mL Amp',  'AMPOLLA',  14.00, 35.00,  25.000, 1),
('MED-DIA005', 'Diazepam 5 mg Tableta Controlada', 'UNIDAD',    1.20,  4.50,  40.000, 1),
('MED-INS100', 'Insulina Glargina 100 UI/mL',      'MILILITRO',42.00, 75.00,  15.500, 0);
GO

-- Hospitalización inicial activa en cama MED-102 para demostración
INSERT INTO Admision.Hospitalizacion (IdPaciente, IdCama, IdPersonalIngreso, FechaIngreso, EstadoIngreso)
VALUES (2, 2, 1, DATEADD(DAY, -2, SYSDATETIME()), 'ACTIVO');

INSERT INTO Clinica.AtencionClinica (IdPaciente, IdHospitalizacion, IdMedico, CodigoCIE10, Diagnostico, CostoConsulta, FechaAtencion, EstadoAtencion)
VALUES (2, 1, 2, 'J18.9', 'Neumonía adquirida en la comunidad - Control hospitalario', 120.00, DATEADD(DAY, -2, SYSDATETIME()), 'ACTIVA');

INSERT INTO Clinica.RecetaMedica (IdAtencion, FechaPrescripcion, Observaciones, EstadoReceta)
VALUES (1, DATEADD(DAY, -2, SYSDATETIME()), 'Administrar vía oral cada 8 horas', 'PENDIENTE');

INSERT INTO Clinica.DetalleReceta (IdAtencion, IdMedicamento, Cantidad, PrecioUnitario, DosisIndicada, EstadoDespacho)
VALUES
(1, 1, 6.000,   1.50, '1 tableta cada 8h por 2 días', 'PENDIENTE'),
(1, 2, 120.000, 18.00,'10 mL cada 8h', 'PENDIENTE');
GO

/* =========================================================================================
   CONSULTAS ANALÍTICAS AVANZADAS (CTEs Y FUNCIONES DE VENTANA - FASE 3)
========================================================================================= */

-- 1. Top 5 diagnósticos CIE-10 más frecuentes por especialidad médica
SELECT
    ps.EspecialidadCargo,
    a.CodigoCIE10,
    d.Descripcion,
    COUNT(*) AS TotalAtenciones,
    RANK() OVER (PARTITION BY ps.EspecialidadCargo ORDER BY COUNT(*) DESC) AS RankingEspecialidad
FROM Clinica.AtencionClinica a
INNER JOIN Seguridad.PersonalSalud ps ON ps.IdPersonal = a.IdMedico
INNER JOIN Clinica.DiagnosticoCIE10 d ON d.CodigoCIE10 = a.CodigoCIE10
GROUP BY ps.EspecialidadCargo, a.CodigoCIE10, d.Descripcion;
GO

-- 2. Gasto acumulado en medicamentos por paciente durante su internamiento
WITH ConsumoPorPaciente AS (
    SELECT
        h.IdHospitalizacion,
        p.NombresApellidos AS Paciente,
        c.AreaHospitalaria,
        SUM(dr.Cantidad * dr.PrecioUnitario) AS TotalFarmacia
    FROM Admision.Hospitalizacion h
    INNER JOIN Admision.Paciente p ON p.IdPaciente = h.IdPaciente
    INNER JOIN Admision.Cama c ON c.IdCama = h.IdCama
    INNER JOIN Clinica.AtencionClinica a ON a.IdHospitalizacion = h.IdHospitalizacion
    INNER JOIN Clinica.DetalleReceta dr ON dr.IdAtencion = a.IdAtencion
    WHERE dr.EstadoDespacho = 'DESPACHADO'
    GROUP BY h.IdHospitalizacion, p.NombresApellidos, c.AreaHospitalaria
)
SELECT
    AreaHospitalaria,
    Paciente,
    TotalFarmacia,
    RANK() OVER (PARTITION BY AreaHospitalaria ORDER BY TotalFarmacia DESC) AS RankingGastoArea
FROM ConsumoPorPaciente;
GO

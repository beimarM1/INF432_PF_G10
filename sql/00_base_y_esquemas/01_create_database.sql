/*
  INF432 PF — Prophet & Co — Base de datos y esquemas de control / capas
*/
IF DB_ID(N'RetailAndes_DW') IS NOT NULL
BEGIN
    ALTER DATABASE RetailAndes_DW SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE RetailAndes_DW;
END;
GO

CREATE DATABASE RetailAndes_DW;
GO

USE RetailAndes_DW;
GO
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

CREATE SCHEMA bronze AUTHORIZATION dbo;
GO
CREATE SCHEMA silver AUTHORIZATION dbo;
GO
CREATE SCHEMA gold AUTHORIZATION dbo;
GO
CREATE SCHEMA control AUTHORIZATION dbo;
GO

CREATE TABLE control.CargaETL (
    CargaID           INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    Capa              VARCHAR(20) NOT NULL,
    Procedimiento     SYSNAME NOT NULL,
    InicioUTC         DATETIME2(0) NOT NULL DEFAULT SYSUTCDATETIME(),
    FinUTC            DATETIME2(0) NULL,
    FilasLeidas       BIGINT NULL,
    FilasInsertadas   BIGINT NULL,
    FilasActualizadas BIGINT NULL,
    FilasRechazadas   BIGINT NULL,
    Estado            VARCHAR(20) NOT NULL DEFAULT 'EN_CURSO',
    MensajeError      NVARCHAR(4000) NULL
);

CREATE TABLE control.CifrasControlTabla (
    ControlID          INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    CargaID            INT NOT NULL REFERENCES control.CargaETL(CargaID),
    Capa               VARCHAR(20) NOT NULL,
    TablaOrigen        SYSNAME NOT NULL,
    TablaDestino       SYSNAME NOT NULL,
    FilasLeidas        BIGINT NOT NULL,
    FilasCargadas      BIGINT NOT NULL,
    FilasRechazadas    BIGINT NOT NULL DEFAULT 0,
    FilasDuplicadas    BIGINT NOT NULL DEFAULT 0,
    SumaControlOrigen  DECIMAL(20,4) NULL,
    SumaControlDestino DECIMAL(20,4) NULL,
    SumaApartada       DECIMAL(20,4) NULL,  -- monto de filas rechazadas + duplicados descartados (Plata)
    DiferenciaFilas    AS (FilasLeidas - FilasCargadas - FilasRechazadas - FilasDuplicadas) PERSISTED,
    DiferenciaSuma     AS (ISNULL(SumaControlOrigen, 0) - ISNULL(SumaControlDestino, 0) - ISNULL(SumaApartada, 0)) PERSISTED,
    RegistroUTC        DATETIME2(0) NOT NULL DEFAULT SYSUTCDATETIME()
);

CREATE TABLE control.RechazosPlata (
    RechazoID    INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    CargaID      INT NOT NULL REFERENCES control.CargaETL(CargaID),
    TablaOrigen  SYSNAME NOT NULL,
    Motivo       NVARCHAR(200) NOT NULL,
    Detalle      NVARCHAR(500) NULL,
    RegistroUTC  DATETIME2(0) NOT NULL DEFAULT SYSUTCDATETIME()
);

CREATE TABLE control.DiccionarioDatos (
    TablaCapaOro SYSNAME NOT NULL,
    Columna      SYSNAME NOT NULL,
    TipoDato     NVARCHAR(100) NOT NULL,
    Descripcion  NVARCHAR(500) NOT NULL,
    OrigenPlata  NVARCHAR(150) NULL,
    Regla        NVARCHAR(500) NULL,
    PRIMARY KEY (TablaCapaOro, Columna)
);
GO

PRINT 'Base RetailAndes_DW creada.';

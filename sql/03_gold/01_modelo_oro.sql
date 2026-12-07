SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO
USE RetailAndes_DW;
GO

CREATE TABLE gold.DimFecha (
    FechaKey           INT NOT NULL PRIMARY KEY,          -- yyyymmdd (-1 desconocido)
    Fecha              DATE NOT NULL UNIQUE,
    Anio               SMALLINT NOT NULL,
    Trimestre          TINYINT NOT NULL,
    Mes                TINYINT NOT NULL,
    NombreMes          VARCHAR(20) NOT NULL,
    DiaSemana          TINYINT NOT NULL,                  -- 1=Lunes .. 7=Domingo
    NombreDiaSemana    VARCHAR(20) NOT NULL,
    EsFinDeSemana      BIT NOT NULL,
    PrecioPetroleo     DECIMAL(10,2) NULL,
    EsFeriado          BIT NOT NULL DEFAULT 0,
    DescripcionFeriado NVARCHAR(200) NULL
);

CREATE TABLE gold.DimTipoTienda (
    TipoTiendaKey   INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    CodigoTipo      CHAR(1) NOT NULL UNIQUE,
    NombreTipo      NVARCHAR(100) NOT NULL,
    Descripcion     NVARCHAR(250) NULL
);

/* Copo de nieve geográfico: Estado <- Ciudad <- Tienda */
CREATE TABLE gold.DimEstado (
    EstadoKey       INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    NombreEstado    VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE gold.DimCiudad (
    CiudadKey       INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    NombreCiudad    VARCHAR(100) NOT NULL,
    EstadoKey       INT NOT NULL REFERENCES gold.DimEstado(EstadoKey),
    CONSTRAINT UQ_DimCiudad_NombreEstado UNIQUE (NombreCiudad, EstadoKey)
);

CREATE TABLE gold.DimTienda (
    TiendaKey       INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    StoreNbr        SMALLINT NOT NULL,
    CiudadKey       INT NOT NULL REFERENCES gold.DimCiudad(CiudadKey),
    TipoTiendaKey   INT NOT NULL REFERENCES gold.DimTipoTienda(TipoTiendaKey),
    TipoTienda      CHAR(1) NOT NULL,
    Cluster         SMALLINT NOT NULL,
    EsActual        BIT NOT NULL DEFAULT 1,
    FechaInicio     DATE NOT NULL,
    FechaFin        DATE NULL,
    CONSTRAINT UQ_DimTienda_StoreNbr_Vigencia UNIQUE (StoreNbr, FechaInicio)
);

CREATE INDEX IX_DimTienda_CiudadKey ON gold.DimTienda (CiudadKey);
CREATE INDEX IX_DimTienda_TipoTiendaKey ON gold.DimTienda (TipoTiendaKey);
CREATE INDEX IX_DimCiudad_EstadoKey ON gold.DimCiudad (EstadoKey);

CREATE TABLE gold.DimFamiliaProducto (
    FamiliaKey      INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    NombreFamilia   VARCHAR(100) NOT NULL UNIQUE,
    NombreFamiliaNorm AS UPPER(LTRIM(RTRIM(NombreFamilia))) PERSISTED
);

CREATE TABLE gold.FactVentas (
    FechaKey        INT NOT NULL REFERENCES gold.DimFecha(FechaKey),
    TiendaKey       INT NOT NULL REFERENCES gold.DimTienda(TiendaKey),
    FamiliaKey      INT NOT NULL REFERENCES gold.DimFamiliaProducto(FamiliaKey),
    Sales           DECIMAL(18,4) NOT NULL,
    OnPromotion     INT NOT NULL,
    CONSTRAINT PK_FactVentas PRIMARY KEY (FechaKey, TiendaKey, FamiliaKey)
);

CREATE TABLE gold.FactTransacciones (
    FechaKey        INT NOT NULL REFERENCES gold.DimFecha(FechaKey),
    TiendaKey       INT NOT NULL REFERENCES gold.DimTienda(TiendaKey),
    Transactions    INT NOT NULL,
    CONSTRAINT PK_FactTransacciones PRIMARY KEY (FechaKey, TiendaKey)
);

CREATE INDEX IX_FactVentas_Tienda ON gold.FactVentas (TiendaKey) INCLUDE (Sales);
CREATE INDEX IX_FactVentas_Familia ON gold.FactVentas (FamiliaKey) INCLUDE (Sales);

/* Tablas de resultados de minería dentro de la capa Oro (R6) */
CREATE TABLE gold.PronosticoProphet (
    Fecha           DATE NOT NULL,
    yhat            DECIMAL(18,4) NOT NULL,
    yhat_lower      DECIMAL(18,4) NULL,
    yhat_upper      DECIMAL(18,4) NULL,
    Modelo          VARCHAR(20) NOT NULL DEFAULT 'Prophet',
    CargadoUTC      DATETIME2(0) NOT NULL DEFAULT SYSUTCDATETIME(),
    PRIMARY KEY (Fecha, Modelo)
);

CREATE TABLE gold.PronosticoARIMA (
    Fecha           DATE NOT NULL PRIMARY KEY,
    yhat            DECIMAL(18,4) NOT NULL,
    yhat_lower      DECIMAL(18,4) NULL,
    yhat_upper      DECIMAL(18,4) NULL,
    Modelo          VARCHAR(20) NOT NULL DEFAULT 'ARIMA',
    CargadoUTC      DATETIME2(0) NOT NULL DEFAULT SYSUTCDATETIME()
);

CREATE TABLE gold.ComparacionModelos (
    Modelo          VARCHAR(30) NOT NULL PRIMARY KEY,
    MAPE            DECIMAL(10,4) NULL,
    RMSE            DECIMAL(18,4) NULL,
    Notas           NVARCHAR(500) NULL,
    CargadoUTC      DATETIME2(0) NOT NULL DEFAULT SYSUTCDATETIME()
);

CREATE TABLE gold.SegmentacionTiendas (
    TiendaKey       INT NOT NULL PRIMARY KEY REFERENCES gold.DimTienda(TiendaKey),
    ClusterID       INT NOT NULL,
    Algoritmo       VARCHAR(30) NOT NULL DEFAULT 'kmeans',
    CargadoUTC      DATETIME2(0) NOT NULL DEFAULT SYSUTCDATETIME()
);

CREATE TABLE gold.ClasificacionFamiliaTienda (
    FechaKey        INT NOT NULL REFERENCES gold.DimFecha(FechaKey),
    TiendaKey       INT NOT NULL REFERENCES gold.DimTienda(TiendaKey),
    FamiliaKey      INT NOT NULL REFERENCES gold.DimFamiliaProducto(FamiliaKey),
    ClasePredicha   VARCHAR(20) NOT NULL,
    Probabilidad    DECIMAL(10,4) NULL,
    Modelo          VARCHAR(30) NOT NULL DEFAULT 'decision_tree',
    CargadoUTC      DATETIME2(0) NOT NULL DEFAULT SYSUTCDATETIME(),
    PRIMARY KEY (FechaKey, TiendaKey, FamiliaKey)
);

/* Miembros desconocidos (-1) en todas las dimensiones vía IDENTITY_INSERT. Sin DBCC CHECKIDENT RESEED:
   en una tabla que nunca generó identidad, RESEED 0 haría que la primera fila real tome la clave 0;
   IDENTITY(1,1) ya garantiza que las filas reales empiecen en 1. */
SET IDENTITY_INSERT gold.DimTipoTienda ON;
INSERT INTO gold.DimTipoTienda (TipoTiendaKey, CodigoTipo, NombreTipo, Descripcion)
VALUES (-1, 'X', N'Desconocido', N'Tipo no identificado o tienda sin clasificacion');
SET IDENTITY_INSERT gold.DimTipoTienda OFF;

INSERT INTO gold.DimFecha (
    FechaKey, Fecha, Anio, Trimestre, Mes, NombreMes, DiaSemana, NombreDiaSemana,
    EsFinDeSemana, PrecioPetroleo, EsFeriado, DescripcionFeriado
)
VALUES (-1, '1900-01-01', 1900, 1, 1, 'Enero', 1, 'Lunes', 0, NULL, 0, N'DESCONOCIDO');

SET IDENTITY_INSERT gold.DimFamiliaProducto ON;
INSERT INTO gold.DimFamiliaProducto (FamiliaKey, NombreFamilia) VALUES (-1, N'DESCONOCIDO');
SET IDENTITY_INSERT gold.DimFamiliaProducto OFF;

SET IDENTITY_INSERT gold.DimEstado ON;
INSERT INTO gold.DimEstado (EstadoKey, NombreEstado) VALUES (-1, N'DESCONOCIDO');
SET IDENTITY_INSERT gold.DimEstado OFF;

SET IDENTITY_INSERT gold.DimCiudad ON;
INSERT INTO gold.DimCiudad (CiudadKey, NombreCiudad, EstadoKey) VALUES (-1, N'DESCONOCIDO', -1);
SET IDENTITY_INSERT gold.DimCiudad OFF;

SET IDENTITY_INSERT gold.DimTienda ON;
INSERT INTO gold.DimTienda (TiendaKey, StoreNbr, CiudadKey, TipoTiendaKey, TipoTienda, Cluster, EsActual, FechaInicio)
VALUES (-1, -1, -1, -1, 'X', 0, 1, '1900-01-01');
SET IDENTITY_INSERT gold.DimTienda OFF;
GO

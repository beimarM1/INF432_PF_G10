/* Vistas analíticas en la capa Oro sobre tablas de resultados de minería (R7: Power BI solo lee esquema gold) */
USE RetailAndes_DW;
GO
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

CREATE OR ALTER VIEW gold.v_PronosticoProphet
AS
SELECT
    Fecha,
    yhat,
    yhat_lower,
    yhat_upper,
    Modelo
FROM gold.PronosticoProphet;
GO

CREATE OR ALTER VIEW gold.v_PronosticoARIMA
AS
SELECT
    Fecha,
    yhat,
    yhat_lower,
    yhat_upper,
    Modelo
FROM gold.PronosticoARIMA;
GO

CREATE OR ALTER VIEW gold.v_ComparacionModelos
AS
SELECT
    Modelo,
    MAPE,
    RMSE,
    Notas
FROM gold.ComparacionModelos;
GO

/* Prophet + ARIMA + ventas reales (misma serie mensual) para gráficos D1 */
CREATE OR ALTER VIEW gold.v_PronosticoComparadoMensual
AS
SELECT
    p.Fecha,
    p.Modelo,
    p.yhat,
    p.yhat_lower,
    p.yhat_upper,
    s.VentasTotales AS VentasReales
FROM gold.PronosticoProphet p
LEFT JOIN gold.v_SerieVentasMensuales s ON s.PrimerDiaMes = p.Fecha
UNION ALL
SELECT
    a.Fecha,
    a.Modelo,
    a.yhat,
    a.yhat_lower,
    a.yhat_upper,
    s.VentasTotales AS VentasReales
FROM gold.PronosticoARIMA a
LEFT JOIN gold.v_SerieVentasMensuales s ON s.PrimerDiaMes = a.Fecha;
GO

CREATE OR ALTER VIEW gold.v_SegmentacionTiendas
AS
SELECT
    st.TiendaKey,
    u.StoreNbr,
    u.Ciudad,
    u.Estado,
    u.TipoTienda,
    u.Cluster,
    st.ClusterID,
    st.Algoritmo
FROM gold.SegmentacionTiendas st
INNER JOIN gold.v_DimTiendaUbicacion u ON u.TiendaKey = st.TiendaKey;
GO

CREATE OR ALTER VIEW gold.v_ClasificacionFamiliaTienda
AS
SELECT
    c.FechaKey,
    df.Fecha,
    df.Anio,
    df.Mes,
    c.TiendaKey,
    u.StoreNbr,
    u.Estado,
    u.Ciudad,
    c.FamiliaKey,
    fp.NombreFamilia,
    c.ClasePredicha,
    c.Probabilidad,
    c.Modelo
FROM gold.ClasificacionFamiliaTienda c
INNER JOIN gold.DimFecha df ON df.FechaKey = c.FechaKey
INNER JOIN gold.DimFamiliaProducto fp ON fp.FamiliaKey = c.FamiliaKey
INNER JOIN gold.v_DimTiendaUbicacion u ON u.TiendaKey = c.TiendaKey;
GO

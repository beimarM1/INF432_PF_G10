USE RetailAndes_DW;
GO
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

/* Vistas de capa Oro para consumo de minería en Python y Power BI (R5 y R6) */

CREATE OR ALTER VIEW gold.v_DimTiendaUbicacion
AS
SELECT
    dt.TiendaKey,
    dt.StoreNbr,
    dc.NombreCiudad AS Ciudad,
    de.NombreEstado AS Estado,
    dt.TipoTiendaKey,
    dt.TipoTienda,
    dt.Cluster,
    dt.EsActual
FROM gold.DimTienda dt
INNER JOIN gold.DimCiudad dc ON dc.CiudadKey = dt.CiudadKey
INNER JOIN gold.DimEstado de ON de.EstadoKey = dc.EstadoKey;
GO

CREATE OR ALTER VIEW gold.v_SerieVentasMensuales
AS
SELECT
    CAST(DATEFROMPARTS(df.Anio, df.Mes, 1) AS DATE) AS PrimerDiaMes,
    df.Anio,
    df.Mes,
    SUM(fv.Sales) AS VentasTotales
FROM gold.FactVentas fv
INNER JOIN gold.DimFecha df ON df.FechaKey = fv.FechaKey
GROUP BY df.Anio, df.Mes;
GO

/* Variables por tienda para k-means (D2). Todas se miden solo en días de operación
   (venta total de la tienda > 0): así no cuentan los días previos a la apertura de las
   8 tiendas abiertas después de 2013 ni los cierres temporales. Cada variable apunta a una
   palanca distinta de D2 y no depende de cuántos años lleva abierta la tienda. */
CREATE OR ALTER VIEW gold.v_FeaturesTienda
AS
WITH Diario AS (
    SELECT
        fv.TiendaKey,
        fv.FechaKey,
        SUM(fv.Sales) AS Ventas,
        COUNT(*) AS Filas,
        SUM(CASE WHEN fv.OnPromotion > 0 THEN 1 ELSE 0 END) AS FilasPromo
    FROM gold.FactVentas fv
    GROUP BY fv.TiendaKey, fv.FechaKey
),
Operativo AS (
    SELECT * FROM Diario WHERE Ventas > 0
),
TasaPromoCadena AS (  -- % de familias en promoción en toda la cadena, por día
    SELECT FechaKey, CAST(SUM(FilasPromo) AS FLOAT) / SUM(Filas) AS Tasa
    FROM Operativo
    GROUP BY FechaKey
),
AggOperacion AS (
    SELECT
        o.TiendaKey,
        COUNT(*) AS DiasOperacion,
        AVG(o.Ventas) AS VentaDiaria,
        -- 1.20 = la tienda pone en promoción 20 % más familias que la cadena en los mismos días
        SUM(o.FilasPromo) / NULLIF(SUM(tc.Tasa * o.Filas), 0) AS PromoRelativa
    FROM Operativo o
    INNER JOIN TasaPromoCadena tc ON tc.FechaKey = o.FechaKey
    GROUP BY o.TiendaKey
),
AggTransacciones AS (
    SELECT
        o.TiendaKey,
        AVG(CAST(ft.Transactions AS FLOAT)) AS TransaccionesDiarias,
        SUM(o.Ventas) / SUM(ft.Transactions) AS TicketPromedio
    FROM Operativo o
    INNER JOIN gold.FactTransacciones ft ON ft.TiendaKey = o.TiendaKey AND ft.FechaKey = o.FechaKey
    GROUP BY o.TiendaKey
),
AggMezcla AS (
    SELECT
        fv.TiendaKey,
        100.0 * SUM(CASE WHEN fp.NombreFamilia IN ('PRODUCE', 'DAIRY', 'BREAD/BAKERY', 'POULTRY', 'MEATS', 'DELI',
                                                   'EGGS', 'SEAFOOD', 'FROZEN FOODS', 'PREPARED FOODS')
                         THEN fv.Sales ELSE 0 END) / NULLIF(SUM(fv.Sales), 0) AS PctPerecibles
    FROM gold.FactVentas fv
    INNER JOIN gold.DimFamiliaProducto fp ON fp.FamiliaKey = fv.FamiliaKey
    GROUP BY fv.TiendaKey
)
SELECT
    dt.TiendaKey,
    dt.StoreNbr,
    de.NombreEstado AS Estado,
    dc.NombreCiudad AS Ciudad,
    dt.TipoTienda,
    dt.Cluster,
    ao.DiasOperacion,
    ao.VentaDiaria,
    atx.TransaccionesDiarias,
    atx.TicketPromedio,
    am.PctPerecibles,
    ao.PromoRelativa
FROM gold.DimTienda dt
INNER JOIN gold.DimCiudad dc ON dc.CiudadKey = dt.CiudadKey
INNER JOIN gold.DimEstado de ON de.EstadoKey = dc.EstadoKey
LEFT JOIN AggOperacion ao ON ao.TiendaKey = dt.TiendaKey
LEFT JOIN AggTransacciones atx ON atx.TiendaKey = dt.TiendaKey
LEFT JOIN AggMezcla am ON am.TiendaKey = dt.TiendaKey
WHERE dt.EsActual = 1 AND dt.StoreNbr > 0;
GO

/* La vista diaria v_DatasetClasificacionVentas se eliminó: no la usaba ningún notebook y su etiqueta
   (NTILE sobre todo el período) mezclaba información futura. El árbol usa la vista mensual de abajo. */
DROP VIEW IF EXISTS gold.v_DatasetClasificacionVentas;
GO

/* Sin PrecioPetroleo: el promedio del mismo mes no se conoce al planificar y funcionaba como reloj
   (separa 2013-2014, ~95 USD, de 2015 en adelante, ~45 USD). */
CREATE OR ALTER VIEW gold.v_DatasetClasificacionVentasMensual
AS
WITH base AS (
    SELECT
        MIN(fv.FechaKey) AS FechaKey,
        CAST(DATEFROMPARTS(df.Anio, df.Mes, 1) AS DATE) AS PrimerDiaMes,
        fv.TiendaKey,
        fv.FamiliaKey,
        df.Anio,
        df.Mes,
        MAX(df.Trimestre) AS Trimestre,
        SUM(CAST(df.EsFeriado AS INT)) AS DiasFeriadoMes,
        SUM(fv.Sales) AS VentasMes,
        SUM(fv.OnPromotion) AS UnidadesPromocion
    FROM gold.FactVentas fv
    INNER JOIN gold.DimFecha df ON df.FechaKey = fv.FechaKey
    GROUP BY fv.TiendaKey, fv.FamiliaKey, df.Anio, df.Mes
)
SELECT
    b.FechaKey,
    b.PrimerDiaMes,
    b.TiendaKey,
    b.FamiliaKey,
    b.Anio,
    b.Mes,
    b.Trimestre,
    b.DiasFeriadoMes,
    b.VentasMes,
    b.UnidadesPromocion
FROM base b;
GO

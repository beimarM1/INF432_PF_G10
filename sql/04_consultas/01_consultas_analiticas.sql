USE RetailAndes_DW;
GO

/* =========================================================================
   C1 [Decisión D1 y D3] — Ventas por estado y período con subtotales ROLLUP
   Pregunta: ¿Cómo se distribuyen y acumulan las ventas por provincia/estado,
             año y mes para priorizar compras y campañas regionales?
   ========================================================================= */
SELECT
    /* GROUPING_ID etiqueta cada subtotal del ROLLUP (bits: Estado, Anio, Mes) */
    CASE GROUPING_ID(de.NombreEstado, df.Anio, df.Mes)
        WHEN 0 THEN 'Mes'
        WHEN 1 THEN 'Subtotal año'
        WHEN 3 THEN 'Subtotal provincia'
        WHEN 7 THEN 'TOTAL GENERAL'
    END AS Nivel,
    de.NombreEstado AS Estado,
    df.Anio,
    df.Mes,
    SUM(fv.Sales) AS Ventas
FROM gold.FactVentas fv
INNER JOIN gold.DimTienda dt ON dt.TiendaKey = fv.TiendaKey
INNER JOIN gold.DimCiudad dc ON dc.CiudadKey = dt.CiudadKey
INNER JOIN gold.DimEstado de ON de.EstadoKey = dc.EstadoKey
INNER JOIN gold.DimFecha df ON df.FechaKey = fv.FechaKey
GROUP BY ROLLUP (de.NombreEstado, df.Anio, df.Mes)
ORDER BY GROUPING(de.NombreEstado), de.NombreEstado,
         GROUPING(df.Anio), df.Anio,
         GROUPING(df.Mes), df.Mes;   -- cada subtotal aparece después de su detalle
GO

/* =========================================================================
   C2 [Decisión D2] — Análisis multidimensional CUBE por tipo de tienda y trimestre
   Pregunta: ¿Cómo varían las ventas por formato de tienda (A–E), año y
             trimestre para sustentar la segmentación trimestral?
   ========================================================================= */
SELECT
    /* GROUPING_ID etiqueta las 8 combinaciones del CUBE (bits: TipoTienda, Anio, Trimestre) */
    CASE GROUPING_ID(dt.TipoTienda, df.Anio, df.Trimestre)
        WHEN 0 THEN 'Tipo x Año x Trimestre'
        WHEN 1 THEN 'Tipo x Año'
        WHEN 2 THEN 'Tipo x Trimestre'
        WHEN 3 THEN 'Tipo'
        WHEN 4 THEN 'Año x Trimestre'
        WHEN 5 THEN 'Año'
        WHEN 6 THEN 'Trimestre'
        WHEN 7 THEN 'TOTAL GENERAL'
    END AS Nivel,
    dt.TipoTienda,
    df.Anio,
    df.Trimestre,
    SUM(fv.Sales) AS Ventas
FROM gold.FactVentas fv
INNER JOIN gold.DimTienda dt ON dt.TiendaKey = fv.TiendaKey
INNER JOIN gold.DimFecha df ON df.FechaKey = fv.FechaKey
GROUP BY CUBE (dt.TipoTienda, df.Anio, df.Trimestre)
ORDER BY GROUPING_ID(dt.TipoTienda, df.Anio, df.Trimestre), dt.TipoTienda, df.Anio, df.Trimestre;
GO

/* =========================================================================
   C3 [Decisión D3] — Ranking de familias de producto por ventas y promociones
   Pregunta: ¿Qué familias concentran el mayor volumen acumulado y su peso
             promocional para enfocar las campañas de Marketing?
   ========================================================================= */
SELECT
    dp.NombreFamilia,
    SUM(fv.Sales) AS VentasTotales,
    SUM(fv.OnPromotion) AS PromocionesTotales,
    ROW_NUMBER() OVER (ORDER BY SUM(fv.Sales) DESC) AS RankingVentas,
    CAST(100.0 * SUM(fv.Sales) / SUM(SUM(fv.Sales)) OVER () AS DECIMAL(5,2)) AS ParticipacionPct
FROM gold.FactVentas fv
INNER JOIN gold.DimFamiliaProducto dp ON dp.FamiliaKey = fv.FamiliaKey
GROUP BY dp.NombreFamilia
ORDER BY RankingVentas;
GO

/* =========================================================================
   C4 [Decisión D1 y D2] — Media móvil de 28 días por tienda (función de ventana)
   Pregunta: ¿Cuál es la tendencia suavizada de 4 semanas por sucursal para
             detectar caídas o picos antes de reponer inventario?
   Nota: ROWS 27 PRECEDING promedia 28 días con operación; como las tiendas cierran
         el 25-dic, la ventana que cruza Navidad abarca 29 días calendario.
   ========================================================================= */
SELECT
    fv.TiendaKey,
    dt.StoreNbr,
    df.Fecha,
    SUM(fv.Sales) AS VentasDia,
    AVG(SUM(fv.Sales)) OVER (
        PARTITION BY fv.TiendaKey
        ORDER BY df.Fecha
        ROWS BETWEEN 27 PRECEDING AND CURRENT ROW
    ) AS MediaMovil28
FROM gold.FactVentas fv
INNER JOIN gold.DimTienda dt ON dt.TiendaKey = fv.TiendaKey
INNER JOIN gold.DimFecha df ON df.FechaKey = fv.FechaKey
GROUP BY fv.TiendaKey, dt.StoreNbr, df.Fecha
ORDER BY dt.StoreNbr, df.Fecha;
GO

/* =========================================================================
   C5 [Decisión D1] — Comparación interanual mensual con LAG(12)
   Pregunta: ¿Cuánto crece cada mes frente al mismo mes del año anterior
             (línea base estacional para validar Prophet y ARIMA)?
   ========================================================================= */
;WITH mensual AS (
    SELECT
        df.Anio,
        df.Mes,
        SUM(fv.Sales) AS Ventas
    FROM gold.FactVentas fv
    INNER JOIN gold.DimFecha df ON df.FechaKey = fv.FechaKey
    GROUP BY df.Anio, df.Mes
)
SELECT
    Anio,
    Mes,
    Ventas,
    LAG(Ventas, 12) OVER (ORDER BY Anio, Mes) AS VentasMismoMesAnioAnterior,
    Ventas - LAG(Ventas, 12) OVER (ORDER BY Anio, Mes) AS VariacionAbsoluta,
    CAST(
        100.0 * (Ventas - LAG(Ventas, 12) OVER (ORDER BY Anio, Mes))
        / NULLIF(LAG(Ventas, 12) OVER (ORDER BY Anio, Mes), 0)
        AS DECIMAL(8,2)
    ) AS VariacionPct
FROM mensual
ORDER BY Anio, Mes;
GO

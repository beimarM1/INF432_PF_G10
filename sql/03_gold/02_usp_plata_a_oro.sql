SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO
USE RetailAndes_DW;
GO

CREATE OR ALTER PROCEDURE gold.usp_Plata_a_Oro
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @CargaID INT;
    INSERT INTO control.CargaETL (Capa, Procedimiento)
    VALUES ('ORO', 'gold.usp_Plata_a_Oro');
    SET @CargaID = SCOPE_IDENTITY();

    BEGIN TRY
        BEGIN TRAN;

        /* 1. Tipos de tienda (stores.type) */
        INSERT INTO gold.DimTipoTienda (CodigoTipo, NombreTipo, Descripcion)
        SELECT DISTINCT
            s.type,
            CASE s.type
                WHEN 'A' THEN N'Tipo A'
                WHEN 'B' THEN N'Tipo B'
                WHEN 'C' THEN N'Tipo C'
                WHEN 'D' THEN N'Tipo D'
                WHEN 'E' THEN N'Tipo E'
                ELSE N'Otro'
            END,
            /* Kaggle/Favorita no define el significado de A–E; los datos tampoco respaldan un orden de
               tamaño (ventas por tienda: A > D > B > E > C), por eso no se inventa una descripción. */
            N'Clasificación original de Favorita (sin descripción oficial en la fuente)'
        FROM silver.Stores s
        WHERE NOT EXISTS (
            SELECT 1 FROM gold.DimTipoTienda d WHERE d.CodigoTipo = s.type
        )
        ORDER BY s.type;  -- ORDER BY fija el orden de IDENTITY: mismas claves en cada reconstrucción

        /* 2. Estados (stores.state) */
        INSERT INTO gold.DimEstado (NombreEstado)
        SELECT DISTINCT LTRIM(RTRIM(s.state))
        FROM silver.Stores s
        WHERE LTRIM(RTRIM(s.state)) <> ''
          AND NOT EXISTS (
              SELECT 1 FROM gold.DimEstado e WHERE e.NombreEstado = LTRIM(RTRIM(s.state))
          )
        ORDER BY 1;

        /* 3. Ciudades (stores.city -> estado) */
        INSERT INTO gold.DimCiudad (NombreCiudad, EstadoKey)
        SELECT DISTINCT LTRIM(RTRIM(s.city)), e.EstadoKey
        FROM silver.Stores s
        INNER JOIN gold.DimEstado e ON e.NombreEstado = LTRIM(RTRIM(s.state))
        WHERE LTRIM(RTRIM(s.city)) <> ''
          AND NOT EXISTS (
              SELECT 1
              FROM gold.DimCiudad c
              WHERE c.NombreCiudad = LTRIM(RTRIM(s.city))
                AND c.EstadoKey = e.EstadoKey
          )
        ORDER BY 2, 1;

        /* 4. Familias de producto */
        INSERT INTO gold.DimFamiliaProducto (NombreFamilia)
        SELECT DISTINCT t.family
        FROM silver.Train t
        WHERE NOT EXISTS (
            SELECT 1 FROM gold.DimFamiliaProducto f
            WHERE UPPER(f.NombreFamilia) = UPPER(t.family)
        )
        ORDER BY t.family;

        /* 5. Tiendas — SCD Tipo 1 con FechaInicio histórica 2013-01-01 */
        DECLARE @MergeActions TABLE (Accion NVARCHAR(10));

        MERGE gold.DimTienda AS tgt
        USING (
            SELECT
                s.store_nbr,
                c.CiudadKey,
                s.type,
                s.cluster,
                tt.TipoTiendaKey
            FROM silver.Stores s
            INNER JOIN gold.DimTipoTienda tt ON tt.CodigoTipo = s.type
            INNER JOIN gold.DimEstado e ON e.NombreEstado = LTRIM(RTRIM(s.state))
            INNER JOIN gold.DimCiudad c
                ON c.NombreCiudad = LTRIM(RTRIM(s.city))
               AND c.EstadoKey = e.EstadoKey
        ) AS src
        ON tgt.StoreNbr = src.store_nbr AND tgt.EsActual = 1
        WHEN MATCHED AND (
            tgt.CiudadKey <> src.CiudadKey OR
            tgt.TipoTienda <> src.type OR
            tgt.TipoTiendaKey <> src.TipoTiendaKey OR
            tgt.Cluster <> src.cluster
        ) THEN
            UPDATE SET
                CiudadKey = src.CiudadKey,
                TipoTienda = src.type,
                TipoTiendaKey = src.TipoTiendaKey,
                Cluster = src.cluster
        WHEN NOT MATCHED BY TARGET THEN
            INSERT (StoreNbr, CiudadKey, TipoTiendaKey, TipoTienda, Cluster, EsActual, FechaInicio)
            VALUES (src.store_nbr, src.CiudadKey, src.TipoTiendaKey, src.type, src.cluster, 1, '2013-01-01')
        OUTPUT $action INTO @MergeActions;

        DECLARE @DimActualizadas BIGINT = (SELECT COUNT_BIG(*) FROM @MergeActions WHERE Accion = 'UPDATE');

        /* 6. Dimensión fecha generada continuamente (2012-01-01 a 2018-12-31) */
        ;WITH n AS (
            SELECT TOP (2600) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS i
            FROM sys.all_objects a
            CROSS JOIN sys.all_objects b
        ),
        fechas AS (
            SELECT DATEADD(DAY, i, CAST('2012-01-01' AS DATE)) AS fecha
            FROM n
            WHERE DATEADD(DAY, i, CAST('2012-01-01' AS DATE)) <= '2018-12-31'
        ),
        calc AS (
            SELECT
                CONVERT(INT, FORMAT(f.fecha, 'yyyyMMdd')) AS FechaKey,
                f.fecha,
                YEAR(f.fecha) AS Anio,
                DATEPART(QUARTER, f.fecha) AS Trimestre,
                MONTH(f.fecha) AS Mes,
                CASE MONTH(f.fecha)
                    WHEN 1 THEN 'Enero' WHEN 2 THEN 'Febrero' WHEN 3 THEN 'Marzo'
                    WHEN 4 THEN 'Abril' WHEN 5 THEN 'Mayo' WHEN 6 THEN 'Junio'
                    WHEN 7 THEN 'Julio' WHEN 8 THEN 'Agosto' WHEN 9 THEN 'Septiembre'
                    WHEN 10 THEN 'Octubre' WHEN 11 THEN 'Noviembre' ELSE 'Diciembre'
                END AS NombreMes,
                CAST((DATEDIFF(DAY, '19000101', f.fecha) % 7) + 1 AS TINYINT) AS DiaSemana,
                CASE (DATEDIFF(DAY, '19000101', f.fecha) % 7) + 1
                    WHEN 1 THEN 'Lunes' WHEN 2 THEN 'Martes' WHEN 3 THEN 'Miercoles'
                    WHEN 4 THEN 'Jueves' WHEN 5 THEN 'Viernes' WHEN 6 THEN 'Sabado' ELSE 'Domingo'
                END AS NombreDiaSemana,
                CASE WHEN (DATEDIFF(DAY, '19000101', f.fecha) % 7) + 1 IN (6, 7) THEN 1 ELSE 0 END AS EsFinDeSemana,
                o.dcoilwtico AS PrecioPetroleo,
                CASE WHEN h.description IS NOT NULL THEN 1 ELSE 0 END AS EsFeriado,
                h.description AS DescripcionFeriado
            FROM fechas f
            LEFT JOIN silver.Oil o ON o.fecha = f.fecha
            OUTER APPLY (
                SELECT TOP (1) he.description
                FROM silver.HolidaysEvents he
                WHERE he.fecha = f.fecha
              AND he.locale = 'National'  -- feriado de todo el país (no local/regional)
              AND he.type IN ('Holiday', 'Transfer', 'Additional', 'Bridge')  -- días de descanso efectivos
              AND he.transferred = 0       -- el Holiday trasladado se descansa en su día 'Transfer'
                ORDER BY he.description
            ) h
        )
        INSERT INTO gold.DimFecha (
            FechaKey, Fecha, Anio, Trimestre, Mes, NombreMes, DiaSemana, NombreDiaSemana,
            EsFinDeSemana, PrecioPetroleo, EsFeriado, DescripcionFeriado
        )
        SELECT
            c.FechaKey, c.fecha, c.Anio, c.Trimestre, c.Mes, c.NombreMes, c.DiaSemana, c.NombreDiaSemana,
            c.EsFinDeSemana, c.PrecioPetroleo, c.EsFeriado, c.DescripcionFeriado
        FROM calc c
        WHERE NOT EXISTS (
            SELECT 1 FROM gold.DimFecha df WHERE df.FechaKey = c.FechaKey
        );

        UPDATE df
        SET PrecioPetroleo = o.dcoilwtico,
            EsFeriado = CASE WHEN h.description IS NOT NULL THEN 1 ELSE 0 END,
            DescripcionFeriado = h.description
        FROM gold.DimFecha df
        LEFT JOIN silver.Oil o ON o.fecha = df.Fecha
        OUTER APPLY (
            SELECT TOP (1) he.description
            FROM silver.HolidaysEvents he
            WHERE he.fecha = df.Fecha
              AND he.locale = 'National'  -- feriado de todo el país (no local/regional)
              AND he.type IN ('Holiday', 'Transfer', 'Additional', 'Bridge')  -- días de descanso efectivos
              AND he.transferred = 0       -- el Holiday trasladado se descansa en su día 'Transfer'
            ORDER BY he.description
        ) h
        WHERE df.FechaKey > 0;

        /* 7. Hechos — carga idempotente con TRUNCATE (sin FKs entrantes) */
        TRUNCATE TABLE gold.FactVentas;

        INSERT INTO gold.FactVentas (FechaKey, TiendaKey, FamiliaKey, Sales, OnPromotion)
        SELECT
            CONVERT(INT, FORMAT(t.fecha, 'yyyyMMdd')),
            COALESCE(dt.TiendaKey, -1),
            COALESCE(df.FamiliaKey, -1),
            t.sales,
            t.onpromotion
        FROM silver.Train t
        LEFT JOIN gold.DimTienda dt ON dt.StoreNbr = t.store_nbr AND dt.EsActual = 1
        LEFT JOIN gold.DimFamiliaProducto df ON UPPER(df.NombreFamilia) = UPPER(t.family);

        TRUNCATE TABLE gold.FactTransacciones;

        INSERT INTO gold.FactTransacciones (FechaKey, TiendaKey, Transactions)
        SELECT
            CONVERT(INT, FORMAT(tr.fecha, 'yyyyMMdd')),
            COALESCE(dt.TiendaKey, -1),
            tr.transactions
        FROM silver.Transactions tr
        LEFT JOIN gold.DimTienda dt ON dt.StoreNbr = tr.store_nbr AND dt.EsActual = 1;

        /* 8. Cifras de control Plata -> Oro */
        DECLARE @nLeidasTrain BIGINT = (SELECT COUNT_BIG(*) FROM silver.Train);
        DECLARE @nCargadasVentas BIGINT = (SELECT COUNT_BIG(*) FROM gold.FactVentas);
        DECLARE @sumSalesOrig DECIMAL(20,4) = (SELECT SUM(sales) FROM silver.Train);
        DECLARE @sumSalesDest DECIMAL(20,4) = (SELECT SUM(Sales) FROM gold.FactVentas);

        DECLARE @nLeidasTx BIGINT = (SELECT COUNT_BIG(*) FROM silver.Transactions);
        DECLARE @nCargadasTx BIGINT = (SELECT COUNT_BIG(*) FROM gold.FactTransacciones);
        DECLARE @sumTxOrig DECIMAL(20,4) = (SELECT SUM(CAST(transactions AS DECIMAL(20,4))) FROM silver.Transactions);
        DECLARE @sumTxDest DECIMAL(20,4) = (SELECT SUM(CAST(Transactions AS DECIMAL(20,4))) FROM gold.FactTransacciones);

        INSERT INTO control.CifrasControlTabla (
            CargaID, Capa, TablaOrigen, TablaDestino, FilasLeidas, FilasCargadas,
            FilasRechazadas, FilasDuplicadas, SumaControlOrigen, SumaControlDestino
        )
        VALUES
            (@CargaID, 'ORO', 'silver.Train',        'gold.FactVentas',        @nLeidasTrain, @nCargadasVentas, 0, 0, @sumSalesOrig, @sumSalesDest),
            (@CargaID, 'ORO', 'silver.Transactions', 'gold.FactTransacciones', @nLeidasTx,    @nCargadasTx,     0, 0, @sumTxOrig,    @sumTxDest);

        COMMIT;

        UPDATE control.CargaETL
        SET FinUTC = SYSUTCDATETIME(),
            FilasLeidas = @nLeidasTrain + @nLeidasTx,
            FilasInsertadas = @nCargadasVentas + @nCargadasTx,
            FilasActualizadas = @DimActualizadas,
            FilasRechazadas = 0,
            Estado = 'OK'
        WHERE CargaID = @CargaID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        UPDATE control.CargaETL
        SET FinUTC = SYSUTCDATETIME(), Estado = 'ERROR', MensajeError = ERROR_MESSAGE()
        WHERE CargaID = @CargaID;
        THROW;
    END CATCH
END;
GO

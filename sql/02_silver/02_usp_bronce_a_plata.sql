USE RetailAndes_DW;
GO
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

CREATE OR ALTER PROCEDURE silver.usp_Bronce_a_Plata
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @CargaID INT;
    INSERT INTO control.CargaETL (Capa, Procedimiento)
    VALUES ('PLATA', 'silver.usp_Bronce_a_Plata');
    SET @CargaID = SCOPE_IDENTITY();

    BEGIN TRY
        BEGIN TRAN;

        TRUNCATE TABLE silver.Train;
        TRUNCATE TABLE silver.Stores;
        TRUNCATE TABLE silver.Transactions;
        TRUNCATE TABLE silver.Oil;
        TRUNCATE TABLE silver.HolidaysEvents;

        /* ------------------------------------------------------------------
           1. Stores (primero para validar integridad referencial en Plata)
           ------------------------------------------------------------------ */
        ;WITH stores_valid AS (
            SELECT
                TRY_CAST(b.store_nbr AS SMALLINT) AS store_nbr,
                LTRIM(RTRIM(b.city)) AS city,
                LTRIM(RTRIM(b.state)) AS state,
                UPPER(LEFT(LTRIM(RTRIM(b.type)), 1)) AS type,
                TRY_CAST(b.cluster AS SMALLINT) AS cluster,
                ROW_NUMBER() OVER (
                    PARTITION BY TRY_CAST(b.store_nbr AS SMALLINT)
                    ORDER BY LTRIM(RTRIM(b.city)), LTRIM(RTRIM(b.state))
                ) AS rn
            FROM bronze.Stores b
            WHERE TRY_CAST(b.store_nbr AS SMALLINT) > 0
              AND LTRIM(RTRIM(ISNULL(b.city, ''))) <> ''
              AND LTRIM(RTRIM(ISNULL(b.state, ''))) <> ''
              AND UPPER(LEFT(LTRIM(RTRIM(ISNULL(b.type, ''))), 1)) IN ('A','B','C','D','E')
              AND TRY_CAST(b.cluster AS SMALLINT) >= 0
        )
        INSERT INTO silver.Stores (store_nbr, city, state, type, cluster)
        SELECT store_nbr, city, state, type, cluster
        FROM stores_valid
        WHERE rn = 1;

        INSERT INTO control.RechazosPlata (CargaID, TablaOrigen, Motivo, Detalle)
        SELECT
            @CargaID,
            'bronze.Stores',
            CASE
                WHEN TRY_CAST(b.store_nbr AS SMALLINT) IS NULL OR TRY_CAST(b.store_nbr AS SMALLINT) <= 0 THEN N'TIPADO_INVALIDO'
                WHEN UPPER(LEFT(LTRIM(RTRIM(ISNULL(b.type, ''))), 1)) NOT IN ('A','B','C','D','E') THEN N'TIPO_TIENDA_INVALIDO'
                ELSE N'TEXTO_O_CLUSTER_INVALIDO'
            END,
            CONCAT(N'store_nbr=', b.store_nbr, N' | type=', b.type)
        FROM bronze.Stores b
        WHERE TRY_CAST(b.store_nbr AS SMALLINT) IS NULL
           OR TRY_CAST(b.store_nbr AS SMALLINT) <= 0
           OR LTRIM(RTRIM(ISNULL(b.city, ''))) = ''
           OR LTRIM(RTRIM(ISNULL(b.state, ''))) = ''
           OR UPPER(LEFT(LTRIM(RTRIM(ISNULL(b.type, ''))), 1)) NOT IN ('A','B','C','D','E')
           OR TRY_CAST(b.cluster AS SMALLINT) IS NULL
           OR TRY_CAST(b.cluster AS SMALLINT) < 0;

        DECLARE @nRechStores BIGINT = @@ROWCOUNT;
        DECLARE @nLeidasStores BIGINT = (SELECT COUNT_BIG(*) FROM bronze.Stores);
        DECLARE @nCargadasStores BIGINT = (SELECT COUNT_BIG(*) FROM silver.Stores);
        DECLARE @nDupStores BIGINT = @nLeidasStores - @nCargadasStores - @nRechStores;

        IF @nDupStores > 0
            INSERT INTO control.RechazosPlata (CargaID, TablaOrigen, Motivo, Detalle)
            VALUES (@CargaID, 'bronze.Stores', N'DUPLICADO_DESCARTADO', CONCAT(N'Duplicados por store_nbr=', @nDupStores));

        /* ------------------------------------------------------------------
           2. Train (tipado, no negativos, tienda existente, dedup por id)
           ------------------------------------------------------------------ */
        ;WITH train_valid AS (
            SELECT
                TRY_CAST(b.id AS BIGINT) AS id,
                TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120) AS fecha,
                TRY_CAST(b.store_nbr AS SMALLINT) AS store_nbr,
                LTRIM(RTRIM(b.family)) AS family,
                TRY_CAST(b.sales AS DECIMAL(18,4)) AS sales,
                TRY_CAST(b.onpromotion AS INT) AS onpromotion,
                ROW_NUMBER() OVER (
                    PARTITION BY TRY_CAST(b.id AS BIGINT)
                    ORDER BY TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120)
                ) AS rn
            FROM bronze.Train b
            INNER JOIN silver.Stores s ON s.store_nbr = TRY_CAST(b.store_nbr AS SMALLINT)
            WHERE TRY_CAST(b.id AS BIGINT) >= 0
              AND TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120) IS NOT NULL
              AND LTRIM(RTRIM(ISNULL(b.family, ''))) <> ''
              AND TRY_CAST(b.sales AS DECIMAL(18,4)) >= 0
              AND TRY_CAST(b.onpromotion AS INT) >= 0
        )
        INSERT INTO silver.Train (id, fecha, store_nbr, family, sales, onpromotion)
        SELECT id, fecha, store_nbr, family, sales, onpromotion
        FROM train_valid
        WHERE rn = 1;

        INSERT INTO control.RechazosPlata (CargaID, TablaOrigen, Motivo, Detalle)
        SELECT
            @CargaID,
            'bronze.Train',
            CASE
                WHEN TRY_CAST(b.id AS BIGINT) IS NULL OR TRY_CAST(b.id AS BIGINT) < 0
                  OR TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120) IS NULL
                  OR TRY_CAST(b.store_nbr AS SMALLINT) IS NULL
                  OR TRY_CAST(b.sales AS DECIMAL(18,4)) IS NULL
                  OR TRY_CAST(b.onpromotion AS INT) IS NULL THEN N'TIPADO_INVALIDO'
                WHEN TRY_CAST(b.sales AS DECIMAL(18,4)) < 0
                  OR TRY_CAST(b.onpromotion AS INT) < 0 THEN N'VALOR_NEGATIVO'
                WHEN LTRIM(RTRIM(ISNULL(b.family, ''))) = '' THEN N'TEXTO_VACIO'
                ELSE N'TIENDA_DESCONOCIDA'
            END,
            CONCAT(N'id=', b.id, N' | store=', b.store_nbr, N' | date=', b.date)
        FROM bronze.Train b
        LEFT JOIN silver.Stores s ON s.store_nbr = TRY_CAST(b.store_nbr AS SMALLINT)
        WHERE TRY_CAST(b.id AS BIGINT) IS NULL
           OR TRY_CAST(b.id AS BIGINT) < 0
           OR TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120) IS NULL
           OR TRY_CAST(b.store_nbr AS SMALLINT) IS NULL
           OR s.store_nbr IS NULL
           OR LTRIM(RTRIM(ISNULL(b.family, ''))) = ''
           OR TRY_CAST(b.sales AS DECIMAL(18,4)) IS NULL
           OR TRY_CAST(b.sales AS DECIMAL(18,4)) < 0
           OR TRY_CAST(b.onpromotion AS INT) IS NULL
           OR TRY_CAST(b.onpromotion AS INT) < 0;

        DECLARE @nRechTrain BIGINT = @@ROWCOUNT;
        DECLARE @nLeidasTrain BIGINT = (SELECT COUNT_BIG(*) FROM bronze.Train);
        DECLARE @nCargadasTrain BIGINT = (SELECT COUNT_BIG(*) FROM silver.Train);
        DECLARE @nDupTrain BIGINT = @nLeidasTrain - @nCargadasTrain - @nRechTrain;

        IF @nDupTrain > 0
            INSERT INTO control.RechazosPlata (CargaID, TablaOrigen, Motivo, Detalle)
            VALUES (@CargaID, 'bronze.Train', N'DUPLICADO_DESCARTADO', CONCAT(N'Duplicados por id=', @nDupTrain));

        /* ------------------------------------------------------------------
           3. Transactions (dedup documentada: MAX(transactions) por fecha+tienda)
           ------------------------------------------------------------------ */
        ;WITH tx_valid AS (
            SELECT
                TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120) AS fecha,
                TRY_CAST(b.store_nbr AS SMALLINT) AS store_nbr,
                TRY_CAST(b.transactions AS INT) AS transactions,
                ROW_NUMBER() OVER (
                    PARTITION BY TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120), TRY_CAST(b.store_nbr AS SMALLINT)
                    ORDER BY TRY_CAST(b.transactions AS INT) DESC
                ) AS rn
            FROM bronze.Transactions b
            INNER JOIN silver.Stores s ON s.store_nbr = TRY_CAST(b.store_nbr AS SMALLINT)
            WHERE TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120) IS NOT NULL
              AND TRY_CAST(b.transactions AS INT) >= 0
        )
        INSERT INTO silver.Transactions (fecha, store_nbr, transactions)
        SELECT fecha, store_nbr, transactions
        FROM tx_valid
        WHERE rn = 1;

        INSERT INTO control.RechazosPlata (CargaID, TablaOrigen, Motivo, Detalle)
        SELECT
            @CargaID,
            'bronze.Transactions',
            CASE
                WHEN TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120) IS NULL
                  OR TRY_CAST(b.store_nbr AS SMALLINT) IS NULL
                  OR TRY_CAST(b.transactions AS INT) IS NULL THEN N'TIPADO_INVALIDO'
                WHEN TRY_CAST(b.transactions AS INT) < 0 THEN N'VALOR_NEGATIVO'
                ELSE N'TIENDA_DESCONOCIDA'
            END,
            CONCAT(N'date=', b.date, N' | store=', b.store_nbr)
        FROM bronze.Transactions b
        LEFT JOIN silver.Stores s ON s.store_nbr = TRY_CAST(b.store_nbr AS SMALLINT)
        WHERE TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120) IS NULL
           OR TRY_CAST(b.store_nbr AS SMALLINT) IS NULL
           OR s.store_nbr IS NULL
           OR TRY_CAST(b.transactions AS INT) IS NULL
           OR TRY_CAST(b.transactions AS INT) < 0;

        DECLARE @nRechTx BIGINT = @@ROWCOUNT;
        DECLARE @nLeidasTx BIGINT = (SELECT COUNT_BIG(*) FROM bronze.Transactions);
        DECLARE @nCargadasTx BIGINT = (SELECT COUNT_BIG(*) FROM silver.Transactions);
        DECLARE @nDupTx BIGINT = @nLeidasTx - @nCargadasTx - @nRechTx;

        IF @nDupTx > 0
            INSERT INTO control.RechazosPlata (CargaID, TablaOrigen, Motivo, Detalle)
            VALUES (@CargaID, 'bronze.Transactions', N'DUPLICADO_DESCARTADO', CONCAT(N'Duplicados por fecha+store_nbr=', @nDupTx));

        /* ------------------------------------------------------------------
           4. Oil (permite NULL en dcoilwtico para días sin cotización; rechaza no numéricos o < 0)
           ------------------------------------------------------------------ */
        ;WITH oil_valid AS (
            SELECT
                TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120) AS fecha,
                CASE
                    WHEN NULLIF(LTRIM(RTRIM(b.dcoilwtico)), '') IS NULL THEN NULL
                    ELSE TRY_CAST(b.dcoilwtico AS DECIMAL(10,2))
                END AS dcoilwtico,
                ROW_NUMBER() OVER (
                    PARTITION BY TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120)
                    ORDER BY CASE WHEN NULLIF(LTRIM(RTRIM(b.dcoilwtico)), '') IS NULL THEN 1 ELSE 0 END
                ) AS rn
            FROM bronze.Oil b
            WHERE TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120) IS NOT NULL
              AND (
                  NULLIF(LTRIM(RTRIM(b.dcoilwtico)), '') IS NULL
                  OR TRY_CAST(b.dcoilwtico AS DECIMAL(10,2)) >= 0
              )
        )
        INSERT INTO silver.Oil (fecha, dcoilwtico)
        SELECT fecha, dcoilwtico
        FROM oil_valid
        WHERE rn = 1;

        INSERT INTO control.RechazosPlata (CargaID, TablaOrigen, Motivo, Detalle)
        SELECT
            @CargaID,
            'bronze.Oil',
            CASE
                WHEN TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120) IS NULL THEN N'TIPADO_INVALIDO'
                WHEN TRY_CAST(b.dcoilwtico AS DECIMAL(10,2)) < 0 THEN N'VALOR_NEGATIVO'
                ELSE N'TIPADO_INVALIDO'
            END,
            CONCAT(N'date=', b.date, N' | dcoilwtico=', b.dcoilwtico)
        FROM bronze.Oil b
        WHERE TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120) IS NULL
           OR (
               NULLIF(LTRIM(RTRIM(b.dcoilwtico)), '') IS NOT NULL
               AND (TRY_CAST(b.dcoilwtico AS DECIMAL(10,2)) IS NULL OR TRY_CAST(b.dcoilwtico AS DECIMAL(10,2)) < 0)
           );

        DECLARE @nRechOil BIGINT = @@ROWCOUNT;
        DECLARE @nLeidasOil BIGINT = (SELECT COUNT_BIG(*) FROM bronze.Oil);
        DECLARE @nCargadasOil BIGINT = (SELECT COUNT_BIG(*) FROM silver.Oil);
        DECLARE @nDupOil BIGINT = @nLeidasOil - @nCargadasOil - @nRechOil;

        IF @nDupOil > 0
            INSERT INTO control.RechazosPlata (CargaID, TablaOrigen, Motivo, Detalle)
            VALUES (@CargaID, 'bronze.Oil', N'DUPLICADO_DESCARTADO', CONCAT(N'Duplicados por fecha=', @nDupOil));

        /* ------------------------------------------------------------------
           5. HolidaysEvents
           ------------------------------------------------------------------ */
        INSERT INTO silver.HolidaysEvents (fecha, type, locale, locale_name, description, transferred)
        SELECT
            TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120),
            LTRIM(RTRIM(b.type)),
            LTRIM(RTRIM(b.locale)),
            NULLIF(LTRIM(RTRIM(b.locale_name)), ''),
            NULLIF(LTRIM(RTRIM(b.description)), ''),
            CASE WHEN LOWER(LTRIM(RTRIM(b.transferred))) IN ('true', '1') THEN 1 ELSE 0 END
        FROM bronze.HolidaysEvents b
        WHERE TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120) IS NOT NULL
          AND LTRIM(RTRIM(ISNULL(b.type, ''))) <> ''
          AND LTRIM(RTRIM(ISNULL(b.locale, ''))) <> ''
          AND LOWER(LTRIM(RTRIM(ISNULL(b.transferred, '')))) IN ('true', 'false', '1', '0');

        INSERT INTO control.RechazosPlata (CargaID, TablaOrigen, Motivo, Detalle)
        SELECT
            @CargaID,
            'bronze.HolidaysEvents',
            N'TIPADO_O_TEXTO_INVALIDO',
            CONCAT(N'date=', b.date, N' | type=', b.type, N' | transferred=', b.transferred)
        FROM bronze.HolidaysEvents b
        WHERE TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120) IS NULL
           OR LTRIM(RTRIM(ISNULL(b.type, ''))) = ''
           OR LTRIM(RTRIM(ISNULL(b.locale, ''))) = ''
           OR LOWER(LTRIM(RTRIM(ISNULL(b.transferred, '')))) NOT IN ('true', 'false', '1', '0');

        DECLARE @nRechHolidays BIGINT = @@ROWCOUNT;
        DECLARE @nLeidasHolidays BIGINT = (SELECT COUNT_BIG(*) FROM bronze.HolidaysEvents);
        DECLARE @nCargadasHolidays BIGINT = (SELECT COUNT_BIG(*) FROM silver.HolidaysEvents);

        /* ------------------------------------------------------------------
           6. Cifras de control por tabla + bitácora global
           ------------------------------------------------------------------ */
        DECLARE @sumSalesOrig DECIMAL(20,4) = (SELECT SUM(TRY_CAST(sales AS DECIMAL(18,4))) FROM bronze.Train);
        DECLARE @sumSalesDest DECIMAL(20,4) = (SELECT SUM(sales) FROM silver.Train);
        DECLARE @sumTxOrig    DECIMAL(20,4) = (SELECT SUM(TRY_CAST(transactions AS DECIMAL(20,4))) FROM bronze.Transactions);
        DECLARE @sumTxDest    DECIMAL(20,4) = (SELECT SUM(CAST(transactions AS DECIMAL(20,4))) FROM silver.Transactions);

        /* Monto apartado a propósito (rechazos + duplicados descartados), con las mismas reglas
           y el mismo orden de dedup que las cargas de arriba: Origen = Destino + Apartado. */
        DECLARE @sumSalesApartada DECIMAL(20,4);
        ;WITH c AS (
            SELECT
                TRY_CAST(b.sales AS DECIMAL(18,4)) AS sales,
                v.ok,
                ROW_NUMBER() OVER (
                    PARTITION BY v.ok, TRY_CAST(b.id AS BIGINT)
                    ORDER BY TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120)
                ) AS rn
            FROM bronze.Train b
            LEFT JOIN silver.Stores s ON s.store_nbr = TRY_CAST(b.store_nbr AS SMALLINT)
            CROSS APPLY (SELECT CASE WHEN s.store_nbr IS NOT NULL
                                       AND TRY_CAST(b.id AS BIGINT) >= 0
                                       AND TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120) IS NOT NULL
                                       AND LTRIM(RTRIM(ISNULL(b.family, ''))) <> ''
                                       AND TRY_CAST(b.sales AS DECIMAL(18,4)) >= 0
                                       AND TRY_CAST(b.onpromotion AS INT) >= 0
                                     THEN 1 ELSE 0 END AS ok) v
        )
        SELECT @sumSalesApartada = ISNULL(SUM(sales), 0) FROM c WHERE ok = 0 OR rn > 1;

        DECLARE @sumTxApartada DECIMAL(20,4);
        ;WITH c AS (
            SELECT
                TRY_CAST(b.transactions AS DECIMAL(20,4)) AS transactions,
                v.ok,
                ROW_NUMBER() OVER (
                    PARTITION BY v.ok, TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120), TRY_CAST(b.store_nbr AS SMALLINT)
                    ORDER BY TRY_CAST(b.transactions AS INT) DESC
                ) AS rn
            FROM bronze.Transactions b
            LEFT JOIN silver.Stores s ON s.store_nbr = TRY_CAST(b.store_nbr AS SMALLINT)
            CROSS APPLY (SELECT CASE WHEN s.store_nbr IS NOT NULL
                                       AND TRY_CONVERT(DATE, LTRIM(RTRIM(b.date)), 120) IS NOT NULL
                                       AND TRY_CAST(b.transactions AS INT) >= 0
                                     THEN 1 ELSE 0 END AS ok) v
        )
        SELECT @sumTxApartada = ISNULL(SUM(transactions), 0) FROM c WHERE ok = 0 OR rn > 1;

        INSERT INTO control.CifrasControlTabla (
            CargaID, Capa, TablaOrigen, TablaDestino, FilasLeidas, FilasCargadas,
            FilasRechazadas, FilasDuplicadas, SumaControlOrigen, SumaControlDestino, SumaApartada
        )
        VALUES
            (@CargaID, 'PLATA', 'bronze.Stores',         'silver.Stores',         @nLeidasStores,   @nCargadasStores,   @nRechStores,   @nDupStores, NULL,            NULL,          NULL),
            (@CargaID, 'PLATA', 'bronze.Train',          'silver.Train',          @nLeidasTrain,    @nCargadasTrain,    @nRechTrain,    @nDupTrain,  @sumSalesOrig,   @sumSalesDest, @sumSalesApartada),
            (@CargaID, 'PLATA', 'bronze.Transactions',   'silver.Transactions',   @nLeidasTx,       @nCargadasTx,       @nRechTx,       @nDupTx,     @sumTxOrig,      @sumTxDest,    @sumTxApartada),
            (@CargaID, 'PLATA', 'bronze.Oil',            'silver.Oil',            @nLeidasOil,      @nCargadasOil,      @nRechOil,      @nDupOil,    NULL,            NULL,          NULL),
            (@CargaID, 'PLATA', 'bronze.HolidaysEvents', 'silver.HolidaysEvents', @nLeidasHolidays, @nCargadasHolidays, @nRechHolidays, 0,           NULL,            NULL,          NULL);

        COMMIT;

        DECLARE @TotalRech BIGINT = @nRechStores + @nDupStores + @nRechTrain + @nDupTrain + @nRechTx + @nDupTx + @nRechOil + @nDupOil + @nRechHolidays;

        UPDATE control.CargaETL
        SET FinUTC = SYSUTCDATETIME(),
            FilasLeidas = @nLeidasStores + @nLeidasTrain + @nLeidasTx + @nLeidasOil + @nLeidasHolidays,
            FilasInsertadas = @nCargadasStores + @nCargadasTrain + @nCargadasTx + @nCargadasOil + @nCargadasHolidays,
            FilasActualizadas = 0,
            FilasRechazadas = @TotalRech,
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

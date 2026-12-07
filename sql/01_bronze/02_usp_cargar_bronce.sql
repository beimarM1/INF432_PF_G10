USE RetailAndes_DW;
GO
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

CREATE OR ALTER PROCEDURE bronze.usp_Cargar_Todo
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Ruta NVARCHAR(500);
    SELECT TOP (1) @Ruta = RutaData FROM control.ConfigRutas;

    IF @Ruta IS NULL OR LTRIM(RTRIM(@Ruta)) = N''
    BEGIN
        RAISERROR(N'No hay ruta configurada en control.ConfigRutas.', 16, 1);
        RETURN;
    END;

    /* Híbrido Windows/Linux: SQL Server en Linux no admite CODEPAGE en BULK INSERT
       y usa '/' como separador. Los CSV de Kaggle son ASCII, por lo que el resultado es idéntico.
       MAXERRORS = 0: una sola línea mal formada detiene la carga (Estado = ERROR), así
       FilasLeidas = FilasCargadas garantiza que no se descartó ninguna fila del archivo. */
    DECLARE @EsLinux BIT = CASE WHEN EXISTS (SELECT 1 FROM sys.dm_os_host_info WHERE host_platform = N'Linux') THEN 1 ELSE 0 END;
    DECLARE @Sep NVARCHAR(1) = CASE WHEN @EsLinux = 1 THEN N'/' ELSE N'\' END;
    DECLARE @Opts NVARCHAR(400) = N'FORMAT = ''CSV'', FIRSTROW = 2, FIELDTERMINATOR = '','', FIELDQUOTE = ''"'', ROWTERMINATOR = ''0x0a'', TABLOCK, MAXERRORS = 0'
        + CASE WHEN @EsLinux = 0 THEN N', CODEPAGE = ''65001''' ELSE N'' END;

    DECLARE @CargaID INT;
    INSERT INTO control.CargaETL (Capa, Procedimiento)
    VALUES ('BRONCE', 'bronze.usp_Cargar_Todo');
    SET @CargaID = SCOPE_IDENTITY();

    BEGIN TRY
        /* Todo o nada (igual que Plata y Oro): si un archivo falla, Bronce conserva la carga anterior completa */
        BEGIN TRAN;

        TRUNCATE TABLE bronze.Train;
        TRUNCATE TABLE bronze.Stores;
        TRUNCATE TABLE bronze.Transactions;
        TRUNCATE TABLE bronze.Oil;
        TRUNCATE TABLE bronze.HolidaysEvents;

        DECLARE @sql NVARCHAR(MAX);

        /* FORMAT='CSV' respeta comillas RFC-4180 (p. ej. "LIQUOR,WINE,BEER" en train.csv) */
        SET @sql = N'
        BULK INSERT bronze.Train
        FROM ''' + REPLACE(@Ruta, '''', '''''') + @Sep + N'train.csv''
        WITH (' + @Opts + N');';
        EXEC sys.sp_executesql @sql;

        SET @sql = N'
        BULK INSERT bronze.Stores
        FROM ''' + REPLACE(@Ruta, '''', '''''') + @Sep + N'stores.csv''
        WITH (' + @Opts + N');';
        EXEC sys.sp_executesql @sql;

        SET @sql = N'
        BULK INSERT bronze.Transactions
        FROM ''' + REPLACE(@Ruta, '''', '''''') + @Sep + N'transactions.csv''
        WITH (' + @Opts + N');';
        EXEC sys.sp_executesql @sql;

        SET @sql = N'
        BULK INSERT bronze.Oil
        FROM ''' + REPLACE(@Ruta, '''', '''''') + @Sep + N'oil.csv''
        WITH (' + @Opts + N');';
        EXEC sys.sp_executesql @sql;

        SET @sql = N'
        BULK INSERT bronze.HolidaysEvents
        FROM ''' + REPLACE(@Ruta, '''', '''''') + @Sep + N'holidays_events.csv''
        WITH (' + @Opts + N');';
        EXEC sys.sp_executesql @sql;

        DECLARE @nTrain BIGINT = (SELECT COUNT_BIG(*) FROM bronze.Train);
        DECLARE @nStores BIGINT = (SELECT COUNT_BIG(*) FROM bronze.Stores);
        DECLARE @nTx BIGINT = (SELECT COUNT_BIG(*) FROM bronze.Transactions);
        DECLARE @nOil BIGINT = (SELECT COUNT_BIG(*) FROM bronze.Oil);
        DECLARE @nHolidays BIGINT = (SELECT COUNT_BIG(*) FROM bronze.HolidaysEvents);
        DECLARE @sumSales DECIMAL(20,4) = (SELECT SUM(TRY_CAST(sales AS DECIMAL(18,4))) FROM bronze.Train);
        DECLARE @sumTx DECIMAL(20,4) = (SELECT SUM(TRY_CAST(transactions AS DECIMAL(20,4))) FROM bronze.Transactions);

        INSERT INTO control.CifrasControlTabla (
            CargaID, Capa, TablaOrigen, TablaDestino, FilasLeidas, FilasCargadas,
            FilasRechazadas, FilasDuplicadas, SumaControlOrigen, SumaControlDestino
        )
        VALUES
            (@CargaID, 'BRONCE', 'train.csv',           'bronze.Train',          @nTrain,    @nTrain,    0, 0, @sumSales, @sumSales),
            (@CargaID, 'BRONCE', 'stores.csv',          'bronze.Stores',         @nStores,   @nStores,   0, 0, NULL,      NULL),
            (@CargaID, 'BRONCE', 'transactions.csv',    'bronze.Transactions',   @nTx,       @nTx,       0, 0, @sumTx,    @sumTx),
            (@CargaID, 'BRONCE', 'oil.csv',             'bronze.Oil',            @nOil,      @nOil,      0, 0, NULL,      NULL),
            (@CargaID, 'BRONCE', 'holidays_events.csv', 'bronze.HolidaysEvents', @nHolidays, @nHolidays, 0, 0, NULL,      NULL);

        COMMIT;

        UPDATE control.CargaETL
        SET FinUTC = SYSUTCDATETIME(),
            FilasLeidas = @nTrain + @nStores + @nTx + @nOil + @nHolidays,
            FilasInsertadas = @nTrain + @nStores + @nTx + @nOil + @nHolidays,
            FilasActualizadas = 0,
            FilasRechazadas = 0,
            Estado = 'OK'
        WHERE CargaID = @CargaID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        UPDATE control.CargaETL
        SET FinUTC = SYSUTCDATETIME(),
            Estado = 'ERROR',
            MensajeError = ERROR_MESSAGE()
        WHERE CargaID = @CargaID;
        THROW;
    END CATCH
END;
GO

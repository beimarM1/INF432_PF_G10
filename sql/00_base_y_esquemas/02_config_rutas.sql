USE RetailAndes_DW;
GO
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

IF OBJECT_ID('control.ConfigRutas', 'U') IS NOT NULL
    DROP TABLE control.ConfigRutas;
GO

CREATE TABLE control.ConfigRutas (
    RutaData NVARCHAR(500) NOT NULL
);

DECLARE @Ruta NVARCHAR(500) = LTRIM(RTRIM(N'$(RutaData)'));

IF @Ruta = N'' OR @Ruta = N'$' + N'(RutaData)'
BEGIN
    RAISERROR(N'Debe definir la variable sqlcmd RutaData con la ruta absoluta a data\raw (ej: sqlcmd -v RutaData="C:\...\data\raw" o ejecutar sql\ejecutar_todo.ps1).', 16, 1);
    RETURN;
END;

WHILE RIGHT(@Ruta, 1) IN (N'\', N'/') AND LEN(@Ruta) > 1
    SET @Ruta = LEFT(@Ruta, LEN(@Ruta) - 1);

INSERT INTO control.ConfigRutas (RutaData)
VALUES (@Ruta);
GO
USE RetailAndes_DW;
GO

/* Auditoría ETL: ejecuciones consecutivas, cifras de control, rechazos y diccionario */

SELECT
    CargaID,
    Capa,
    Procedimiento,
    InicioUTC,
    FinUTC,
    FilasLeidas,
    FilasInsertadas,
    FilasActualizadas,
    FilasRechazadas,
    Estado
FROM control.CargaETL
ORDER BY CargaID DESC;

SELECT
    ControlID,
    CargaID,
    Capa,
    TablaOrigen,
    TablaDestino,
    FilasLeidas,
    FilasCargadas,
    FilasRechazadas,
    FilasDuplicadas,
    SumaControlOrigen,
    SumaControlDestino,
    SumaApartada,
    DiferenciaFilas,
    DiferenciaSuma
FROM control.CifrasControlTabla
ORDER BY CargaID DESC, ControlID;

SELECT
    TablaOrigen,
    Motivo,
    COUNT(*) AS CantidadRechazos
FROM control.RechazosPlata
GROUP BY TablaOrigen, Motivo
ORDER BY TablaOrigen, CantidadRechazos DESC;

SELECT
    TablaCapaOro,
    COUNT(*) AS ColumnasDocumentadas
FROM control.DiccionarioDatos
GROUP BY TablaCapaOro
ORDER BY TablaCapaOro;
GO

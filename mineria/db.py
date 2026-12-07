from __future__ import annotations

import pandas as pd
from sqlalchemy import create_engine, text

from config import CONNECTION_STRING


def get_engine():
    # fast_executemany solo existe en pyodbc
    opciones = {"fast_executemany": True} if CONNECTION_STRING.startswith("mssql+pyodbc") else {}
    return create_engine(CONNECTION_STRING, **opciones)


def read_view(view_qualified: str) -> pd.DataFrame:
    sql = text(f"SELECT * FROM {view_qualified}")
    with get_engine().connect() as conn:
        return pd.read_sql(sql, conn)


def read_serie_ventas_mensual() -> pd.DataFrame:
    """Serie mensual completa desde Oro. Excluye 2017-08: train.csv termina el 15/08/2017."""
    serie = read_view("gold.v_SerieVentasMensuales").sort_values("PrimerDiaMes")
    serie["PrimerDiaMes"] = pd.to_datetime(serie["PrimerDiaMes"])
    incompleto = pd.Timestamp("2017-08-01")
    return serie.loc[serie["PrimerDiaMes"] < incompleto].reset_index(drop=True)


def write_gold_table(table: str, df: pd.DataFrame) -> None:
    """Reemplaza filas conservando PKs, FKs, tipos y defaults definidos en 01_modelo_oro.sql."""
    allowed = {
        "PronosticoProphet",
        "PronosticoARIMA",
        "ComparacionModelos",
        "SegmentacionTiendas",
        "ClasificacionFamiliaTienda",
    }
    if table not in allowed:
        raise ValueError(f"Tabla no permitida en capa Oro: {table}")
    with get_engine().begin() as conn:
        conn.execute(text(f"TRUNCATE TABLE gold.{table}"))
        df.to_sql(table, conn, schema="gold", if_exists="append", index=False)


def read_features_tienda() -> pd.DataFrame:
    # Orden fijo: los remuestreos y el k-means dependen del orden de las filas, y una vista no lo garantiza
    return read_view("gold.v_FeaturesTienda").sort_values("StoreNbr").reset_index(drop=True)


def read_clasificacion_mensual() -> pd.DataFrame:
    """Dataset mensual tienda+familia desde Oro, excluyendo el mes incompleto 2017-08."""
    sql = text(
        """
        SELECT
            FechaKey,
            TiendaKey,
            FamiliaKey,
            Anio,
            Mes,
            Trimestre,
            DiasFeriadoMes,
            UnidadesPromocion,
            VentasMes
        FROM gold.v_DatasetClasificacionVentasMensual
        WHERE PrimerDiaMes < '2017-08-01'
        """
    )
    with get_engine().connect() as conn:
        return pd.read_sql(sql, conn)

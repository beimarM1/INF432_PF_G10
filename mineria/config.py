"""Conexión a RetailAndes_DW (capa Oro / mineria). Ajustar SERVER y autenticación."""

import os

SEED = 42

# Ejemplo Windows + SQL Server Express local
SERVER = os.getenv("SQLSERVER_HOST", r"(localdb)\MSSQLLocalDB")
DATABASE = os.getenv("SQLSERVER_DB", "RetailAndes_DW")
DRIVER = os.getenv("SQLSERVER_DRIVER", "ODBC Driver 17 for SQL Server")

# Trusted Connection (Windows). Para SQL auth: UID/PWD en connection string.
# En Linux/macOS (o con usuario SQL) definir SQLSERVER_URL con la URL completa de SQLAlchemy, p. ej.:
#   mssql+pyodbc://sa:<clave>@localhost:1433/RetailAndes_DW?driver=ODBC+Driver+18+for+SQL+Server&TrustServerCertificate=yes
#   mssql+pymssql://sa:<clave>@localhost:1433/RetailAndes_DW   (requiere pip install pymssql)
CONNECTION_STRING = os.getenv("SQLSERVER_URL") or (
    f"mssql+pyodbc://@{SERVER}/{DATABASE}"
    f"?driver={DRIVER.replace(' ', '+')}&trusted_connection=yes"
)

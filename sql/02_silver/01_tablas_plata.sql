USE RetailAndes_DW;
GO

CREATE TABLE silver.Train (
    id            BIGINT NOT NULL,
    fecha         DATE NOT NULL,
    store_nbr     SMALLINT NOT NULL,
    family        VARCHAR(100) NOT NULL,
    sales         DECIMAL(18,4) NOT NULL,
    onpromotion   INT NOT NULL,
    CONSTRAINT PK_silver_Train PRIMARY KEY (id)
);

CREATE TABLE silver.Stores (
    store_nbr     SMALLINT NOT NULL PRIMARY KEY,
    city          VARCHAR(100) NOT NULL,
    state         VARCHAR(100) NOT NULL,
    type          CHAR(1) NOT NULL,
    cluster       SMALLINT NOT NULL
);

CREATE TABLE silver.Transactions (
    fecha         DATE NOT NULL,
    store_nbr     SMALLINT NOT NULL,
    transactions  INT NOT NULL,
    CONSTRAINT PK_silver_Transactions PRIMARY KEY (fecha, store_nbr)
);

CREATE TABLE silver.Oil (
    fecha         DATE NOT NULL PRIMARY KEY,
    dcoilwtico    DECIMAL(10,2) NULL
);

CREATE TABLE silver.HolidaysEvents (
    HolidayKey    INT IDENTITY(1,1) PRIMARY KEY,
    fecha         DATE NOT NULL,
    type          VARCHAR(50) NOT NULL,
    locale        VARCHAR(50) NOT NULL,
    locale_name   VARCHAR(100) NULL,
    description   VARCHAR(500) NULL,
    transferred   BIT NOT NULL
);
GO
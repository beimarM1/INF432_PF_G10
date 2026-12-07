USE RetailAndes_DW;
GO

/* Bronce: réplica estructural de las fuentes CSV (tipos permisivos) */

CREATE TABLE bronze.Train (
    id            VARCHAR(50) NULL,
    date          VARCHAR(20) NULL,
    store_nbr     VARCHAR(20) NULL,
    family        VARCHAR(100) NULL,
    sales         VARCHAR(50) NULL,
    onpromotion   VARCHAR(20) NULL
);

CREATE TABLE bronze.Stores (
    store_nbr     VARCHAR(20) NULL,
    city          VARCHAR(100) NULL,
    state         VARCHAR(100) NULL,
    type          VARCHAR(10) NULL,
    cluster       VARCHAR(20) NULL
);

CREATE TABLE bronze.Transactions (
    date          VARCHAR(20) NULL,
    store_nbr     VARCHAR(20) NULL,
    transactions  VARCHAR(20) NULL
);

CREATE TABLE bronze.Oil (
    date          VARCHAR(20) NULL,
    dcoilwtico    VARCHAR(50) NULL
);

CREATE TABLE bronze.HolidaysEvents (
    date          VARCHAR(20) NULL,
    type          VARCHAR(50) NULL,
    locale        VARCHAR(50) NULL,
    locale_name   VARCHAR(100) NULL,
    description   VARCHAR(500) NULL,
    transferred   VARCHAR(10) NULL
);
GO
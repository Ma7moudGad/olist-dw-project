/*
===============================================================================
Olist E-Commerce Data Warehouse - DDL v1 (Schema Freeze H2)
Database : OlistDW
Owner    : Mahmoud Gad
===============================================================================
Duplicate Rules:
  1. Geolocation : Deduplicated in stg.GeoDedup to 1 row per zip_code_prefix (AVG lat/lng).
  2. Reviews     : Keep the latest review per order_id when loading Fact_Orders.
  3. Customers   : Deduplicated on customer_unique_id (latest order location).

Full Reload DELETE Order (used by 00_Master, FK-safe):
  1. fact.Fact_OrderItems
  2. fact.Fact_Payments
  3. fact.Fact_Orders
  4. dim.Dim_Customer, dim.Dim_Product, dim.Dim_Seller, dim.Dim_PaymentType

Unknown Member Rule:
  - Every dimension accepts Surrogate Key = -1 (Marwan inserts it at the start
    of 20_Load_Dimensions using SET IDENTITY_INSERT dim.<Table> ON).
===============================================================================
*/

USE master;
GO

IF DB_ID('OlistDW') IS NULL
BEGIN
    CREATE DATABASE OlistDW;
END
GO

USE OlistDW;
GO

-- ============================================================================
-- 1. SCHEMAS
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'stg')  EXEC('CREATE SCHEMA stg');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'dim')  EXEC('CREATE SCHEMA dim');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'fact') EXEC('CREATE SCHEMA fact');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'etl')  EXEC('CREATE SCHEMA etl');
GO

-- ============================================================================
-- 2. STAGING TABLES (stg.*) - Raw-like, NO Foreign Keys (TRUNCATED in 10)
-- ============================================================================

CREATE TABLE stg.Orders (
    order_id                      VARCHAR(50)   NULL,
    customer_id                   VARCHAR(50)   NULL,
    order_status                  VARCHAR(30)   NULL,
    order_purchase_timestamp      DATETIME2(0)  NULL,
    order_approved_at             DATETIME2(0)  NULL,
    order_delivered_carrier_date  DATETIME2(0)  NULL,
    order_delivered_customer_date DATETIME2(0)  NULL,
    order_estimated_delivery_date DATETIME2(0)  NULL,
    source_file                   NVARCHAR(255) NULL,
    load_time                     DATETIME2(0)  NULL DEFAULT SYSDATETIME()
);

CREATE TABLE stg.OrderItems (
    order_id            VARCHAR(50)    NULL,
    order_item_id       INT            NULL,
    product_id          VARCHAR(50)    NULL,
    seller_id           VARCHAR(50)    NULL,
    shipping_limit_date DATETIME2(0)   NULL,
    price               DECIMAL(10, 2) NULL,
    freight_value       DECIMAL(10, 2) NULL,
    source_file         NVARCHAR(255)  NULL,
    load_time           DATETIME2(0)   NULL DEFAULT SYSDATETIME()
);

CREATE TABLE stg.Payments (
    order_id             VARCHAR(50)    NULL,
    payment_sequential   INT            NULL,
    payment_type         VARCHAR(50)    NULL,
    payment_installments INT            NULL,
    payment_value        DECIMAL(10, 2) NULL,
    source_file          NVARCHAR(255)  NULL,
    load_time            DATETIME2(0)   NULL DEFAULT SYSDATETIME()
);

CREATE TABLE stg.Reviews (
    review_id               VARCHAR(50)    NULL,
    order_id                VARCHAR(50)    NULL,
    review_score            TINYINT        NULL,
    review_comment_title    NVARCHAR(255)  NULL,
    review_comment_message  NVARCHAR(MAX)  NULL,
    review_creation_date    DATETIME2(0)   NULL,
    review_answer_timestamp DATETIME2(0)   NULL,
    source_file             NVARCHAR(255)  NULL,
    load_time               DATETIME2(0)   NULL DEFAULT SYSDATETIME()
);

CREATE TABLE stg.Customers (
    customer_id              VARCHAR(50)   NULL,
    customer_unique_id       VARCHAR(50)   NULL,
    customer_zip_code_prefix VARCHAR(10)   NULL,
    customer_city            NVARCHAR(100) NULL,
    customer_state           VARCHAR(10)   NULL,
    source_file              NVARCHAR(255) NULL,
    load_time                DATETIME2(0)  NULL DEFAULT SYSDATETIME()
);

CREATE TABLE stg.Products (
    product_id                 VARCHAR(50)   NULL,
    product_category_name      NVARCHAR(100) NULL,
    product_name_length        INT           NULL,
    product_description_length INT           NULL,
    product_photos_qty         INT           NULL,
    product_weight_g           INT           NULL,
    product_length_cm          INT           NULL,
    product_height_cm          INT           NULL,
    product_width_cm           INT           NULL,
    source_file                NVARCHAR(255) NULL,
    load_time                  DATETIME2(0)  NULL DEFAULT SYSDATETIME()
);

CREATE TABLE stg.Sellers (
    seller_id              VARCHAR(50)   NULL,
    seller_zip_code_prefix VARCHAR(10)   NULL,
    seller_city            NVARCHAR(100) NULL,
    seller_state           VARCHAR(10)   NULL,
    source_file            NVARCHAR(255) NULL,
    load_time              DATETIME2(0)  NULL DEFAULT SYSDATETIME()
);

CREATE TABLE stg.Geolocation (
    geolocation_zip_code_prefix VARCHAR(10)    NULL,
    geolocation_lat             DECIMAL(10, 6) NULL,
    geolocation_lng             DECIMAL(10, 6) NULL,
    geolocation_city            NVARCHAR(100)  NULL,
    geolocation_state           VARCHAR(10)    NULL,
    source_file                 NVARCHAR(255)  NULL,
    load_time                   DATETIME2(0)   NULL DEFAULT SYSDATETIME()
);

CREATE TABLE stg.CategoryTranslation (
    product_category_name         NVARCHAR(100) NULL,
    product_category_name_english NVARCHAR(100) NULL,
    source_file                   NVARCHAR(255) NULL,
    load_time                     DATETIME2(0)  NULL DEFAULT SYSDATETIME()
);

-- Populated by post-load Execute SQL Task in 10_Extract_Staging (1 row per zip prefix)
CREATE TABLE stg.GeoDedup (
    zip_code_prefix VARCHAR(10)    NOT NULL,
    avg_lat         DECIMAL(10, 6) NULL,
    avg_lng         DECIMAL(10, 6) NULL,
    city            NVARCHAR(100)  NULL,
    state           VARCHAR(10)    NULL
);

-- Populated in 20_Load_Dimensions to map customer_id -> CustomerKey for Fact_Orders
CREATE TABLE stg.CustomerMap (
    customer_id        VARCHAR(50) NOT NULL,
    customer_unique_id VARCHAR(50) NOT NULL,
    CustomerKey        INT         NOT NULL
);
GO

-- ============================================================================
-- 3. DIMENSION TABLES (dim.*) - Surrogate Key PK + Unique Business Key
-- ============================================================================

CREATE TABLE dim.Dim_Customer (
    CustomerKey        INT           IDENTITY(1, 1) NOT NULL,
    customer_unique_id VARCHAR(50)   NOT NULL,
    zip_code_prefix    VARCHAR(10)   NULL,
    city               NVARCHAR(100) NULL,
    state              VARCHAR(10)   NULL,
    lat                DECIMAL(10,6) NULL,
    lng                DECIMAL(10,6) NULL,
    CONSTRAINT PK_Dim_Customer PRIMARY KEY (CustomerKey),
    CONSTRAINT UQ_Dim_Customer_BusinessKey UNIQUE (customer_unique_id)
);

CREATE TABLE dim.Dim_Product (
    ProductKey        INT           IDENTITY(1, 1) NOT NULL,
    product_id        VARCHAR(50)   NOT NULL,
    category_name_pt  NVARCHAR(100) NULL,
    category_name_en  NVARCHAR(100) NULL,
    weight_g          INT           NULL,
    length_cm         INT           NULL,
    height_cm         INT           NULL,
    width_cm          INT           NULL,
    photos_qty        INT           NULL,
    CONSTRAINT PK_Dim_Product PRIMARY KEY (ProductKey),
    CONSTRAINT UQ_Dim_Product_BusinessKey UNIQUE (product_id)
);

CREATE TABLE dim.Dim_Seller (
    SellerKey       INT           IDENTITY(1, 1) NOT NULL,
    seller_id       VARCHAR(50)   NOT NULL,
    zip_code_prefix VARCHAR(10)   NULL,
    city            NVARCHAR(100) NULL,
    state           VARCHAR(10)   NULL,
    lat             DECIMAL(10,6) NULL,
    lng             DECIMAL(10,6) NULL,
    CONSTRAINT PK_Dim_Seller PRIMARY KEY (SellerKey),
    CONSTRAINT UQ_Dim_Seller_BusinessKey UNIQUE (seller_id)
);

CREATE TABLE dim.Dim_PaymentType (
    PaymentTypeKey INT         IDENTITY(1, 1) NOT NULL,
    payment_type   VARCHAR(50) NOT NULL,
    CONSTRAINT PK_Dim_PaymentType PRIMARY KEY (PaymentTypeKey),
    CONSTRAINT UQ_Dim_PaymentType_BusinessKey UNIQUE (payment_type)
);
GO

-- ============================================================================
-- 4. FACT TABLES (fact.*) - Grain documented on each table
-- ============================================================================

-- Grain: 1 row per order (order_id). Delivery metrics & review score live here ONLY.
CREATE TABLE fact.Fact_Orders (
    order_id                      VARCHAR(50)  NOT NULL,
    CustomerKey                   INT          NOT NULL,
    order_status                  VARCHAR(30)  NOT NULL,
    purchase_date                 DATETIME2(0) NOT NULL,
    approved_at                   DATETIME2(0) NULL,
    delivered_carrier_date        DATETIME2(0) NULL,
    delivered_customer_date       DATETIME2(0) NULL,
    estimated_delivery_date       DATETIME2(0) NULL,
    delivery_days                 INT          NULL,
    is_late                       BIT          NULL,
    review_score                  TINYINT      NULL,
    CONSTRAINT PK_Fact_Orders PRIMARY KEY (order_id),
    CONSTRAINT FK_Fact_Orders_Customer FOREIGN KEY (CustomerKey)
        REFERENCES dim.Dim_Customer (CustomerKey)
);

-- Grain: 1 row per order item (order_id + order_item_id).
CREATE TABLE fact.Fact_OrderItems (
    OrderItemKey        INT            IDENTITY(1, 1) NOT NULL,
    order_id            VARCHAR(50)    NOT NULL,
    order_item_id       INT            NOT NULL,
    ProductKey          INT            NOT NULL,
    SellerKey           INT            NOT NULL,
    shipping_limit_date DATETIME2(0)   NULL,
    price               DECIMAL(10, 2) NOT NULL,
    freight_value       DECIMAL(10, 2) NOT NULL,
    net_amount          DECIMAL(10, 2) NOT NULL,
    CONSTRAINT PK_Fact_OrderItems PRIMARY KEY (OrderItemKey),
    CONSTRAINT UQ_Fact_OrderItems_Grain UNIQUE (order_id, order_item_id),
    CONSTRAINT FK_Fact_OrderItems_Order FOREIGN KEY (order_id)
        REFERENCES fact.Fact_Orders (order_id),
    CONSTRAINT FK_Fact_OrderItems_Product FOREIGN KEY (ProductKey)
        REFERENCES dim.Dim_Product (ProductKey),
    CONSTRAINT FK_Fact_OrderItems_Seller FOREIGN KEY (SellerKey)
        REFERENCES dim.Dim_Seller (SellerKey)
);

-- Grain: 1 row per payment sequence per order (order_id + payment_sequential).
CREATE TABLE fact.Fact_Payments (
    PaymentKey           INT            IDENTITY(1, 1) NOT NULL,
    order_id             VARCHAR(50)    NOT NULL,
    payment_sequential   INT            NOT NULL,
    PaymentTypeKey       INT            NOT NULL,
    payment_installments INT            NULL,
    payment_value        DECIMAL(10, 2) NOT NULL,
    CONSTRAINT PK_Fact_Payments PRIMARY KEY (PaymentKey),
    CONSTRAINT UQ_Fact_Payments_Grain UNIQUE (order_id, payment_sequential),
    CONSTRAINT FK_Fact_Payments_Order FOREIGN KEY (order_id)
        REFERENCES fact.Fact_Orders (order_id),
    CONSTRAINT FK_Fact_Payments_PaymentType FOREIGN KEY (PaymentTypeKey)
        REFERENCES dim.Dim_PaymentType (PaymentTypeKey)
);
GO

-- ============================================================================
-- 5. ETL AUDIT & ERROR TABLES (etl.*)
-- ============================================================================

CREATE TABLE etl.AuditLog (
    AuditLogID    INT           IDENTITY(1, 1) NOT NULL,
    RunID         VARCHAR(50)   NOT NULL,
    PackageName   NVARCHAR(100) NOT NULL,
    TaskName      NVARCHAR(100) NULL,
    StartTime     DATETIME2(0)  NOT NULL DEFAULT SYSDATETIME(),
    EndTime       DATETIME2(0)  NULL,
    Status        VARCHAR(20)   NOT NULL, -- Running / Success / Failed
    RowsExtracted INT           NULL,
    RowsLoaded    INT           NULL,
    RowsRejected  INT           NULL,
    Notes         NVARCHAR(500) NULL,
    CONSTRAINT PK_AuditLog PRIMARY KEY (AuditLogID)
);

CREATE TABLE etl.ErrorRows (
    ErrorRowID  INT           IDENTITY(1, 1) NOT NULL,
    RunID       VARCHAR(50)   NULL,
    PackageName NVARCHAR(100) NULL,
    SourceTable NVARCHAR(100) NOT NULL,
    BusinessKey NVARCHAR(100) NULL,
    ErrorReason NVARCHAR(500) NOT NULL,
    LoadTime    DATETIME2(0)  NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_ErrorRows PRIMARY KEY (ErrorRowID)
);
GO

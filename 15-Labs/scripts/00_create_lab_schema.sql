-- 用途：在「獨立測試環境」的 PDB 內建立教材共用的 LAB schema
-- 分類：環境異動（會刪除並重建 LAB 使用者）
-- 執行：sqlplus / as sysdba  ->  ALTER SESSION SET CONTAINER = FREEPDB1;  ->  @00_create_lab_schema.sql
-- 注意：密碼僅供本機練習，切勿用於任何共用或正式環境
WHENEVER SQLERROR EXIT SQL.SQLCODE

-- 防呆：確認目前不在 CDB$ROOT
BEGIN
  IF SYS_CONTEXT('USERENV','CON_NAME') = 'CDB$ROOT' THEN
    RAISE_APPLICATION_ERROR(-20001, '請先切換到測試用 PDB 再執行');
  END IF;
END;
/

BEGIN
  EXECUTE IMMEDIATE 'DROP USER lab CASCADE';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -1918 THEN RAISE; END IF;   -- ORA-01918：使用者不存在，可忽略
END;
/

CREATE USER lab IDENTIFIED BY "Lab_Only_1234"
  DEFAULT TABLESPACE users TEMPORARY TABLESPACE temp
  QUOTA 500M ON users;

GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE, CREATE SYNONYM,
      CREATE PROCEDURE, CREATE TRIGGER, CREATE MATERIALIZED VIEW TO lab;
-- 讓 LAB 能練習執行計畫與 lock 觀察；正式環境不要隨意授予
GRANT SELECT_CATALOG_ROLE TO lab;

ALTER SESSION SET CURRENT_SCHEMA = lab;

CREATE TABLE departments (
  dept_id    NUMBER(4)     CONSTRAINT pk_departments PRIMARY KEY,
  dept_name  VARCHAR2(30)  NOT NULL
);

CREATE TABLE employees (
  emp_id     NUMBER(6)     CONSTRAINT pk_employees PRIMARY KEY,
  emp_name   VARCHAR2(30)  NOT NULL,
  dept_id    NUMBER(4)     CONSTRAINT fk_emp_dept REFERENCES departments(dept_id),
  salary     NUMBER(8,2)   CONSTRAINT ck_emp_salary CHECK (salary > 0),
  bonus      NUMBER(8,2),
  hire_date  DATE          DEFAULT SYSDATE NOT NULL
);

CREATE TABLE accounts (
  acct_id  NUMBER PRIMARY KEY,
  owner    VARCHAR2(20),
  balance  NUMBER(10,2) CHECK (balance >= 0)
);

INSERT INTO departments VALUES (10, 'IT');
INSERT INTO departments VALUES (20, 'SALES');
INSERT INTO departments VALUES (30, 'FINANCE');
-- LEGAL 刻意沒有員工（註解不可寫在分號後面，SQL*Plus 會無法正確結束該敘述）
INSERT INTO departments VALUES (40, 'LEGAL');

INSERT INTO employees VALUES (101, 'Alice', 10, 90000, 5000, DATE '2020-03-01');
INSERT INTO employees VALUES (102, 'Bob',   10, 72000, NULL, DATE '2021-07-15');
INSERT INTO employees VALUES (103, 'Carol', 20, 65000, 8000, DATE '2019-11-20');
INSERT INTO employees VALUES (104, 'David', 20, 58000, 3000, DATE '2022-01-10');
INSERT INTO employees VALUES (105, 'Emma',  30, 81000, NULL, DATE '2018-05-05');
-- Frank 刻意沒有部門
INSERT INTO employees VALUES (106, 'Frank', NULL, 50000, NULL, DATE '2024-09-01');

INSERT INTO accounts VALUES (1, 'Alice', 1000);
INSERT INTO accounts VALUES (2, 'Bob',    500);

-- 十萬筆訂單，供 index 與執行計畫練習
CREATE TABLE orders AS
SELECT LEVEL                                        AS order_id,
       MOD(LEVEL, 5000) + 1                         AS customer_id,
       CASE WHEN MOD(LEVEL, 1000) = 0 THEN 'ERROR' ELSE 'DONE' END AS status,
       DATE '2025-01-01' + MOD(LEVEL, 365)          AS order_date,
       ROUND(MOD(LEVEL * 7919, 100000) / 100, 2)    AS amount
FROM   dual
CONNECT BY LEVEL <= 100000;

COMMIT;
EXEC DBMS_STATS.GATHER_SCHEMA_STATS('LAB')

COLUMN table_name FORMAT a15
PROMPT LAB schema 建立完成
SELECT table_name, num_rows FROM dba_tables WHERE owner = 'LAB' ORDER BY table_name;

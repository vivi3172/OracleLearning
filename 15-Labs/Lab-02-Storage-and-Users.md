# Lab 02：為新系統準備資料庫空間與帳號

**目標**：從需求單做到應用程式可以連線使用。
**時間**：60 分鐘｜**層級**：P0｜**先備**：[Tablespace](../06-Storage/01-Tablespace-and-Datafile.md)、[使用者與權限](../08-Security/01-Users-Privileges-Roles.md)

## 情境

需求單：「請假系統需要資料庫。資料約 50 MB，每月成長 5 MB。應用程式只能讀寫資料，不能改表結構；報表帳號只能查詢。」

## 任務

1. 建立獨立 tablespace，設定合理的 autoextend 與上限。
2. 建立三個帳號：擁有者、應用程式、報表。
3. 用 role 授權，測試**應該成功**與**應該失敗**的動作。
4. 把 tablespace 用滿，再處理。

## 參考做法

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
CREATE TABLESPACE leave_data DATAFILE '/opt/oracle/oradata/FREE/FREEPDB1/leave01.dbf'
  SIZE 10M AUTOEXTEND ON NEXT 5M MAXSIZE 20M;
CREATE USER leave_owner NO AUTHENTICATION DEFAULT TABLESPACE leave_data QUOTA UNLIMITED ON leave_data;
CREATE USER leave_app IDENTIFIED BY "Lab_Only_1234";
CREATE USER leave_rpt IDENTIFIED BY "Lab_Only_1234";
CREATE TABLE leave_owner.requests (
  id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  emp_name VARCHAR2(30) NOT NULL, days NUMBER(3,1) CHECK (days > 0), note CHAR(1000)
);
CREATE ROLE leave_rw;
CREATE ROLE leave_ro;
GRANT CREATE SESSION TO leave_app, leave_rpt;
GRANT READ ON leave_owner.requests TO leave_ro;
GRANT leave_ro TO leave_rw;
GRANT INSERT, UPDATE, DELETE ON leave_owner.requests TO leave_rw;
GRANT leave_rw TO leave_app;
GRANT leave_ro TO leave_rpt;
```

執行結果（實測）：

```text
Tablespace created.

User created.

User created.

User created.

Table created.

Role created.

Role created.

Grant succeeded.

Grant succeeded.

Grant succeeded.

Grant succeeded.

Grant succeeded.

Grant succeeded.
```

正面與反面測試：

> **[環境異動]** 執行身分：`OS 使用者 oracle`

```bash
sqlplus -s leave_app/Lab_Only_1234@//localhost/FREEPDB1 <<'EOF'
PROMPT [應成功] 應用程式新增
INSERT INTO leave_owner.requests (emp_name, days) VALUES ('Alice', 1.5);
COMMIT;
PROMPT [應失敗] 應用程式改結構
ALTER TABLE leave_owner.requests ADD x NUMBER;
EOF
sqlplus -s leave_rpt/Lab_Only_1234@//localhost/FREEPDB1 <<'EOF'
PROMPT [應成功] 報表查詢
SELECT emp_name, days FROM leave_owner.requests;
PROMPT [應失敗] 報表刪除
DELETE FROM leave_owner.requests;
EOF
```

執行結果（實測）：

```text
[應成功] 應用程式新增

1 row created.

Commit complete.

[應失敗] 應用程式改結構
ALTER TABLE leave_owner.requests ADD x NUMBER
*
ERROR at line 1:
ORA-01031: insufficient privileges
Help: https://docs.oracle.com/error-help/db/ora-01031/

[應成功] 報表查詢

EMP_NAME                             DAYS
------------------------------ ----------
Alice                                 1.5

[應失敗] 報表刪除
DELETE FROM leave_owner.requests
                        *
ERROR at line 1:
ORA-41900: missing DELETE privilege on "LEAVE_OWNER"."REQUESTS"
Help: https://docs.oracle.com/error-help/db/ora-41900/
```

用滿空間並處理：

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
INSERT INTO leave_owner.requests (emp_name, days, note) SELECT 'Load', 1, 'x' FROM dual CONNECT BY LEVEL <= 30000;
SELECT file_name, bytes/1048576 mb, maxbytes/1048576 max_mb FROM dba_data_files WHERE tablespace_name = 'LEAVE_DATA';
ALTER DATABASE DATAFILE '/opt/oracle/oradata/FREE/FREEPDB1/leave01.dbf' AUTOEXTEND ON NEXT 5M MAXSIZE 200M;
INSERT INTO leave_owner.requests (emp_name, days, note) SELECT 'Load', 1, 'x' FROM dual CONNECT BY LEVEL <= 30000;
COMMIT;
```

執行結果（實測）：

```text
INSERT INTO leave_owner.requests (emp_name, days, note) SELECT 'Load', 1, 'x' FROM dual CONNECT BY LEVEL <= 30000
                        *
ERROR at line 1:
ORA-01653: unable to increase tablespace LEAVE_DATA by 1MB during insert or update on table LEAVE_OWNER.REQUESTS
Help: https://docs.oracle.com/error-help/db/ora-01653/

FILE_NAME                                                          MB     MAX_MB
---------------------------------------------------------- ---------- ----------
/opt/oracle/oradata/FREE/FREEPDB1/leave01.dbf                      20         20

1 row selected.

Database altered.

30000 rows created.

Commit complete.
```

清理（高風險操作，先確認只包含練習資料）：

> **[高風險操作]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
DROP USER leave_app;
DROP USER leave_rpt;
DROP USER leave_owner CASCADE;
DROP ROLE leave_rw;
DROP ROLE leave_ro;
DROP TABLESPACE leave_data INCLUDING CONTENTS AND DATAFILES;
```

執行結果（實測）：

```text
User dropped.

User dropped.

User dropped.

Role dropped.

Role dropped.

Tablespace dropped.
```

`NO AUTHENTICATION`（schema-only 帳號）自 18c 起可用。

## 驗收

- [ ] 能解釋為什麼應用程式帳號不是表格擁有者。
- [ ] 能說明 ORA-01653 發生時，已完成的交易與這次 INSERT 各會如何。
- [ ] 若 20M 上限改為「不限制」，風險是什麼？

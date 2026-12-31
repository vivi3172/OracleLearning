# 使用者、權限與角色

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P0** | 75 分鐘 | 18、19 | 需要 |

**先備章節**：[Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md)、[Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 說明 user 與 schema 的關係，以及 SYS、SYSTEM、SYSDBA 的差別。
- 正確建立使用者並授予最小權限。
- 理解 role 的運作，以及 `WITH ADMIN OPTION` 與 `WITH GRANT OPTION` 撤銷行為的差異。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| User | 使用者 | 可以登入的帳號 |
| Schema | 綱要 | 某個 user 擁有的所有物件 |
| Schema-only account | 純 schema 帳號 | 沒有驗證方式、不能直接登入，只用來存放物件 |
| System privilege | 系統權限 | 執行某類動作，如 `CREATE TABLE` |
| Object privilege | 物件權限 | 對特定物件的動作，如 `SELECT ON hr.emp` |
| Schema privilege | 綱要權限 | 對整個 schema 的動作，23ai 新增 |
| Role | 角色 | 一組權限的集合 |
| SYSDBA / SYSOPER | 管理權限 | 可在資料庫未開啟時登入並啟停 |
| Password file | 密碼檔 | 遠端 SYSDBA 驗證用 |
| Least privilege | 最小權限原則 | 只給完成工作所需的權限 |

## 3. 基本觀念

### User 與 Schema

建立 user 時，Oracle 同時有了同名 schema。沒有任何物件時 schema 是空的，但概念上存在。MSSQL 的 schema 可獨立建立並轉移擁有者，Oracle 不行。

`LAB.EMPLOYEES` 就是「LAB 這個 user 擁有的 EMPLOYEES 表」。所以 `DROP USER lab CASCADE` 會刪掉所有資料。

### 特殊帳號與管理權限

| 名稱 | 類型 | 用途 |
|---|---|---|
| `SYS` | 使用者 | 擁有資料字典。**不應在其中建立自己的物件** |
| `SYSTEM` | 使用者 | 一般管理工作，具有 `DBA` role |
| `SYSDBA` | 管理權限 | 啟停、建立資料庫、復原。登入後身分是 `SYS` |
| `SYSOPER` | 管理權限 | 只能啟停與基本維運。登入後身分是 `PUBLIC`，看不到使用者資料 |
| `SYSBACKUP`、`SYSDG`、`SYSKM` | 管理權限 | 備份、Data Guard、金鑰管理的職責分離 |
| `DBA` | Role | 一大組系統權限，但**不含啟停資料庫** |

SYSDBA 不是 role，不能出現在 `SESSION_ROLES`。它的驗證在資料庫**外部**（OS 群組或密碼檔），因此資料庫關閉時仍能登入。

## 4. 運作原理

### 權限來源

使用者擁有的權限等於：直接授予 ＋ 透過 role 取得（含巢狀 role）＋ 授予 `PUBLIC` 的權限。

### 生效時間

- 直接授予的權限：**立即生效**。
- 透過 role 授予：使用者要重新登入，或執行 `SET ROLE`。

### 撤銷的連鎖效應

| | `WITH ADMIN OPTION` | `WITH GRANT OPTION` |
|---|---|---|
| 適用 | 系統權限、role | 物件權限 |
| A 給 B、B 給 C，撤銷 B | C **保留** | C **一併失去** |

### 限制

- Definer's rights 程式不承認 role 權限，見 [Stored Program Units](../03-PLSQL/02-Stored-Program-Units.md)。
- 建立 view 時，底層物件權限也必須是直接授予。

## 5. 架構圖

```mermaid
flowchart LR
    P1["System privilege<br/>CREATE SESSION"] --> R1["Role app_read"]
    P2["Object privilege<br/>SELECT ON lab.orders"] --> R1
    P3["Object privilege<br/>INSERT、UPDATE"] --> R2["Role app_write"]
    R1 --> R2
    R1 --> U1["User report_user"]
    R2 --> U2["User app_user"]
    PF["Profile"] -. "密碼與資源限制" .-> U1
    PF -.-> U2
```

## 6. 實際操作

### 6-1 建立使用者並逐步給權限

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
CREATE USER app_user IDENTIFIED BY "Lab_Only_1234"
  DEFAULT TABLESPACE users TEMPORARY TABLESPACE temp QUOTA 10M ON users;
CONNECT app_user/Lab_Only_1234@//localhost/FREEPDB1
CONNECT / AS SYSDBA
ALTER SESSION SET CONTAINER = FREEPDB1;
GRANT CREATE SESSION TO app_user;
CONNECT app_user/Lab_Only_1234@//localhost/FREEPDB1
SHOW USER
SELECT COUNT(*) FROM lab.orders;
```

執行結果（實測）：

```text
User created.

ERROR:
ORA-01045: Login denied. User APP_USER does not have CREATE SESSION privilege.
Help: https://docs.oracle.com/error-help/db/ora-01045/

Warning: You are no longer connected to ORACLE.

Session altered.

Grant succeeded.

USER is "APP_USER"
SELECT COUNT(*) FROM lab.orders
                         *
ERROR at line 1:
ORA-00942: table or view "LAB"."ORDERS" does not exist
Help: https://docs.oracle.com/error-help/db/ora-00942/
```

### 6-2 用 role 授權

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
CREATE ROLE app_read;
CREATE ROLE app_write;
GRANT SELECT ON lab.orders TO app_read;
GRANT app_read TO app_write;
GRANT INSERT, UPDATE ON lab.orders TO app_write;
GRANT app_write TO app_user;
```

執行結果（實測）：

```text
Role created.

Role created.

Grant succeeded.

Grant succeeded.

Grant succeeded.

Grant succeeded.
```

> **[唯讀查詢]** 執行身分：`APP_USER @ FREEPDB1`

```sql
SELECT * FROM session_roles;
SELECT * FROM session_privs;
SELECT COUNT(*) FROM lab.orders;
```

執行結果（實測）：

```text
ROLE
----------------
APP_WRITE
APP_READ

2 rows selected.

PRIVILEGE
------------------------
CREATE SESSION

1 row selected.

  COUNT(*)
----------
    100000

1 row selected.
```

### 6-3 查某人有哪些權限

> **[唯讀查詢]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
COL grantee FORMAT a12
COL privilege FORMAT a16
COL granted_role FORMAT a14
SELECT grantee, granted_role, admin_option, default_role FROM dba_role_privs WHERE grantee IN ('APP_USER', 'APP_WRITE');
SELECT grantee, privilege, admin_option FROM dba_sys_privs WHERE grantee = 'APP_USER';
SELECT grantee, owner, table_name, privilege, grantable FROM dba_tab_privs WHERE grantee IN ('APP_READ', 'APP_WRITE', 'APP_USER');
```

執行結果（實測）：

```text
GRANTEE      GRANTED_ROLE   ADM DEF
------------ -------------- --- ---
APP_WRITE    APP_READ       NO  YES
APP_USER     APP_WRITE      NO  YES

2 rows selected.

GRANTEE      PRIVILEGE        ADM
------------ ---------------- ---
APP_USER     CREATE SESSION   NO

1 row selected.

GRANTEE      OWNER        TABLE_NAME           PRIVILEGE        GRA
------------ ------------ -------------------- ---------------- ---
APP_WRITE    LAB          ORDERS               INSERT           NO
APP_READ     LAB          ORDERS               SELECT           NO
APP_WRITE    LAB          ORDERS               UPDATE           NO

3 rows selected.
```

### 6-4 驗證 GRANT OPTION 的連鎖撤銷

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
CREATE USER u_b IDENTIFIED BY "Lab_Only_1234";
CREATE USER u_c IDENTIFIED BY "Lab_Only_1234";
GRANT CREATE SESSION TO u_b;
GRANT SELECT ON lab.departments TO u_b WITH GRANT OPTION;
CONNECT u_b/Lab_Only_1234@//localhost/FREEPDB1
GRANT SELECT ON lab.departments TO u_c;
CONNECT / AS SYSDBA
ALTER SESSION SET CONTAINER = FREEPDB1;
COL grantee FORMAT a10
SELECT grantee, grantor, privilege FROM dba_tab_privs WHERE table_name = 'DEPARTMENTS' AND owner = 'LAB';
REVOKE SELECT ON lab.departments FROM u_b;
SELECT grantee, grantor, privilege FROM dba_tab_privs WHERE table_name = 'DEPARTMENTS' AND owner = 'LAB';
DROP USER u_b;
DROP USER u_c;
```

執行結果（實測）：

```text
User created.

User created.

Grant succeeded.

Grant succeeded.

Grant succeeded.

Session altered.

GRANTEE    GRANTOR    PRIVILEGE
---------- ---------- ------------------------
U_B        LAB        SELECT
U_C        U_B        SELECT

2 rows selected.

Revoke succeeded.

no rows selected

User dropped.

User dropped.
```

### 6-5 23ai／26ai：schema privilege

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
GRANT SELECT ANY TABLE ON SCHEMA lab TO app_read;
SELECT grantee, privilege, schema FROM dba_schema_privs WHERE grantee = 'APP_READ';
REVOKE SELECT ANY TABLE ON SCHEMA lab FROM app_read;
```

執行結果（實測）：

```text
Grant succeeded.

GRANTEE        PRIVILEGE                SCHEMA
-------------- ------------------------ ----------
APP_READ       SELECT ANY TABLE         LAB

1 row selected.

Revoke succeeded.
```

### 6-6 誰有 SYSDBA

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
SELECT username, sysdba, sysoper, sysbackup, sysdg, account_status FROM v$pwfile_users;
```

執行結果（實測）：

```text
USERNAME       SYSDB SYSOP SYSBA SYSDG ACCOUNT_STATUS
-------------- ----- ----- ----- ----- ------------------------------
SYS            TRUE  TRUE  FALSE FALSE OPEN

1 row selected.
```

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `IDENTIFIED BY` | 設定密碼。`NO AUTHENTICATION` 建立 schema-only 帳號 |
| `QUOTA` | 空間配額，與 `CREATE TABLE` 權限分開 |
| `ANY` 權限 | 如 `SELECT ANY TABLE`，作用於所有非 SYS 的 schema，應極少授予 |
| `SELECT` 與 `READ` | `SELECT` 還允許 `SELECT ... FOR UPDATE` 鎖列；`READ` 只能查詢。唯讀帳號應給 `READ` |
| `ON SCHEMA` | 23ai 起可對整個 schema 授權，**包含日後新增的表** |

## 8. 執行結果判讀

- **6-1**：第一次連線得到 ORA-01045，帳號存在但沒有 `CREATE SESSION`。有了登入權限後查別人的表得到 ORA-00942。舊版訊息是「表不存在」，刻意不透露物件是否存在；所以看到 ORA-00942 時，**權限不足與表不存在都有可能**。
- **6-2**：`SESSION_ROLES` 同時出現 `APP_WRITE` 與 `APP_READ`，因為 role 可以巢狀。
- **6-4**：撤銷 `U_B` 後，`U_C` 的權限也消失了。

## 9. 實務應用

典型應用系統分三類帳號：

| 帳號 | 權限 |
|---|---|
| Schema owner | 擁有物件，平時不登入，可設為 schema-only |
| 應用程式帳號 | 只有必要的 DML 權限 |
| 唯讀帳號 | `READ` 權限，供報表使用 |

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| 給 `CONNECT, RESOURCE, DBA` 最方便 | `DBA` 等於全部權限。`RESOURCE` 也不含 view 與空間配額 |
| `SYSTEM` 可以啟停資料庫 | 需要 SYSDBA 或 SYSOPER |
| 撤銷 role 後使用者立刻失去權限 | 目前 session 可能仍保留到重新登入 |
| 用 SYS 建立應用程式的表 | 會污染資料字典，也難以匯出 |

## 11. 風險與注意事項

- `DROP USER ... CASCADE` 是高風險操作：先查 `DBA_OBJECTS` 與 `DBA_SEGMENTS`，並用 Data Pump 匯出。
- `GRANT ... TO PUBLIC` 等於給所有人。
- 收回權限前，先確認有沒有程式依賴，避免 INVALID。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「as sysdba 進去」 | 使用管理權限登入，身分是 SYS |
| 「這個 role 沒有 default」 | 登入時不會自動啟用，要 `SET ROLE` |
| 「不要用 ANY 權限」 | 範圍過大 |

## 13. 重點摘要

- User 擁有 schema，兩者同名。
- 登入、建表、配額是三件獨立的事。
- 系統權限撤銷不連鎖，物件權限撤銷會連鎖。
- 應用程式使用專用帳號與 role。

## 14. 實作練習

1. 建立唯讀 role，使用 `READ` 權限，測試 `SELECT ... FOR UPDATE` 是否被拒絕。
2. 建立 schema-only 帳號，確認無法登入但能擁有表。

<details><summary>參考答案</summary>

1. `GRANT READ ON lab.orders TO ro_role;`，`FOR UPDATE` 會得到權限不足的錯誤。
2. `CREATE USER app_owner NO AUTHENTICATION;`，由具 `CREATE ANY TABLE` 的管理者建立 `app_owner` 的表。

</details>

## 15. 自我測驗

1. （觀念）SYSDBA 與 DBA role 有何不同？
2. （觀念）為什麼資料庫關閉時仍能以 SYSDBA 登入？
3. （情境）剛把 role 授予使用者，但對方說還是 ORA-00942，怎麼辦？
4. （情境）使用者有 `CREATE TABLE`，INSERT 時卻得到 ORA-01950，缺什麼？

<details><summary>答案與解析</summary>

1. SYSDBA 是管理權限，可啟停與復原資料庫；DBA role 是資料庫內的權限集合，要開啟後才有作用。
2. 驗證透過 OS 群組或密碼檔，不依賴資料字典。
3. 請對方重新登入，並確認該 role 是 default role，也確認連到正確的 PDB。
4. Tablespace 配額。

</details>

## 16. 延伸閱讀

- [Security Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/dbseg/index.html)
- [Security Guide (19c)](https://docs.oracle.com/en/database/oracle/oracle-database/19/dbseg/index.html)

---

上一章：[命名方法、Shared Server 與連線排錯](../07-Network/02-Naming-SharedServer-Troubleshooting.md) ｜ [回首頁](../README.md) ｜ 下一章：[Profile、資源限制與稽核](02-Profiles-and-Auditing.md)

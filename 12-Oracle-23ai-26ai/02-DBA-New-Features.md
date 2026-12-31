# DBA 必知的新功能

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P1** | 60 分鐘 | 大綱未列為獨立單元 | 需要 |

**先備章節**：[Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md)、[使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md)、[19c／23ai／26ai 版本差異](01-Version-Comparison.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 認識日常管理會直接遇到的 23ai／26ai 新功能。
- 實際操作 `IF EXISTS`、`BOOLEAN`、`DB_DEVELOPER_ROLE`、SQL Firewall 等功能。
- 說明 lock-free reservation 與 Priority Transactions 解決什麼問題。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| Schema privilege | 綱要權限 | 一次授權整個 schema |
| `DB_DEVELOPER_ROLE` | 開發者角色 | 預先組好的開發權限，用來取代 `RESOURCE` 等舊做法 |
| SQL Firewall | SQL 防火牆 | 學習正常 SQL 後，記錄或阻擋其他 SQL |
| Lock-free reservation | 無鎖預留 | 數值欄位加減時不互相阻擋 |
| Priority Transactions | 優先交易 | 低優先交易擋住高優先交易太久時自動回復 |
| Read-only user | 唯讀使用者 | 使用者整體設為唯讀 |
| True Cache | — | 自動維護的唯讀記憶體快取 instance |
| Use case domain | 用途網域 | 為欄位定義可重用的格式與檢查 |

## 3. 基本觀念

| 功能 | 以前的痛點 |
|---|---|
| `IF NOT EXISTS` | 腳本要自己處理 ORA-00955、ORA-00942 |
| Schema privilege | 新增一張表就要重新授權一次 |
| `DB_DEVELOPER_ROLE` | 開發者權限不足就給 `DBA` |
| Lock-free reservation | 庫存、餘額等熱點列互相等待 |
| Priority Transactions | 需要 DBA 半夜手動 kill blocker |
| SQL Firewall | SQL injection 使用合法帳號，權限擋不住 |

## 4. 運作原理

### SQL Firewall

在資料庫**核心內**執行，不論從哪裡連線都檢查：擷取（capture）→ 產生允許清單（allow-list）→ 啟用（觀察或阻擋）。允許清單包含正常 SQL 與連線來源，如 IP、OS 使用者、程式名稱。

### Lock-free reservation

`RESERVABLE` 欄位的加減先記到 journal 表，列本身不上鎖，提交時才真正更新。交易期間以 `CHECK` 條件保證不會超賣。只適用於 `欄位 = 欄位 ± 數值` 的更新。

### Priority Transactions

交易設定 `HIGH`、`MEDIUM`、`LOW`。高優先交易等待列鎖超過設定秒數，自動回復優先度較低的阻擋者。

## 5. 流程圖

```mermaid
flowchart LR
    A["建立 capture"] --> B["應用程式正常執行<br/>收集 SQL 與連線來源"]
    B --> C["停止並檢視"]
    C --> D["產生 allow-list"]
    D --> E["啟用：block = FALSE<br/>只記錄違規"]
    E --> F["確認沒有誤判<br/>block = TRUE"]
```

## 6. 實際操作

### 6-1 便利語法

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
CREATE TABLE IF NOT EXISTS t_new (
  id        NUMBER PRIMARY KEY,
  name      VARCHAR2(20),
  is_active BOOLEAN DEFAULT TRUE
);
CREATE TABLE IF NOT EXISTS t_new (id NUMBER);
INSERT INTO t_new VALUES (1, 'A', TRUE), (2, 'B', FALSE), (3, 'C', NULL);
COMMIT;
SELECT * FROM t_new WHERE is_active;
SELECT SYSDATE AS today;
SELECT status, COUNT(*) AS cnt FROM orders GROUP BY ALL;
DROP TABLE IF EXISTS t_new PURGE;
DROP TABLE IF EXISTS t_new PURGE;
```

執行結果（實測）：

```text
Table created.

Table created.

3 rows created.

Commit complete.

        ID NAME                 IS_ACTIVE
---------- -------------------- -----------
         1 A                    TRUE

1 row selected.

TODAY
------------------
31-DEC-26

1 row selected.

STATU        CNT
----- ----------
DONE       99900
ERROR        100

2 rows selected.

Table dropped.

Table dropped.
```

### 6-2 DB_DEVELOPER_ROLE

> **[唯讀查詢]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
SELECT COUNT(*) AS priv_count FROM dba_sys_privs WHERE grantee = 'DB_DEVELOPER_ROLE';
SELECT privilege FROM dba_sys_privs WHERE grantee = 'DB_DEVELOPER_ROLE' ORDER BY 1 FETCH FIRST 8 ROWS ONLY;
```

執行結果（實測）：

```text
PRIV_COUNT
----------
        14

1 row selected.

PRIVILEGE
------------------------
CREATE ASSERTION
CREATE CUBE
CREATE CUBE BUILD PROCES
S

CREATE CUBE DIMENSION
CREATE DIMENSION
CREATE DOMAIN
CREATE JOB
CREATE MINING MODEL

8 rows selected.
```

### 6-3 唯讀使用者

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
CREATE USER ro_user IDENTIFIED BY "Lab_Only_1234" QUOTA 5M ON users;
GRANT CREATE SESSION, CREATE TABLE TO ro_user;
GRANT SELECT, UPDATE ON lab.departments TO ro_user;
ALTER USER ro_user READ ONLY;
CONNECT ro_user/Lab_Only_1234@//localhost/FREEPDB1
SELECT COUNT(*) FROM lab.departments;
UPDATE lab.departments SET dept_name = 'X' WHERE dept_id = 10;
```

執行結果（實測）：

```text
User created.

Grant succeeded.

Grant succeeded.

User altered.

  COUNT(*)
----------
         4

1 row selected.

UPDATE lab.departments SET dept_name = 'X' WHERE dept_id = 10
           *
ERROR at line 1:
ORA-28194: Can perform read operations only
Help: https://docs.oracle.com/error-help/db/ora-28194/
```

### 6-4 Lock-free reservation

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
CREATE TABLE stock (
  item_id NUMBER PRIMARY KEY,
  qty     NUMBER RESERVABLE CONSTRAINT ck_qty CHECK (qty >= 0)
);
INSERT INTO stock VALUES (1, 10);
COMMIT;
-- 主交易先扣 6，不提交；再用獨立交易模擬另一個使用者
UPDATE stock SET qty = qty - 6 WHERE item_id = 1;
CREATE OR REPLACE PROCEDURE other_user(p_n NUMBER) IS
  PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
  UPDATE stock SET qty = qty - p_n WHERE item_id = 1;
  COMMIT;
END;
/
UPDATE stock SET qty = qty - 6 WHERE item_id = 1;
EXEC other_user(3)
EXEC other_user(3)
COMMIT;
SELECT * FROM stock;
```

執行結果（實測）：

```text
Table created.

1 row created.

Commit complete.

1 row updated.

Procedure created.

UPDATE stock SET qty = qty - 6 WHERE item_id = 1
*
ERROR at line 1:
ORA-02290: check constraint (LAB.CK_QTY) violated
Help: https://docs.oracle.com/error-help/db/ora-02290/

PL/SQL procedure successfully completed.

BEGIN other_user(3); END;

*
ERROR at line 1:
ORA-02290: check constraint (LAB.CK_QTY) violated
ORA-06512: at "LAB.OTHER_USER", line 4
ORA-06512: at line 1
Help: https://docs.oracle.com/error-help/db/ora-02290/

Commit complete.

   ITEM_ID        QTY
---------- ----------
         1          1

1 row selected.
```

### 6-5 SQL Firewall

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
GRANT SQL_FIREWALL_ADMIN TO system;
EXEC DBMS_SQL_FIREWALL.ENABLE
EXEC DBMS_SQL_FIREWALL.CREATE_CAPTURE(username => 'RO_USER', top_level_only => TRUE, start_capture => TRUE)
```

執行結果（實測）：

```text
Grant succeeded.

PL/SQL procedure successfully completed.

PL/SQL procedure successfully completed.
```

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
echo 'SELECT COUNT(*) FROM lab.departments;' | sqlplus -s ro_user/Lab_Only_1234@//localhost/FREEPDB1
```

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
EXEC DBMS_SQL_FIREWALL.STOP_CAPTURE('RO_USER')
EXEC DBMS_SQL_FIREWALL.GENERATE_ALLOW_LIST('RO_USER')
EXEC DBMS_SQL_FIREWALL.ENABLE_ALLOW_LIST(username => 'RO_USER', enforce => DBMS_SQL_FIREWALL.ENFORCE_ALL, block => TRUE)
COL sql_text FORMAT a60
SELECT sql_text FROM dba_sql_firewall_allowed_sql WHERE username = 'RO_USER' AND sql_text LIKE '%DEPART%';
```

執行結果（實測）：

```text
PL/SQL procedure successfully completed.

PL/SQL procedure successfully completed.

PL/SQL procedure successfully completed.

SQL_TEXT
------------------------------------------------------------
SELECT COUNT (*) FROM LAB.DEPARTMENTS

1 row selected.
```

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
sqlplus -s ro_user/Lab_Only_1234@//localhost/FREEPDB1 <<'EOF'
SELECT COUNT(*) FROM lab.departments;
SELECT * FROM lab.departments WHERE 1=1 OR 'a'='a';
EOF
```

執行結果（實測）：

```text
  COUNT(*)
----------
         4

SELECT * FROM lab.departments WHERE 1=1 OR 'a'='a'
                  *
ERROR at line 1:
ORA-47605: SQL Firewall violation
Help: https://docs.oracle.com/error-help/db/ora-47605/
```

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
EXEC DBMS_SQL_FIREWALL.FLUSH_LOGS
COL sql_text FORMAT a60
SELECT sql_text, firewall_action, cause FROM dba_sql_firewall_violations WHERE username = 'RO_USER' FETCH FIRST 3 ROWS ONLY;
```

執行結果（實測）：

```text
PL/SQL procedure successfully completed.

SQL_TEXT                                                     FIREWAL CAUSE
------------------------------------------------------------ ------- -----------------
SELECT * FROM LAB.DEPARTMENTS WHERE :"SYS_B_0"=:"SYS_B_1" OR Blocked SQL violation
 :"SYS_B_2"=:"SYS_B_3"

1 row selected.
```


### 6-6 Priority Transactions 相關參數

> **[唯讀查詢]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
SHOW PARAMETER priority_txns
```

執行結果（實測）：

```text
NAME                                 TYPE        VALUE
------------------------------------ ----------- ------------------------------
priority_txns_high_wait_target       integer     2147483647
priority_txns_medium_wait_target     integer     2147483647
priority_txns_mode                   string      ROLLBACK
```

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `RESERVABLE` | 啟用該數值欄位的無鎖預留，表格要有主鍵 |
| `enforce => ENFORCE_ALL` | 同時檢查 SQL 與連線來源，也可只檢查其中一項 |
| `block => FALSE` | 只記錄不阻擋，**導入初期必用** |
| `ALTER SESSION SET txn_priority` | 設定 session 的交易優先度 |

## 8. 執行結果判讀

- **6-1**：第二次 `CREATE TABLE IF NOT EXISTS` 顯示成功，但**不會比對結構**。同名而結構不同時，腳本不會提醒你。
- **6-4**：主交易預留 6 個後，想再扣 6 個會超過庫存，立即失敗；另一個交易仍能立即扣 3 個，不需等待。再扣 3 個則會超過剩餘的 1 個，同樣失敗，避免超賣。
- **6-5**：學習過的查詢正常執行；不在允許清單的查詢得到 ORA-47605。

## 9. 實務應用

- 部署腳本用 `IF NOT EXISTS`，但仍要另外檢查結構是否正確。
- SQL Firewall 適合 SQL 樣式固定的應用帳號，不適合 DBA 或自由查詢的報表帳號。
- 從 19c 來看，最先值得採用的是 schema privilege 與 unified auditing。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| `DB_DEVELOPER_ROLE` 可用在正式環境的應用帳號 | 這是開發用途，應用帳號要更小的權限 |
| SQL Firewall 開啟就安全 | 擷取期間必須涵蓋所有正常情境，包含月結 |
| 這些是課程重點 | 大綱沒有列出，屬加分內容 |

## 11. 風險與注意事項

- SQL Firewall 阻擋模式可能中斷正常業務，屬高風險操作，先觀察一段時間。
- Priority Transactions 會自動回復交易，應用程式要能處理。
- SQL Firewall 在 SE2 不提供，EE 要有 Database Vault 或 AVDF 授權。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「allow list」 | 允許執行的 SQL 清單 |
| 「reservable column」 | 無鎖預留欄位 |

## 13. 重點摘要

- 23ai 降低腳本與授權的麻煩。
- SQL Firewall：擷取、產生清單、觀察、阻擋。
- 使用前先看版本、授權與課程範圍。

## 14. 實作練習

1. 用 schema privilege 建立唯讀 role，新增一張表後，確認不需重新授權。

<details><summary>參考答案</summary>

1. `GRANT SELECT ANY TABLE ON SCHEMA lab TO ro_role;`

</details>

## 15. 自我測驗

1. （觀念）`IF NOT EXISTS` 的隱藏風險是什麼？
2. （情境）導入 SQL Firewall 後，月底報表突然失敗，為什麼？

<details><summary>答案與解析</summary>

1. 已存在但結構不同時不報錯。
2. 擷取期間沒有包含月底的 SQL。應先以 `block => FALSE` 運作足夠長的週期。

</details>

## 16. 延伸閱讀

- [New Features Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/nfcoa/index.html)
- [Security Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/dbseg/index.html)
- [SQL Language Reference (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/sqlrf/index.html)

---

上一章：[19c／23ai／26ai 版本差異](01-Version-Comparison.md) ｜ [回首頁](../README.md) ｜ 下一章：[AI Vector Search、JSON Duality 與 Property Graph](03-AI-Vector-JSON-Graph.md)

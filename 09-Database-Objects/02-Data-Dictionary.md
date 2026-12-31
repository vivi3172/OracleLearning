# 資料字典與動態效能視圖

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P0** | 60 分鐘 | 2、6 | 需要 |

**先備章節**：[Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 分辨 `USER_`、`ALL_`、`DBA_`、`CDB_`、`V$`、`GV$` 的範圍與來源。
- 不背 view 名稱，也能自己找到需要的 view。
- 建立一套自己的常用管理查詢。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| Data dictionary | 資料字典 | 描述資料庫本身的表格與 view |
| Base table | 基底表 | `SYS` 擁有的底層表，如 `OBJ$`、`TAB$` |
| Dynamic performance view | 動態效能視圖 | `V$` 開頭，反映記憶體與 control file 內容 |
| X$ table | 固定表 | `V$` 底層的記憶體結構，僅供 Oracle 內部使用 |
| `DICTIONARY` | — | 列出所有字典 view 的 view |

## 3. 基本觀念

Oracle 把管理資訊放在資料庫裡，用 SQL 就能查詢，相當於 MSSQL 的 `sys.*` 與 DMV。

| 前綴 | 範圍 | 需要權限 | 含 `OWNER` 欄 |
|---|---|---|---|
| `USER_` | 我擁有的物件 | 無 | 沒有 |
| `ALL_` | 我有權存取的物件 | 無 | 有 |
| `DBA_` | 目前 container 的所有物件 | DBA 或 `SELECT_CATALOG_ROLE` | 有 |
| `CDB_` | 所有開啟中 container 的物件 | 在 root 執行 | 有，另有 `CON_ID` |
| `V$` | 目前 instance 的即時狀態 | 同上 | — |
| `GV$` | RAC 所有 instance，多 `INST_ID` | 同上 | — |

## 4. 運作原理

| | 資料字典（`DBA_`） | 動態效能（`V$`） |
|---|---|---|
| 來源 | SYSTEM tablespace 裡的表 | SGA 與 control file |
| 命名 | 通常是複數，如 `DBA_TABLES` | 通常是單數，如 `V$SESSION` |
| 重啟後 | 保留 | 重新累計 |
| 何時可查 | 資料庫 OPEN | 部分在 NOMOUNT 或 MOUNT 即可 |
| 即時性 | `NUM_ROWS` 等欄位來自統計資訊，可能過期 | 即時 |

直接修改字典底層表會毀損資料庫。DDL 才是修改它的正確方式。

## 5. 範圍圖

```mermaid
flowchart TB
    CDB["CDB_ ：所有 container"] --> DBA["DBA_ ：目前 container 全部"]
    DBA --> ALL["ALL_ ：我能存取的"]
    ALL --> USER["USER_ ：我擁有的"]
    GV["GV$ ：RAC 所有 instance"] --> V["V$ ：目前 instance"]
```

## 6. 實際操作

### 6-1 找出需要的 view

> **[唯讀查詢]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
COL table_name FORMAT a26
COL comments FORMAT a80
SELECT table_name, comments FROM dictionary
WHERE  table_name LIKE 'DBA%QUOTA%' OR table_name = 'DBA_FREE_SPACE';
```

執行結果（實測）：

```text
TABLE_NAME                 COMMENTS
-------------------------- --------------------------------------------------------------------------------
DBA_TS_QUOTAS              Tablespace quotas for all users
DBA_FREE_SPACE             Free extents in all tablespaces

2 rows selected.
```

### 6-2 同一件事，不同範圍

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
SELECT (SELECT COUNT(*) FROM user_tables) AS user_t,
       (SELECT COUNT(*) FROM all_tables)  AS all_t,
       (SELECT COUNT(*) FROM dba_tables)  AS dba_t
FROM   dual;
```

執行結果（實測）：

```text
    USER_T      ALL_T      DBA_T
---------- ---------- ----------
         4        254       2578

1 row selected.
```

### 6-3 物件與狀態

> **[唯讀查詢]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
SELECT owner, object_type, COUNT(*) AS cnt, SUM(CASE status WHEN 'INVALID' THEN 1 ELSE 0 END) AS invalid
FROM   dba_objects WHERE owner = 'LAB' GROUP BY owner, object_type ORDER BY 2;
```

執行結果（實測）：

```text
OWNER        OBJECT_TYPE                    CNT    INVALID
------------ ----------------------- ---------- ----------
LAB          INDEX                            3          0
LAB          TABLE                            4          0

2 rows selected.
```

### 6-4 Session 概況

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
SELECT con_id, status, type, COUNT(*) FROM v$session GROUP BY con_id, status, type ORDER BY 1, 3;
SELECT resource_name, current_utilization, max_utilization, limit_value
FROM   v$resource_limit WHERE resource_name IN ('processes', 'sessions');
```

執行結果（實測）：

```text
    CON_ID STATUS   TYPE         COUNT(*)
---------- -------- ---------- ----------
         0 ACTIVE   BACKGROUND         94
         1 ACTIVE   USER                3

2 rows selected.

RESOURCE_NAME
--------------------------------------------------------------------------------------------------------------------------------
CURRENT_UTILIZATION MAX_UTILIZATION LIMIT_VALU
------------------- --------------- ----------
processes
                104             106        200

sessions
                132             135        322

2 rows selected.
```

### 6-5 NUM_ROWS 不是即時值

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
CREATE TABLE t_stat AS SELECT * FROM employees;
DELETE FROM t_stat;
SELECT num_rows, last_analyzed FROM user_tables WHERE table_name = 'T_STAT';
SELECT COUNT(*) FROM t_stat;
DROP TABLE t_stat PURGE;
```

執行結果（實測）：

```text
Table created.

6 rows deleted.

  NUM_ROWS LAST_ANALYZED
---------- ------------------
         6 31-DEC-26

1 row selected.

  COUNT(*)
----------
         0

1 row selected.

Table dropped.
```

### 6-6 常用管理查詢索引

| 想知道 | View |
|---|---|
| Instance、資料庫狀態 | `V$INSTANCE`、`V$DATABASE`、`V$PDBS` |
| 參數 | `V$PARAMETER`、`V$SPPARAMETER` |
| 檔案 | `DBA_DATA_FILES`、`DBA_TEMP_FILES`、`V$LOGFILE`、`V$CONTROLFILE` |
| 空間 | `DBA_FREE_SPACE`、`DBA_SEGMENTS`、`V$RECOVERY_FILE_DEST` |
| 使用者與權限 | `DBA_USERS`、`DBA_ROLE_PRIVS`、`DBA_SYS_PRIVS`、`DBA_TAB_PRIVS` |
| 連線與鎖 | `V$SESSION`、`V$PROCESS`、`V$LOCK`、`V$TRANSACTION` |
| SQL | `V$SQL`、`V$SQL_PLAN`、`V$SQL_MONITOR` |
| 備份 | `V$RMAN_BACKUP_JOB_DETAILS`、`V$BACKUP_SET` |
| 排程與自動工作 | `DBA_SCHEDULER_JOBS`、`DBA_AUTOTASK_CLIENT` |
| 警告訊息 | `V$DIAG_ALERT_EXT`、`DBA_OUTSTANDING_ALERTS` |

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `DESC view名稱` | 顯示欄位，SQL\*Plus 指令 |
| `DICTIONARY`、`DICT_COLUMNS` | 查 view 與欄位說明 |
| `V$FIXED_TABLE` | 列出所有 `V$`、`GV$`、`X$` |

## 8. 執行結果判讀

- **6-2**：三個數字由小到大，反映範圍不同。
- **6-4**：`MAX_UTILIZATION` 接近 `LIMIT_VALUE`，代表曾經快達到上限，應評估提高 `PROCESSES`。
- **6-5**：`NUM_ROWS` 是 6，實際是 0。需要準確數量時用 `COUNT(*)`。

## 9. 實務應用

接手陌生資料庫，依序查：版本 → CDB 與 PDB → 檔案位置 → 空間 → 備份 → 使用者 → INVALID 物件。這就是 [Lab 01](../15-Labs/Lab-01-Explore-Architecture.md)的內容。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| `WHERE table_name = 'employees'` 查不到就是不存在 | 名稱以大寫存放 |
| `DBA_USERS` 看得到所有 PDB 的使用者 | 只有目前 container |
| 查 `V$` 不會有負擔 | 某些 view 查詢成本高，不要每秒輪詢 |

## 11. 風險與注意事項

- 絕不可直接 `UPDATE` 或 `DELETE` `SYS` 的底層表。
- 給開發人員查詢能力時，授予 `SELECT_CATALOG_ROLE` 仍偏大，可只授權特定 view。
- `DBA_HIST_` 開頭的 view 屬於 AWR，使用需要 Diagnostics Pack 授權。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「v dollar session」 | `V$SESSION` |
| 「查 dba 下底線 users」 | `DBA_USERS` |
| 「G V dollar」 | RAC 全域 view |

## 13. 重點摘要

- `USER_` ⊂ `ALL_` ⊂ `DBA_` ⊂ `CDB_`。
- `DBA_` 來自字典表，`V$` 來自記憶體與 control file。
- 忘記名稱就查 `DICTIONARY`。

## 14. 實作練習

1. 找出名稱包含 `TABLESPACE` 的字典 view。
2. 查出目前 PDB 內最大的 5 個 segment。

<details><summary>參考答案</summary>

2. `SELECT owner, segment_name, bytes/1024/1024 mb FROM dba_segments ORDER BY bytes DESC FETCH FIRST 5 ROWS ONLY;`

</details>

## 15. 自我測驗

1. （觀念）NOMOUNT 狀態下，`V$INSTANCE` 與 `DBA_USERS` 哪個可以查？為什麼？
2. （情境）在 root 查 `CDB_USERS` 看不到某個 PDB 的帳號，可能原因？

<details><summary>答案與解析</summary>

1. `V$INSTANCE`，它來自 SGA；`DBA_USERS` 需要開啟 SYSTEM datafile。
2. 該 PDB 沒有開啟，或目前使用者沒有查看該 container 的權限。

</details>

## 16. 延伸閱讀

- [Database Reference (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/refrn/index.html)：所有 view 與參數的定義
- [Database Concepts (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/cncpt/index.html)：Data Dictionary and Dynamic Performance Views

---

上一章：[資料庫物件](01-Schema-Objects.md) ｜ [回首頁](../README.md) ｜ 下一章：[安裝、DBCA 與手動建庫](../10-Administration/01-Install-DBCA-CreateDatabase.md)

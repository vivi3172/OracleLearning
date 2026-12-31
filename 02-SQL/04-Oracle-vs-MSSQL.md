# Oracle 與 MSSQL 差異比較

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P0** | 45 分鐘 | 1 | 不需要 |

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 把 MSSQL 經驗轉成 Oracle 觀念，找出「看起來一樣、實際上不同」的地方。
- 遇到不熟的 Oracle 功能時，能先找到最接近的 MSSQL 概念，再記住差異。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| RCSI | Read Committed Snapshot Isolation | MSSQL 選用的行版本讀取，接近 Oracle 的預設行為 |
| Recovery model | 復原模式 | MSSQL 決定 log 如何保留的設定 |
| Filegroup | 檔案群組 | MSSQL 資料檔的邏輯分組，接近 tablespace |
| Autocommit | 自動提交 | 每句執行後自動 COMMIT |
| PDB | 可插拔資料庫 | Oracle 中最接近 MSSQL database 的單位 |

## 3. 基本觀念：架構對照

| 觀念 | MSSQL | Oracle | 關鍵差異 |
|---|---|---|---|
| Instance | 一個 instance 管理多個 database | 一個 instance 開啟**一個** database（CDB） | RAC 是多個 instance 開啟同一個 database |
| 多個獨立資料庫 | 使用者資料庫 | [PDB](../05-Multitenant/01-CDB-PDB-Architecture.md) | 最接近 MSSQL database 的是 PDB，不是 Oracle database |
| 系統資料庫 `master` | 登入與系統資訊 | `CDB$ROOT` 與 data dictionary | |
| `model` | 新資料庫範本 | `PDB$SEED` | `PDB$SEED` 唯讀，不能自行修改 |
| `tempdb` | 全 instance 共用 | TEMP tablespace，每個 PDB 可有自己的 | |
| `msdb` 與 SQL Agent | 排程 | `DBMS_SCHEDULER` | |
| 程序模型 | 單一程序、多執行緒 | Linux 上預設多程序 | |
| Filegroup | 資料檔的邏輯分組 | [Tablespace](../06-Storage/01-Tablespace-and-Datafile.md) | |
| Page（8 KB 固定） | 最小 I/O 單位 | Data block（預設 8 KB，可選 2～32 KB） | |
| Extent（固定 64 KB） | 8 個 page | 大小可變，系統自動決定 | |
| Buffer Pool | 資料快取 | Database Buffer Cache | |
| Plan Cache | 執行計畫快取 | Shared Pool 的 Library Cache | |

## 4. 運作原理

### 登入、使用者與 schema

| MSSQL | Oracle |
|---|---|
| Login（伺服器層）＋ User（資料庫層） | 只有 User，沒有分兩層。CDB 有 common user，PDB 有 local user |
| Schema 可獨立建立，與 user 分離 | **建立 user 就等於建立同名 schema** |
| `dbo` 預設 schema | 沒有對應，物件屬於建立者 |
| `sa` | `SYS`（擁有資料字典）與 `SYSTEM`（日常管理） |
| `sysadmin` 角色 | `SYSDBA` 管理權限 |
| `EXECUTE AS` | Definer's rights 與 invoker's rights |

### 交易與鎖定

| 行為 | MSSQL 預設 | Oracle 預設 |
|---|---|---|
| 自動提交 | 是 | 否（單句 DML 需要 COMMIT） |
| `BEGIN TRAN` | 需要 | 不需要，第一句 DML 自動開始 |
| 讀取被修改的列 | 等待（未開 RCSI 時） | 讀到舊版本，不等待 |
| 髒讀 | `NOLOCK` 可以 | 不支援 |
| Lock escalation | 有 | 沒有 |
| DDL 可 rollback | 可以 | 不行，DDL 會自動提交 |
| Deadlock 犧牲者 | 整個交易被回復 | 只回復該敘述 |
| 舊版本存放處 | `tempdb` version store | UNDO tablespace |

### 日誌與還原

| MSSQL | Oracle |
|---|---|
| Recovery model：SIMPLE | NOARCHIVELOG（概念相近） |
| Recovery model：FULL | ARCHIVELOG |
| Transaction log 要做 log backup 才能截斷 | Redo log 循環使用，由 ARCn 自動封存 |
| `BACKUP DATABASE` | RMAN `BACKUP DATABASE` |
| Differential backup | Incremental level 1 **cumulative** |
| `RESTORE ... WITH NORECOVERY` | `RESTORE DATABASE` |
| `RESTORE ... WITH RECOVERY` | `RECOVER DATABASE` 後 `OPEN` |
| Always On 可用性群組 | Data Guard |
| FCI（共用儲存） | 較接近 RAC One Node 或 SEHA。RAC 是多節點同時讀寫，MSSQL 沒有直接對應 |

## 5. 架構圖

```mermaid
flowchart LR
    subgraph MSSQL
        M1["Transaction Log（.ldf）<br/>同時負責 redo 與 undo"] --> M2["Log Backup<br/>產生 .trn"]
    end
    subgraph Oracle
        O1["Online Redo Log<br/>重做"] --> O2["Archived Redo Log<br/>自動封存"]
        O3["UNDO tablespace<br/>回復與讀取一致性"]
    end
```

## 6. 實際操作

親眼看到三個最重要的差異。

### 6-1 DDL 會自動提交

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
CREATE TABLE t_ddl (id NUMBER);
INSERT INTO t_ddl VALUES (1);
CREATE TABLE t_other (id NUMBER);
ROLLBACK;
SELECT COUNT(*) AS rows_after_rollback FROM t_ddl;
```

執行結果（實測）：

```text
Table created.

1 row created.

Table created.

Rollback complete.

ROWS_AFTER_ROLLBACK
-------------------
                  1

1 row selected.
```

### 6-2 空字串就是 NULL

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
SELECT NVL('', '這是 NULL') AS empty_string, LENGTH('') AS len FROM dual;
```

執行結果（實測）：

```text
EMPTY_STRIN        LEN
----------- ----------
這是 NULL

1 row selected.
```

### 6-3 DATE 包含時間

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
SELECT TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS now, TO_CHAR(TRUNC(SYSDATE), 'YYYY-MM-DD HH24:MI:SS') AS today FROM dual;
```

執行結果（實測）：

```text
NOW                 TODAY
------------------- -------------------
2026-12-31 03:33:39 2026-12-31 00:00:00

1 row selected.
```


## 7. 指令解析：語法對照

| 用途 | T-SQL | Oracle |
|---|---|---|
| 前 N 筆 | `SELECT TOP 5` | `FETCH FIRST 5 ROWS ONLY` |
| 字串連接 | `a + b` | `a \|\| b` |
| NULL 取代 | `ISNULL(a, 0)` | `NVL(a, 0)` |
| 目前時間 | `GETDATE()` | `SYSDATE`、`SYSTIMESTAMP` |
| 加一天 | `DATEADD(day, 1, d)` | `d + 1` |
| 日期差（天） | `DATEDIFF(day, a, b)` | `TRUNC(b) - TRUNC(a)` |
| 日期轉字串 | `CONVERT(varchar, d, 23)` | `TO_CHAR(d, 'YYYY-MM-DD')` |
| 子字串 | `SUBSTRING(s, 1, 3)` | `SUBSTR(s, 1, 3)` |
| 字串長度 | `LEN(s)` | `LENGTH(s)`（計入尾端空白） |
| 自動編號 | `IDENTITY(1,1)` | `GENERATED ALWAYS AS IDENTITY` 或 sequence |
| 查詢建表 | `SELECT * INTO new FROM t` | `CREATE TABLE new AS SELECT * FROM t` |
| 暫存表 | `#tmp` | Global／Private Temporary Table |
| 變數 | `DECLARE @x INT = 1` | `DECLARE x NUMBER := 1;` |
| 印出訊息 | `PRINT 'x'` | `DBMS_OUTPUT.PUT_LINE('x')` |
| 批次結束 | `GO` | `/`（執行 buffer 內的敘述） |
| 錯誤處理 | `TRY...CATCH` | `EXCEPTION WHEN ...` |
| 差集 | `EXCEPT` | `MINUS`（21c 起也支援 `EXCEPT`） |
| 執行程序 | `EXEC p` | `EXEC p`（SQL\*Plus）或 `BEGIN p; END;` |

> 26ai 文件在 RU 23.26.1 列出 `DATEDIFF`、在 RU 23.26.3 列出 `DATEADD` 函數支援。19c 沒有，撰寫跨版本腳本時不要使用。

## 8. 執行結果判讀

- **6-1**：`ROLLBACK` 之後資料仍有 1 筆。第二個 `CREATE TABLE` 執行前已把 INSERT 提交。在 MSSQL 的明確交易中，INSERT 與 CREATE 都會被回復。
- **6-2**：空字串被當成 NULL，長度也是 NULL，不是 0。
- **6-3**：`TRUNC` 把時間歸零，常用於只比較日期。

## 9. 實務應用：管理操作對照

| 工作 | MSSQL | Oracle |
|---|---|---|
| 主要工具 | SSMS、`sqlcmd` | SQL\*Plus、SQLcl、SQL Developer、Toad |
| 查 session | `sp_who2`、`sys.dm_exec_sessions` | `V$SESSION` |
| 等待分析 | `sys.dm_os_wait_stats` | `V$SESSION_WAIT`、`V$SYSTEM_EVENT`、ASH |
| 系統目錄 | `sys.objects` | `DBA_OBJECTS` |
| 錯誤紀錄 | ERRORLOG | Alert log |
| 設定參數 | `sp_configure` | `ALTER SYSTEM SET`、SPFILE |
| 效能歷程 | Query Store | AWR（EE 需 Diagnostics Pack 授權） |
| 匯出匯入 | BACPAC、`bcp` | Data Pump、SQL\*Loader |
| 更新統計 | `UPDATE STATISTICS` | `DBMS_STATS` |
| 停止服務 | Windows 服務 | `SHUTDOWN`，與 listener 分開管理 |

## 10. 常見錯誤與迷思

1. DML 後忘記 `COMMIT`，擋住其他人。
2. 以為 DDL 可以 rollback。
3. 把空字串當成有值，Oracle 視為 NULL。
4. 把 Oracle 的 database 當成 MSSQL 的 database。
5. 把 `DROP USER ... CASCADE` 想成只刪登入帳號，實際上會**刪掉該 schema 所有物件**。
6. `EXEC` 只是 SQL\*Plus 指令，程式碼裡不能用。
7. `VARCHAR2(n)` 預設多為 byte。
8. 物件名稱預設轉大寫，雙引號會使其區分大小寫。
9. PL/SQL 裡不能直接寫 `SELECT` 輸出結果集，要 `SELECT INTO` 或使用 cursor。
10. 忘記檢查目前在哪個 container，就對 `CDB$ROOT` 執行了操作。

## 11. 風險與注意事項

- 把 T-SQL 腳本直接改寫到 Oracle 時，**交易邊界**是最大風險：含 DDL 的部署腳本無法整批 rollback，必須另外準備回復腳本。
- Oracle 連線預設不自動提交，但許多工具與驅動程式（如 JDBC）預設會自動提交。先確認工具設定。
- 不要在 `CDB$ROOT` 建立應用程式物件。

## 12. 課堂常見用語

| 老師可能說 | 用 MSSQL 理解 |
|---|---|
| 「開一個 PDB 給他」 | 建立一個新的 database |
| 「這個 schema 的 owner」 | 物件擁有者，也就是那個 user |
| 「看 alert log」 | 看 ERRORLOG |
| 「switch logfile」 | 沒有直接對應，換到下一組 redo log |

## 13. 重點摘要

- PDB 對應 MSSQL database；Oracle database 對應整個 CDB。
- User 等於 schema。
- 讀寫互不阻擋、DML 要手動 COMMIT、DDL 自動 COMMIT。
- MSSQL 的 transaction log 一肩扛起 redo 與 undo，Oracle 分開。

## 14. 實作練習

1. 把下列 T-SQL 改寫成 Oracle：`SELECT TOP 3 emp_name, ISNULL(dept_id, 0) FROM employees WHERE hire_date >= DATEADD(year, -5, GETDATE()) ORDER BY hire_date DESC`

<details><summary>參考答案</summary>

```text
SELECT emp_name, NVL(dept_id, 0)
FROM   employees
WHERE  hire_date >= ADD_MONTHS(SYSDATE, -60)
ORDER  BY hire_date DESC
FETCH  FIRST 3 ROWS ONLY;
```

</details>

## 15. 自我測驗

1. 你要在 Oracle 建立三個彼此隔離的應用系統資料庫，應該建三個 instance、三個 PDB 還是三個 tablespace？
2. MSSQL 的 transaction log 同時負責哪兩件事？Oracle 分別由誰負責？

<details><summary>答案與解析</summary>

1. 一般選三個 PDB：各自有獨立的使用者與 tablespace，共用一個 instance 的記憶體與背景程序。Tablespace 只是儲存單位，不提供使用者隔離。超過 3 個使用者建立的 PDB 時，要注意 Multitenant 選項授權。
2. Redo 與 undo。Oracle 由 redo log 負責重做，由 UNDO tablespace 負責回復與讀取一致性。

</details>

## 16. 延伸閱讀

- [Database Concepts (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/cncpt/index.html)
- [易混淆概念總整理](../13-Glossary/Common-Confusions.md)
- [Microsoft SQL Server 技術文件](https://learn.microsoft.com/sql/sql-server/)

---

上一章：[Constraint、Index 與 Execution Plan](03-Constraints-Indexes-Execution-Plans.md) ｜ [回首頁](../README.md) ｜ 下一章：[PL/SQL 基礎](../03-PLSQL/01-PLSQL-Fundamentals.md)

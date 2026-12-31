# 資料載入與傳輸

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P0** | 90 分鐘 | 22、23、24、25 | 需要 |

**先備章節**：[Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md)、[使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 依情境選擇 SQL\*Loader、external table、Data Pump 或 transportable tablespace。
- 完成一次 CSV 載入、一次 schema 匯出與改名匯入。
- 說明 directory object 是什麼，為什麼 dump 檔總是在伺服器上。
- 對應課程四個單元：載入與傳輸資料介紹、載入資料、傳輸資料、使用外部表格載入與傳輸資料。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| SQL\*Loader | 資料載入工具 | 把文字檔匯入表格，指令是 `sqlldr` |
| Control file（SQL\*Loader） | 控制檔 | 描述資料檔格式。**與資料庫的 control file 無關** |
| Bad file / Discard file | 錯誤檔／捨棄檔 | 格式或約束錯誤的資料／不符合 WHEN 條件的資料 |
| Conventional / Direct path | 傳統／直接路徑 | 一般 INSERT／直接寫入 block |
| External table | 外部表 | 把檔案當成表格查詢，資料不進資料庫 |
| Data Pump | 資料幫浦 | `expdp`、`impdp`，伺服器端的邏輯匯出匯入 |
| Dump file | 傾印檔 | Data Pump 產生的二進位檔 |
| Directory object | 目錄物件 | 資料庫內指向 OS 目錄的別名 |
| Transportable tablespace（TTS） | 可傳輸表格空間 | 直接複製 datafile，只匯出中繼資料 |
| Master table | 主控表 | Data Pump 記錄作業狀態的表，可用來續傳 |

## 3. 基本觀念

| 需求 | 工具 | MSSQL 對應 |
|---|---|---|
| CSV 匯入 | SQL\*Loader 或 external table | `bcp`、`BULK INSERT` |
| 載入時要轉換、JOIN | External table | `OPENROWSET(BULK)` |
| Oracle 對 Oracle 搬物件 | Data Pump | BACPAC、匯出精靈 |
| 數 TB 的搬移 | TTS 或 PDB clone | 附加資料庫檔案 |
| 災難復原 | **RMAN** | `BACKUP DATABASE` |

Data Pump 是**邏輯**匯出，內容是某時間點的物件與資料，無法套用 redo 前滾，**不能取代 RMAN**。

## 4. 運作原理

### Directory object

Data Pump 與 external table 由**伺服器程序**讀寫檔案，所以要由 DBA 建立 directory object，把 OS 路徑登錄到資料庫，再授權 `READ`、`WRITE`。你在筆電執行 `expdp`，檔案仍產生在資料庫主機。

SQL\*Loader 則相反，由**用戶端**讀取檔案後送到資料庫。

### Data Pump 架構

`expdp` 只是用戶端，真正工作由資料庫內的 master process 與 worker process 執行。因此關閉終端機，作業仍持續執行，可用 `ATTACH` 重新連上查看。

### Conventional 與 direct path

| | Conventional | Direct |
|---|---|---|
| 方式 | 執行 INSERT，經過 Buffer Cache | 直接格式化 block，寫在 HWM 之後 |
| 速度 | 較慢 | 較快 |
| 觸發 INSERT trigger | 會 | 不會 |
| 檢查 FK 與 CHECK | 會 | 載入期間停用，之後要重新驗證 |
| 期間其他人 DML | 可以 | 表被鎖定 |

## 5. 架構圖

```mermaid
flowchart LR
    CSV["CSV 檔<br/>用戶端"] --> SL["SQL*Loader"] --> T["Table"]
    CSV2["CSV 檔<br/>伺服器目錄"] --> ET["External Table"] -- "INSERT ... SELECT" --> T
    T --> EX["expdp<br/>伺服器端執行"] --> DMP[("Dump file<br/>DIRECTORY")]
    DMP --> IM["impdp<br/>REMAP_SCHEMA"] --> T2["另一個 schema 或資料庫"]
```

## 6. 實際操作

### 6-1 準備資料與 directory

> **[環境異動]** 執行身分：`OS 使用者 oracle`

```bash
mkdir -p /tmp/lab/dp
cat > /tmp/lab/dp/emp.csv <<'EOF'
emp_id,emp_name,dept_id,salary,hire_date
201,Grace,10,61000,2025-03-01
202,Henry,20,55000,2025-06-15
203,Irene,99,70000,2025-07-01
204,Jack,30,abc,2025-08-01
205,Kate,30,48000,2025-09-10
EOF
```

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
CREATE OR REPLACE DIRECTORY lab_dir AS '/tmp/lab/dp';
GRANT READ, WRITE ON DIRECTORY lab_dir TO lab;
```

執行結果（實測）：

```text
Directory created.

Grant succeeded.
```

第 203 筆部門不存在，第 204 筆薪資不是數字，用來觀察錯誤處理。

### 6-2 SQL\*Loader

> **[環境異動]** 執行身分：`OS 使用者 oracle`

```bash
cd /tmp/lab/dp
cat > emp.ctl <<'EOF'
OPTIONS (SKIP=1, ERRORS=10)
LOAD DATA
INFILE 'emp.csv'
BADFILE 'emp.bad'
APPEND INTO TABLE employees
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
( emp_id, emp_name, dept_id, salary, hire_date DATE "YYYY-MM-DD" )
EOF
sqlldr lab/Lab_Only_1234@//localhost/FREEPDB1 control=emp.ctl log=emp.log | tail -6
echo "--- 錯誤紀錄"; grep -A2 '^Record' emp.log
echo "--- bad file"; cat emp.bad
```

執行結果（實測）：

```text
Table EMPLOYEES:
  3 Rows successfully loaded.

Check the log file:
  emp.log
for more information about the load.
--- 錯誤紀錄
Record 3: Rejected - Error on table EMPLOYEES.
ORA-02291: integrity constraint (LAB.FK_EMP_DEPT) violated - parent key not found
Help: https://docs.oracle.com/error-help/db/ora-02291/
--
Record 4: Rejected - Error on table EMPLOYEES, column SALARY.
ORA-01722: unable to convert string value containing 'a' to a number:
ORA-03302: (ORA-01722 details) invalid string value: abc
--- bad file
203,Irene,99,70000,2025-07-01
204,Jack,30,abc,2025-08-01
```

### 6-3 External table

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
CREATE TABLE emp_ext (
  emp_id NUMBER, emp_name VARCHAR2(30), dept_id NUMBER, salary VARCHAR2(20), hire_date DATE
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY lab_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE SKIP 1
    NOLOGFILE NOBADFILE
    FIELDS TERMINATED BY ',' MISSING FIELD VALUES ARE NULL
    ( emp_id, emp_name, dept_id, salary, hire_date CHAR DATE_FORMAT DATE MASK "YYYY-MM-DD" )
  )
  LOCATION ('emp.csv')
)
REJECT LIMIT UNLIMITED;
SELECT * FROM emp_ext;
-- 載入前就能用 SQL 檢查品質
SELECT e.emp_id, e.salary, d.dept_name
FROM   emp_ext e LEFT JOIN departments d ON d.dept_id = e.dept_id
WHERE  d.dept_id IS NULL OR NOT REGEXP_LIKE(e.salary, '^\d+$');
```

執行結果（實測）：

```text
Table created.

    EMP_ID EMP_NAME                          DEPT_ID SALARY               HIRE_DATE
---------- ------------------------------ ---------- -------------------- ------------------
       201 Grace                                  10 61000                01-MAR-25
       202 Henry                                  20 55000                15-JUN-25
       203 Irene                                  99 70000                01-JUL-25
       204 Jack                                   30 abc                  01-AUG-25
       205 Kate                                   30 48000                10-SEP-25

5 rows selected.

    EMP_ID SALARY               DEPT_NAME
---------- -------------------- ------------------------------
       203 70000
       204 abc                  FINANCE

2 rows selected.
```

### 6-4 匯出 schema

> **[環境異動]** 執行身分：`OS 使用者 oracle`

```bash
cd /tmp/lab/dp
cat > exp.par <<'EOF'
schemas=LAB
directory=LAB_DIR
dumpfile=lab_%U.dmp
logfile=lab_exp.log
exclude=STATISTICS
flashback_time=systimestamp
reuse_dumpfiles=yes
EOF
expdp system/Lab_Only_1234@//localhost/FREEPDB1 parfile=exp.par 2>&1 | grep -vE '^$|Copyright|Version|Connected'
```

執行結果（實測）：

```text
Export: Release 23.26.4.0.0 - Production on Thu Dec 31 03:15:50 2026
Starting "SYSTEM"."SYS_EXPORT_SCHEMA_01":  system/********@//localhost/FREEPDB1 parfile=exp.par
Processing object type SCHEMA_EXPORT/TABLE/TABLE_DATA
Processing object type SCHEMA_EXPORT/USER
Processing object type SCHEMA_EXPORT/SYSTEM_GRANT
Processing object type SCHEMA_EXPORT/ROLE_GRANT
Processing object type SCHEMA_EXPORT/DEFAULT_ROLE
Processing object type SCHEMA_EXPORT/TABLESPACE_QUOTA
Processing object type SCHEMA_EXPORT/PRE_SCHEMA/PROCACT_SCHEMA/LOGREP
Processing object type SCHEMA_EXPORT/TABLE/TABLE
Processing object type SCHEMA_EXPORT/TABLE/CONSTRAINT/CONSTRAINT
Processing object type SCHEMA_EXPORT/TABLE/CONSTRAINT/REF_CONSTRAINT
. . exported "LAB"."ORDERS"                                2.9 MB   99999 rows
. . exported "LAB"."EMPLOYEES"                             7.7 KB       9 rows
. . exported "LAB"."ACCOUNTS"                                6 KB       2 rows
. . exported "LAB"."DEPARTMENTS"                           5.6 KB       4 rows
Master table "SYSTEM"."SYS_EXPORT_SCHEMA_01" successfully loaded/unloaded
******************************************************************************
Dump file set for SYSTEM.SYS_EXPORT_SCHEMA_01 is:
  /tmp/lab/dp/lab_01.dmp
Job "SYSTEM"."SYS_EXPORT_SCHEMA_01" successfully completed at Thu Dec 31 03:16:24 2026 elapsed 0 00:00:30
```

### 6-5 匯入成另一個 schema

> **[環境異動]** 執行身分：`OS 使用者 oracle`

```bash
cd /tmp/lab/dp
impdp system/Lab_Only_1234@//localhost/FREEPDB1 directory=LAB_DIR dumpfile=lab_%U.dmp logfile=lab_imp.log \
  remap_schema=LAB:LAB2 exclude=TABLE:\"=\'EMP_EXT\'\" 2>&1 | grep -E 'imported|ORA-|Job'
```

執行結果（實測）：

```text
. . imported "LAB2"."ORDERS"                               2.9 MB   99999 rows
. . imported "LAB2"."EMPLOYEES"                            7.7 KB       9 rows
. . imported "LAB2"."ACCOUNTS"                               6 KB       2 rows
. . imported "LAB2"."DEPARTMENTS"                          5.6 KB       4 rows
Job "SYSTEM"."SYS_IMPORT_FULL_01" successfully completed at Thu Dec 31 03:16:36 2026 elapsed 0 00:00:07
```

> **[唯讀查詢]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
SELECT owner, object_type, COUNT(*) cnt FROM dba_objects WHERE owner IN ('LAB', 'LAB2')
GROUP BY owner, object_type ORDER BY 1, 2;
SELECT (SELECT COUNT(*) FROM lab.orders) lab_cnt, (SELECT COUNT(*) FROM lab2.orders) lab2_cnt FROM dual;
```

執行結果（實測）：

```text
OWNER        OBJECT_TYPE                    CNT
------------ ----------------------- ----------
LAB          INDEX                            3
LAB          TABLE                            5
LAB2         INDEX                            3
LAB2         TABLE                            4

4 rows selected.

   LAB_CNT   LAB2_CNT
---------- ----------
     99999      99999

1 row selected.
```

### 6-6 清理

> **[高風險操作]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
DROP USER lab2 CASCADE;
DROP TABLE lab.emp_ext;
DELETE FROM lab.employees WHERE emp_id > 200;
COMMIT;
```

執行結果（實測）：

```text
User dropped.

Table dropped.

3 rows deleted.

Commit complete.
```


## 7. 指令解析

| 參數 | 說明 |
|---|---|
| `APPEND` / `INSERT` / `REPLACE` / `TRUNCATE` | SQL\*Loader 載入模式。後兩者會**先清空表格** |
| `ERRORS=10` | 超過 10 筆錯誤就停止 |
| `DIRECT=TRUE` | 使用 direct path |
| `dumpfile=lab_%U.dmp` | `%U` 自動編號，搭配 `parallel` 使用（parallel 需 EE） |
| `flashback_time=systimestamp` | 讓所有表格匯出同一時間點的資料。**不加時，各表之間可能不一致** |
| `remap_schema`、`remap_tablespace` | 匯入時改變擁有者、tablespace |
| `table_exists_action` | `SKIP`（預設）、`APPEND`、`TRUNCATE`、`REPLACE` |
| `content=METADATA_ONLY` | 只要結構，不要資料 |
| `sqlfile=x.sql` | 不真的匯入，只把 DDL 寫到檔案，用來預覽 |
| `estimate_only=yes` | 只估算大小 |

## 8. 執行結果判讀

- **6-2**：5 筆中 3 筆成功，2 筆進入 bad file，log 說明原因（ORA-01722 或轉換失敗、ORA-02291）。**結束碼與 log 都要檢查**，畫面顯示載入完成不等於全部成功。
- **6-3**：資料仍在檔案裡，每次查詢都重新讀檔。適合先檢查再 `INSERT ... SELECT`。
- **6-4**：最後一行 `successfully completed` 才算成功；`completed with N error(s)` 要逐一看 log。
- **6-5**：`LAB2` 由 import 自動建立，物件與筆數一致。

## 9. 實務應用

- 每次重大變更前，匯出受影響的表作為快速回復手段。
- 正式資料轉測試：`expdp` 加 `remap_data` 遮罩（遮罩功能授權請先確認）。
- 跨版本搬移：高版本匯出給低版本用時，加 `version=19`。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| Dump 檔在執行指令的電腦上 | 在資料庫伺服器的 directory |
| 舊的 `exp`、`imp` 與 Data Pump 格式相容 | 不相容 |
| Data Pump 可以當作唯一備份 | 無法復原到任意時間點，也不含整個資料庫的實體狀態 |
| `Ctrl+C` 會停止 expdp | 只是進入互動模式，作業仍在執行，要輸入 `KILL_JOB` 或 `STOP_JOB` |
| 用 `/ as sysdba` 執行 expdp 最方便 | 官方建議不要用 SYSDBA 執行，除非 Oracle 支援要求 |

## 11. 風險與注意事項

- `table_exists_action=REPLACE` 會先刪除原表，屬高風險操作，先用 `sqlfile` 預覽。
- Dump 檔含完整資料，必須控管檔案權限並在用畢後刪除；加密需要額外授權。
- `CREATE ANY DIRECTORY` 權限等於可存取 `oracle` 帳號能讀寫的 OS 檔案，不要授予一般使用者。
- 大量匯入產生大量 archive log，先確認 FRA。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「建一個 directory object」 | `CREATE DIRECTORY` |
| 「remap schema」 | 匯入到不同的擁有者 |
| 「attach 回那個 job」 | `expdp ... attach=工作名稱` |
| 「full transportable」 | 用 TTS 技術搬整個資料庫 |

## 13. 重點摘要

- 文字檔用 SQL\*Loader 或 external table；Oracle 之間用 Data Pump。
- Data Pump 在伺服器端執行，檔案在 directory。
- 匯出一定要考慮時間點一致性。
- 邏輯匯出不能取代 RMAN。

## 14. 實作練習

1. 把 6-2 改用 `DIRECT=TRUE` 執行，之後查 `USER_CONSTRAINTS` 的外鍵狀態。
2. 用 `sqlfile` 產生 LAB schema 的 DDL，不實際匯入。
3. 用 `CREATE TABLE ... ORGANIZATION EXTERNAL (TYPE ORACLE_DATAPUMP ...) AS SELECT` 卸載資料。

<details><summary>參考答案</summary>

1. 外鍵在載入時被停用。未指定 `REENABLE` 時會保持 `DISABLED`，需要手動 `ENABLE VALIDATE`；第 203 筆會造成啟用失敗。
2. `impdp system directory=LAB_DIR dumpfile=lab_%U.dmp sqlfile=lab_ddl.sql`

</details>

## 15. 自我測驗

1. （觀念）SQL\*Loader 與 Data Pump 讀寫檔案的一方有何不同？
2. （觀念）為什麼匯出要加 `flashback_time`？
3. （情境）`expdp` 得到 ORA-39002、ORA-39070，先檢查什麼？
4. （情境）SSH 斷線時 `expdp` 正在執行，要重新開始嗎？

<details><summary>答案與解析</summary>

1. SQL\*Loader 由用戶端讀檔；Data Pump 由伺服器程序讀寫。
2. 各表依序匯出，期間資料可能變動，父子表可能不一致。
3. Directory object 是否存在、OS 目錄是否存在、`oracle` 是否有寫入權限、使用者是否獲得授權。
4. 不用。查 `DBA_DATAPUMP_JOBS`，再以 `attach` 連回。

</details>

## 16. 延伸閱讀

- [Database Utilities (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/sutil/index.html)
- [Database Utilities (19c)](https://docs.oracle.com/en/database/oracle/oracle-database/19/sutil/index.html)

---

上一章：[OPatch、RU 與 datapatch](02-Patching.md) ｜ [回首頁](../README.md) ｜ 下一章：[自動維護工作與維護窗口](04-Automated-Maintenance.md)

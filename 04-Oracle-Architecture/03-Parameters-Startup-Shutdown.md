# 參數檔、啟動與關閉

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P0** | 75 分鐘 | 5、6 | 需要 |

**先備章節**：[實體檔案、Redo、Undo、SCN 與 Checkpoint](02-Files-Redo-Undo-SCN.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 說明 NOMOUNT、MOUNT、OPEN 每個階段讀了什麼檔案、能做什麼事。
- 看到啟動錯誤時，能從停在哪個階段推論出是哪類檔案有問題。
- 比較四種 `SHUTDOWN` 模式並選擇正確的一種。
- 分辨 PFILE 與 SPFILE，正確使用 `SCOPE`。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| PFILE | Parameter File | 純文字參數檔 `init<SID>.ora`，用編輯器修改 |
| SPFILE | Server Parameter File | 二進位參數檔 `spfile<SID>.ora`，由 `ALTER SYSTEM` 修改 |
| Static parameter | 靜態參數 | 必須重啟才生效 |
| Dynamic parameter | 動態參數 | 可以立即生效 |
| NOMOUNT / MOUNT / OPEN | — | 啟動的三個階段 |
| RESTRICTED SESSION | 限制模式 | 只允許有特權的使用者登入 |
| ADR | Automatic Diagnostic Repository | 存放 alert log 與 trace 的目錄結構 |

## 3. 基本觀念

MSSQL 啟動服務後，資料庫就依序上線，DBA 很少介入中間階段。Oracle 把啟動**刻意分成三段**，因為某些管理工作必須在特定階段執行：

| 階段 | 做了什麼 | 讀取的檔案 | 這時可以做什麼 |
|---|---|---|---|
| NOMOUNT | 配置 SGA、啟動背景程序 | SPFILE 或 PFILE | `CREATE DATABASE`、重建或還原 control file |
| MOUNT | 開啟 control file，知道其他檔案在哪 | Control file | 切換 ARCHIVELOG、搬移 datafile、整庫 `RECOVER` |
| OPEN | 開啟 datafile 與 redo log，必要時做 instance recovery | Datafile、redo log | 一般使用者存取 |

比喻：NOMOUNT 是員工到班，MOUNT 是拿到倉庫清冊，OPEN 是打開倉庫營業。

## 4. 運作原理

### 參數檔搜尋順序

在 `$ORACLE_HOME/dbs`（Windows 是 `%ORACLE_HOME%\database`）依序尋找：

1. `spfile<SID>.ora`
2. `spfile.ora`
3. `init<SID>.ora`

### PFILE 與 SPFILE

| | PFILE | SPFILE |
|---|---|---|
| 格式 | 文字檔 | 二進位檔，**不可用編輯器修改** |
| 修改方式 | 編輯後重啟 | `ALTER SYSTEM SET ... SCOPE=` |
| 存在位置 | 執行 `STARTUP` 的用戶端 | 伺服器 |
| 適用時機 | 緊急修復 | 日常使用 |

### SCOPE

| 值 | 目前 instance | 重啟後 |
|---|---|---|
| `MEMORY` | 生效 | 失效 |
| `SPFILE` | 不變 | 生效 |
| `BOTH`（使用 SPFILE 時的預設） | 生效 | 生效 |

靜態參數只能用 `SCOPE=SPFILE`，否則得到 ORA-02095。

### 四種 SHUTDOWN

| 模式 | 新連線 | 等 session 離開 | 等交易結束 | 寫 checkpoint | 下次需要 recovery |
|---|---|---|---|---|---|
| `NORMAL` | 拒絕 | 是 | 是 | 是 | 否 |
| `TRANSACTIONAL` | 拒絕 | 否 | 是 | 是 | 否 |
| `IMMEDIATE` | 拒絕 | 否 | 否，直接 rollback | 是 | 否 |
| `ABORT` | 拒絕 | 否 | 否，不 rollback | **否** | **是** |

實務上最常使用 `IMMEDIATE`。只要有一個忘記登出的 session，`NORMAL` 就會一直等待。

## 5. 流程圖

```mermaid
stateDiagram-v2
    [*] --> SHUTDOWN
    SHUTDOWN --> NOMOUNT: 讀參數檔，配置 SGA
    NOMOUNT --> MOUNT: 讀 control file
    MOUNT --> OPEN: 開 datafile 與 redo log，必要時 recovery
    OPEN --> SHUTDOWN: SHUTDOWN IMMEDIATE
```

## 6. 實際操作

> 本節會停止資料庫，**只能在獨立測試環境執行**。執行前檢查：`SELECT name, host_name FROM v$database, v$instance;` 確認目標；確認沒有其他使用者。

### 6-1 分階段啟動，觀察各階段能查什麼

> **[高風險操作]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
SHUTDOWN IMMEDIATE
STARTUP NOMOUNT
SELECT instance_name, status FROM v$instance;
SELECT name FROM v$database;
ALTER DATABASE MOUNT;
SELECT name, open_mode FROM v$database;
SELECT COUNT(*) FROM dba_users;
ALTER DATABASE OPEN;
SELECT name, open_mode FROM v$database;
SHOW PDBS
```

執行結果（實測）：

```text
Database closed.
Database dismounted.
ORACLE instance shut down.
ORACLE instance started.

Total System Global Area 1603452272 bytes
Fixed Size                  5086576 bytes
Variable Size             436207616 bytes
Database Buffers         1157627904 bytes
Redo Buffers                4530176 bytes

INSTANCE_NAME                                    STATUS
------------------------------------------------ ------------------------------------
FREE                                             STARTED

1 row selected.

SELECT name FROM v$database
                 *
ERROR at line 1:
ORA-01507: database not mounted
Help: https://docs.oracle.com/error-help/db/ora-01507/

Database altered.

NAME      OPEN_MODE
--------- --------------------
FREE      MOUNTED

1 row selected.

SELECT COUNT(*) FROM dba_users
                     *
ERROR at line 1:
ORA-01219: Database or pluggable database not open. Queries allowed on fixed tables or views only.
Help: https://docs.oracle.com/error-help/db/ora-01219/

Database altered.

NAME      OPEN_MODE
--------- --------------------
FREE      READ WRITE

1 row selected.

...（以下省略）
```

### 6-2 確認使用 SPFILE 並查參數屬性

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
SHOW PARAMETER spfile
COL name FORMAT a24
COL value FORMAT a12
SELECT name, value, isdefault, issys_modifiable, ispdb_modifiable
FROM   v$parameter
WHERE  name IN ('open_cursors', 'processes', 'undo_retention', 'sga_target', 'db_files');
```

執行結果（實測）：

```text
NAME                                 TYPE        VALUE
------------------------------------ ----------- ------------------------------
spfile                               string      /opt/oracle/product/26ai/dbhom
                                                 eFree/dbs/spfileFREE.ora

NAME                     VALUE        ISDEFAULT ISSYS_MOD ISPDB
------------------------ ------------ --------- --------- -----
processes                200          FALSE     IMMEDIATE FALSE
sga_target               1610612736   FALSE     IMMEDIATE TRUE
db_files                 200          TRUE      FALSE     TRUE
undo_retention           900          TRUE      IMMEDIATE TRUE
open_cursors             300          FALSE     IMMEDIATE TRUE

5 rows selected.
```

### 6-3 動態與靜態參數

> **[環境異動]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
ALTER SYSTEM SET open_cursors = 400 SCOPE = BOTH;
SHOW PARAMETER open_cursors
ALTER SYSTEM SET db_files = 300 SCOPE = BOTH;
ALTER SYSTEM SET processes = 300 SCOPE = BOTH;
ALTER SYSTEM SET open_cursors = 300 SCOPE = BOTH;
```

執行結果（實測）：

```text
System altered.

NAME                                 TYPE        VALUE
------------------------------------ ----------- ------------------------------
open_cursors                         integer     400
ALTER SYSTEM SET db_files = 300 SCOPE = BOTH
                 *
ERROR at line 1:
ORA-02095: specified initialization parameter cannot be modified
Help: https://docs.oracle.com/error-help/db/ora-02095/

ALTER SYSTEM SET processes = 300 SCOPE = BOTH
*
ERROR at line 1:
ORA-02097: parameter cannot be modified because specified value is invalid
ORA-02095: specified initialization parameter cannot be modified
Help: https://docs.oracle.com/error-help/db/ora-02097/

System altered.
```

### 6-4 由 SPFILE 產生文字版備份

> **[環境異動]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
CREATE PFILE = '/tmp/lab/init_backup.ora' FROM SPFILE;
```

執行結果（實測）：

```text
File created.
```

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
grep -v '__' /tmp/lab/init_backup.ora
```

執行結果（實測）：

```text
FREE._instance_recovery_bloom_filter_size=1048576
*.compatible='23.6.0'
*.control_files='/opt/oracle/oradata/FREE/control01.ctl','/opt/oracle/oradata/FREE/control02.ctl'
*.db_block_size=8192
*.db_name='FREE'
*.diagnostic_dest='/opt/oracle'
*.dispatchers='(PROTOCOL=TCP) (SERVICE=FREEXDB)'
*.enable_pluggable_database=true
*.fast_start_parallel_rollback='FALSE'
*.local_listener=''
*.nls_language='AMERICAN'
*.nls_territory='AMERICA'
*.open_cursors=300
*.pga_aggregate_target=512m
...（以下省略）
```

### 6-5 ABORT 後的 instance recovery

> **[高風險操作]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
SHUTDOWN ABORT
STARTUP
```

執行結果（實測）：

```text
ORACLE instance shut down.
ORACLE instance started.

Total System Global Area 1603452272 bytes
Fixed Size                  5086576 bytes
Variable Size             436207616 bytes
Database Buffers         1157627904 bytes
Redo Buffers                4530176 bytes
Database mounted.
Database opened.
```

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
grep -A12 'Beginning crash recovery' $ORACLE_BASE/diag/rdbms/free/FREE/trace/alert_FREE.log | tail -13
```

執行結果（實測）：

```text
[kcv.c:24922] kcvcrv: Beginning crash recovery of 1 threads
 Thread 1: Recovery starting at checkpoint rba (logseq 2 block 15262), scn 0
2026-12-31T03:04:08.685906+00:00
Started redo scan
2026-12-31T03:04:08.692958+00:00
Completed redo scan
 read 955 KB redo, 148 data blocks need recovery
2026-12-31T03:04:08.750379+00:00
Started redo application at
 Thread 1: logseq 2, block 15262, offset 0
*** 2026-12-31T03:04:08.751106+00:00
Recovery of Online Redo Log: Thread 1 Group 2 Seq 2 Reading mem 0
  Mem# 0: /opt/oracle/oradata/FREE/redo02.log
```

## 7. 指令解析

| 指令 | 說明 |
|---|---|
| `STARTUP` | 一次走完三階段。可加 `NOMOUNT`、`MOUNT`、`RESTRICT` |
| `ALTER DATABASE MOUNT` / `OPEN` | 從目前階段往下走，**不能倒退** |
| `STARTUP FORCE` | 等於 `SHUTDOWN ABORT` 加 `STARTUP`，高風險 |
| `STARTUP PFILE='路徑'` | 使用指定的文字參數檔，SPFILE 有問題時的救命方法 |
| `ALTER SYSTEM RESET 參數 SCOPE=SPFILE` | 從 SPFILE 移除，恢復預設值 |
| `issys_modifiable` | `IMMEDIATE` 動態；`DEFERRED` 對新 session 生效；`FALSE` 靜態 |

## 8. 執行結果判讀

- **6-1 NOMOUNT**：`v$instance` 可查，因為 SGA 已存在；`v$database` 得到 ORA-01507，因為它的內容來自尚未開啟的 control file。
- **6-1 MOUNT**：`v$database` 可查；`dba_users` 得到 ORA-01219，因為資料字典在 SYSTEM datafile 裡，還沒開啟。
- 重啟後 PDB 的狀態取決於有沒有執行過 `SAVE STATE`，見 [PDB 管理](../05-Multitenant/02-PDB-Management.md)。
- **6-3**：`db_files` 與 `processes` 都是靜態參數，因此 `SCOPE=BOTH` 失敗，看到 ORA-02095 就改用 `SCOPE=SPFILE` 並安排重啟。
- **實測與文件不一致之處**：官方 Reference 標示 `PROCESSES` 不可動態修改，實際修改也確實失敗；但本次 23.26.4 的 `V$PARAMETER.ISSYS_MODIFIABLE` 顯示 `IMMEDIATE`。遇到這種狀況，以官方文件與實際行為為準，不要只看單一欄位。
- **6-5**：Alert log 顯示 crash recovery 的過程，最後 `Completed` 才開啟。這是自動執行的，不需要額外指令。

### 由錯誤推論階段

| 停在 | 常見錯誤 | 檢查 |
|---|---|---|
| 無法 NOMOUNT | ORA-01078、LRM-00109、ORA-27104 | 參數檔是否存在、內容與記憶體是否足夠 |
| 無法 MOUNT | ORA-00205 | Control file 路徑、權限、是否損壞 |
| 無法 OPEN | ORA-01157、ORA-01113 | Datafile 遺失，或需要 recovery |

## 9. 實務應用

- 套用 patch、修改靜態參數、切換 ARCHIVELOG，都需要停機重啟。
- 改壞參數導致無法啟動：在 idle instance 狀態執行 `CREATE PFILE FROM SPFILE`，修正文字檔後 `STARTUP PFILE=...`，再 `CREATE SPFILE FROM PFILE`。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| `SHUTDOWN ABORT` 會弄壞資料庫 | 等同斷電，靠 instance recovery 恢復。但它不應該是常用做法，而且之後不能直接做冷備份 |
| `SHUTDOWN IMMEDIATE` 一定很快 | 有大型未提交交易時，要等 rollback 完成 |
| 停掉資料庫，listener 也會停 | 兩者獨立 |
| 可以用 vi 改 SPFILE | 會毀損檔案 |
| MOUNT 狀態可以退回 NOMOUNT | 只能關閉後重來 |

## 11. 風險與注意事項

| 操作 | 執行前檢查 | 影響 |
|---|---|---|
| `SHUTDOWN` | 目標主機與資料庫、連線使用者、執行中的備份與排程、是否有維護窗口 | 服務中斷 |
| `ALTER SYSTEM ... SCOPE=SPFILE` | 先 `CREATE PFILE` 備份 | 錯誤值會讓下次無法啟動，問題可能數月後才發作 |
| `STARTUP FORCE` | 僅限異常處理 | 等同斷電 |

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「先 startup mount」 | 啟動到 MOUNT，準備做需要關閉資料檔的工作 |
| 「shut immediate」 | 執行 `SHUTDOWN IMMEDIATE` |
| 「bounce 一下 DB」 | 重啟資料庫 |
| 「這個參數是 static 的」 | 要改 SPFILE 並重啟 |

## 13. 重點摘要

- 參數檔 → NOMOUNT，control file → MOUNT，datafile 與 redo → OPEN。
- 停在哪一階段，就代表下一階段的檔案有問題。
- 日常用 `SHUTDOWN IMMEDIATE`。
- 改參數前先備份成 PFILE。

## 14. 實作練習

1. 分階段啟動，每一階段嘗試查 `v$instance`、`v$database`、`dba_tables`，製作「可以／不可以」對照表。
2. 把 `open_cursors` 只在記憶體中改成 350，重啟後確認是否還原。

<details><summary>參考答案</summary>

| | `v$instance` | `v$database` | `dba_tables` |
|---|---|---|---|
| NOMOUNT | 可以 | 不可以 | 不可以 |
| MOUNT | 可以 | 可以 | 不可以 |
| OPEN | 可以 | 可以 | 可以 |

練習 2：`ALTER SYSTEM SET open_cursors=350 SCOPE=MEMORY;`，重啟後回到 SPFILE 內的值。

</details>

## 15. 自我測驗

1. （觀念）為什麼 `CREATE DATABASE` 要在 NOMOUNT 執行？
2. （觀念）`IMMEDIATE` 與 `ABORT` 最主要的差別？
3. （情境）`STARTUP` 出現 ORA-00205，資料庫停在哪個階段？先檢查什麼？
4. （情境）`SHUTDOWN IMMEDIATE` 等了 20 分鐘沒有完成，應該直接 `ABORT` 嗎？

<details><summary>答案與解析</summary>

1. 因為 control file 還不存在，只能有 instance，由 `CREATE DATABASE` 建立這些檔案。
2. `IMMEDIATE` 會 rollback 並做 checkpoint，檔案保持一致；`ABORT` 直接終止，下次要 recovery。
3. 停在 NOMOUNT。檢查 `control_files` 參數、檔案是否存在與權限，並看 alert log。
4. 先看 alert log 與 `v$transaction`、`v$fast_start_transactions`，判斷是否正在 rollback。若是，`ABORT` 後重啟仍要繼續 rollback，不會省下工作量，但資料庫能先開啟。必須由負責人評估後決定。

</details>

## 16. 延伸閱讀

- [Database Administrator's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/admin/index.html)：Starting Up and Shutting Down、Managing Initialization Parameters
- [Database Reference (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/refrn/index.html)：查詢任一參數的預設值與可否動態修改

---

上一章：[實體檔案、Redo、Undo、SCN 與 Checkpoint](02-Files-Redo-Undo-SCN.md) ｜ [回首頁](../README.md) ｜ 下一章：[一句 SQL 的完整旅程](04-SQL-Execution-Flow.md)

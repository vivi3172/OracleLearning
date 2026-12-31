# Instance、Database、記憶體與背景程序

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P0** | 90 分鐘 | 1 | 需要 |

**先備章節**：[程序、資源、網路與 Log 排查](../01-Linux/03-Process-Resource-Network-Logs.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 用自己的話說清楚 instance 與 database 的差別。這是整門課的地基。
- 說出 SGA、PGA 各自放什麼，以及 Shared Pool、Buffer Cache、Redo Log Buffer 的用途。
- 認識 PMON、SMON、DBWn、LGWR、CKPT、ARCn、LREG，知道它們何時工作、消失會怎樣。
- 能用 SQL 查出目前 instance 的記憶體與背景程序。

## 2. 專有名詞

| 縮寫／英文 | 全名 | 中文 | 白話解釋 |
|---|---|---|---|
| Database | — | 資料庫 | 磁碟上的檔案集合 |
| Instance | — | 執行個體 | 記憶體加背景程序，負責操作 database |
| SGA | System Global Area | 系統全域區 | 所有程序共用的記憶體 |
| PGA | Program Global Area | 程式全域區 | 單一程序專用的記憶體 |
| Shared Pool | — | 共享池 | 存放 SQL、執行計畫與字典資訊 |
| Library Cache | — | 程式庫快取 | Shared Pool 內存放 SQL 與執行計畫的部分 |
| Data Dictionary Cache（Row Cache） | — | 字典快取 | Shared Pool 內存放物件、使用者、權限定義 |
| Buffer Cache | Database Buffer Cache | 緩衝區快取 | Data block 的記憶體複本 |
| Redo Log Buffer | — | 重做緩衝區 | 異動紀錄寫入磁碟前的暫存區 |
| Dirty buffer | — | 髒緩衝區 | 記憶體中已修改、尚未寫回 datafile 的 block |
| PMON | Process Monitor | 程序監控 | 發現異常中斷的程序並協調清理 |
| SMON | System Monitor | 系統監控 | Instance recovery、清理暫存空間 |
| DBWn | Database Writer | 資料庫寫入 | 把 dirty buffer 寫入 datafile |
| LGWR | Log Writer | 日誌寫入 | 把 redo log buffer 寫入 online redo log |
| CKPT | Checkpoint | 檢查點程序 | 更新檔頭與 control file 的 checkpoint 資訊 |
| ARCn | Archiver | 封存程序 | 把寫滿的 redo log 複製成 archive log |
| LREG | Listener Registration | 監聽註冊 | 向 listener 登記服務 |
| MMON / MMAN | Manageability Monitor / Memory Manager | — | 產生 AWR 等資訊／自動調整 SGA 元件大小 |

## 3. 基本觀念

### Instance 與 Database

- **Database 是東西**：datafile、control file、redo log，存在磁碟上，關機後還在。
- **Instance 是動作**：記憶體與背景程序，關機就消失。

用圖書館比喻：database 是書庫裡的書，instance 是館員加上服務台。閉館時書還在，但沒人能借；換一批館員，書也不會變。

| | Instance | Database |
|---|---|---|
| 存在位置 | 記憶體與 OS 程序 | 磁碟 |
| 關機後 | 消失 | 仍存在 |
| 名稱 | `ORACLE_SID` | `DB_NAME`、`DB_UNIQUE_NAME` |
| 查詢 | `V$INSTANCE` | `V$DATABASE` |
| 對應關係 | 一個 instance 一次只能開一個 database | 一個 database 可由多個 instance 開啟（RAC） |

在 MSSQL，一個 instance 底下有很多 database，所以兩個詞容易混淆。Oracle 是一對一（RAC 除外），一個 CDB 內的「多個資料庫」由 [PDB](../05-Multitenant/01-CDB-PDB-Architecture.md) 提供。

### SGA 與 PGA

| | SGA | PGA |
|---|---|---|
| 誰使用 | 所有 server process 與背景程序共用 | 每個程序私有 |
| 主要內容 | 快取的 block、SQL、執行計畫、redo | 排序區、hash join 區、session 變數 |
| 主要參數 | `SGA_TARGET`、`SGA_MAX_SIZE` | `PGA_AGGREGATE_TARGET`、`PGA_AGGREGATE_LIMIT` |
| 不足時 | 物理讀取增加、重複解析 | 排序溢寫到 TEMP，或 ORA-04036 |

## 4. 運作原理

### 各背景程序何時工作

| 程序 | 何時工作 | 異常影響 |
|---|---|---|
| LGWR | COMMIT 時、redo buffer 達三分之一、約每 3 秒、DBWn 寫入前需要時 | Instance 終止 |
| DBWn | 找不到可用 buffer、checkpoint 推進時 | Instance 終止 |
| CKPT | Checkpoint 發生時，約每 3 秒記錄進度到 control file | Instance 終止 |
| SMON | 啟動時做 instance recovery，之後定期清理 | Instance 終止 |
| PMON | 定期或被喚醒，偵測死掉的程序 | Instance 終止 |
| ARCn | Log switch 後（ARCHIVELOG 模式） | 封存落後，redo log 全部待封存時資料庫會**停住** |
| LREG | 啟動後、服務改變時、約每 60 秒 | 新服務無法動態註冊 |

12c 起動態註冊由 LREG 負責，以前是 PMON。舊文章若寫「PMON 註冊 listener」，那是 11g 的行為。

### 最重要的設計：Write-Ahead Logging

`COMMIT` 時，Oracle **只保證 redo 寫到磁碟**，不等 datafile 寫入。原因是：

- Redo 是小量循序寫入，很快；datafile 是大量隨機寫入，很慢。
- 只要 redo 還在，停電後就能重做出所有已提交的異動。

因此「DBWn 還沒寫，資料會不見嗎？」答案是不會。LGWR 才是決定 COMMIT 速度的關鍵。

### Buffer Cache 與 LRU

讀取資料時，先在 Buffer Cache 找（logical read），找不到才讀磁碟（physical read）。空間不足時，較少使用的 block 會被淘汰；dirty buffer 必須先由 DBWn 寫回才能重複使用。

## 5. 架構圖

```mermaid
flowchart TB
    C["Client：SQL*Plus、應用程式"] --> SP["Server Process<br/>＋ 自己的 PGA"]
    subgraph INST["Instance"]
        subgraph SGA["SGA"]
            SH["Shared Pool<br/>Library Cache、Dictionary Cache"]
            BC["Database Buffer Cache"]
            LB["Redo Log Buffer"]
        end
        DBW["DBWn"]
        LG["LGWR"]
        CK["CKPT"]
        AR["ARCn"]
        SM["SMON、PMON、LREG、MMON"]
    end
    subgraph DB["Database：磁碟檔案"]
        DF[("Datafile")]
        CF[("Control File")]
        RL[("Online Redo Log")]
    end
    AL[("Archived Redo Log")]
    SP --> SH
    SP --> BC
    SP --> LB
    DF -- "Server Process 讀取" --> BC
    BC --> DBW --> DF
    LB --> LG --> RL
    CK --> CF
    CK --> DF
    RL --> AR --> AL
```

注意兩個方向：**讀 datafile 的是 server process，寫 datafile 的是 DBWn**。

## 6. 實際操作

### 6-1 Instance 與 Database 分別查

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
COL host_name FORMAT a10
SELECT instance_name, host_name, version_full, status, startup_time FROM v$instance;
SELECT name, db_unique_name, open_mode, log_mode, created FROM v$database;
```

執行結果（實測）：

```text
INSTANCE_NAME    HOST_NAME  VERSION_FULL      STATUS       STARTUP_TIME
---------------- ---------- ----------------- ------------ ------------------
FREE             oralab     23.26.4.0.0       OPEN         31-DEC-26

1 row selected.

NAME      DB_UNIQUE_NAME                 OPEN_MODE            LOG_MODE     CREATED
--------- ------------------------------ -------------------- ------------ ------------------
FREE      FREE                           READ WRITE           ARCHIVELOG   18-OCT-26

1 row selected.
```

### 6-2 SGA 組成

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
SHOW SGA
COL component FORMAT a32
SELECT component, ROUND(current_size/1024/1024) AS mb
FROM   v$sga_dynamic_components WHERE current_size > 0;
SHOW PARAMETER sga
SHOW PARAMETER pga_aggregate
```

執行結果（實測）：

```text
Total System Global Area 1603452272 bytes
Fixed Size                  5086576 bytes
Variable Size             436207616 bytes
Database Buffers         1157627904 bytes
Redo Buffers                4530176 bytes

COMPONENT                                MB
-------------------------------- ----------
shared pool                             384
large pool                               16
DEFAULT buffer cache                   1024
Shared IO Pool                           80

4 rows selected.

NAME                                 TYPE        VALUE
------------------------------------ ----------- ------------------------------
allow_group_access_to_sga            boolean     FALSE
lock_sga                             boolean     FALSE
pre_page_sga                         boolean     TRUE
sga_max_size                         big integer 1536M
sga_min_size                         big integer 0
sga_target                           big integer 1536M

NAME                                 TYPE        VALUE
------------------------------------ ----------- ------------------------------
pga_aggregate_limit                  big integer 2G
pga_aggregate_target                 big integer 512M
```

### 6-3 PGA 使用狀況

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
COL name FORMAT a40
SELECT con_id, name, ROUND(value/1024/1024) AS mb FROM v$pgastat
WHERE  name IN ('aggregate PGA target parameter', 'total PGA allocated', 'maximum PGA allocated');
```

執行結果（實測）：

```text
    CON_ID NAME                                             MB
---------- ---------------------------------------- ----------
         0 aggregate PGA target parameter                  512
         0 total PGA allocated                             412
         0 maximum PGA allocated                           489
         3 aggregate PGA target parameter                    0
         3 total PGA allocated                               0
         3 maximum PGA allocated                             0

6 rows selected.
```

### 6-4 執行中的關鍵背景程序

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
COL description FORMAT a40
SELECT name, description FROM v$bgprocess
WHERE  paddr <> HEXTORAW('00') AND name IN ('PMON','CLMN','SMON','DBW0','LGWR','CKPT','ARC0','LREG','MMON','MMAN')
ORDER  BY name;
```

執行結果（實測）：

```text
NAME  DESCRIPTION
----- ----------------------------------------
ARC0  Archival Process 0
CKPT  checkpoint
CLMN  process cleanup
DBW0  db writer process 0
LGWR  Redo etc.
LREG  Listener Registration
MMAN  Memory Manager
MMON  Manageability Monitor Process
PMON  process cleanup
SMON  System Monitor Process

10 rows selected.
```

### 6-5 觀察 logical read 與 physical read

> **[依情境判斷]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
ALTER SYSTEM FLUSH BUFFER_CACHE;
SET AUTOTRACE TRACEONLY STATISTICS
SELECT COUNT(*) FROM lab.orders;
SELECT COUNT(*) FROM lab.orders;
SET AUTOTRACE OFF
```

執行結果（實測）：

```text
System altered.

1 row selected.

Statistics
----------------------------------------------------------
         19  recursive calls
          0  db block gets
        479  consistent gets
        445  physical reads
          0  redo size
        586  bytes sent via SQL*Net to client
        108  bytes received via SQL*Net from client
          2  SQL*Net roundtrips to/from client
          4  sorts (memory)
          0  sorts (disk)
          1  rows processed

1 row selected.

Statistics
----------------------------------------------------------
          0  recursive calls
          0  db block gets
        443  consistent gets
          0  physical reads
          0  redo size
        586  bytes sent via SQL*Net to client
        108  bytes received via SQL*Net from client
          2  SQL*Net roundtrips to/from client
          0  sorts (memory)
          0  sorts (disk)
          1  rows processed
```

`FLUSH BUFFER_CACHE` 會清空快取，使所有查詢暫時變慢，**只能在測試環境執行**。

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `V$` | Dynamic performance view，內容來自記憶體與 control file，不是一般表格 |
| `SHOW SGA` | SQL\*Plus 指令，顯示 SGA 摘要 |
| `SHOW PARAMETER 關鍵字` | 列出名稱包含該字串的參數 |
| `paddr <> HEXTORAW('00')` | 只留下實際啟動的背景程序 |
| `SET AUTOTRACE TRACEONLY STATISTICS` | 執行 SQL，但只顯示統計數字 |

## 8. 執行結果判讀

- **6-1**：`STATUS=OPEN` 是 instance 狀態，`OPEN_MODE=READ WRITE` 是 database 狀態，兩者來自不同 view。
- **6-2**：`Fixed Size` 是 Oracle 內部固定用途；`Variable Size` 主要是 Shared Pool 等。設定 `SGA_TARGET` 時，各元件由 MMAN 自動調配。
- **6-3**：`CON_ID` 為 0 或 1 的列屬於整個 CDB 或 root，其餘是各 PDB。
- **6-5**：第一次 `physical reads` 明顯較高，第二次降到 0 或接近 0，因為資料已在 Buffer Cache。兩次 `consistent gets` 差不多，因為邏輯讀取量相同。**調校 SQL 主要看 logical read**，它不受快取狀態影響。

## 9. 實務應用

- 連不上資料庫時，分開確認「instance 有沒有在跑」與「database 有沒有 open」。
- COMMIT 變慢時查 redo log 磁碟（`log file sync` 等待），而不是 datafile。
- ORA-04031 表示 Shared Pool 不足，常見原因是 SQL 沒用 bind variable；ORA-04036 表示 PGA 超過上限。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| COMMIT 會把資料寫入 datafile | 只保證 redo 寫入，datafile 由 DBWn 稍後寫 |
| DBWn 負責從磁碟讀資料 | 讀取由 server process 負責 |
| CKPT 會寫入 dirty buffer | CKPT 只更新檔頭與 control file，寫 buffer 的是 DBWn |
| 未提交的資料不會進 datafile | 會。DBWn 不管是否提交，需要時就寫，靠 undo 復原 |
| SGA 越大越好 | 超過實體記憶體造成 swap 會更慢 |

## 11. 風險與注意事項

- 不要在正式環境執行 `ALTER SYSTEM FLUSH SHARED_POOL` 或 `FLUSH BUFFER_CACHE`。
- 調大記憶體參數前，先計算 SGA 加 PGA 加 OS 需求不超過實體記憶體。
- 不可用 OS 指令終止背景程序。
- Free 版限制：2 個 CPU、2 GB RAM（SGA 加 PGA）、12 GB 使用者資料，不能用它評估正式環境效能。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「instance 起來了，但 database 還沒 open」 | 處於 NOMOUNT 或 MOUNT |
| 「dirty block 還沒 flush」 | 已修改但 DBWn 尚未寫入 |
| 「library cache miss」 | 找不到可重用的 SQL，需要 hard parse |
| 「LGWR 是瓶頸」 | Redo 寫入慢，COMMIT 等待時間長 |

## 13. 重點摘要

- Database 是檔案，instance 是記憶體加程序。
- SGA 共用，PGA 私有。
- COMMIT 等的是 LGWR，不是 DBWn。
- Server process 讀，DBWn 寫。
- 關鍵背景程序死亡，instance 就終止。

## 14. 實作練習

1. 不看教材，在紙上畫出 SGA 三大元件、五個背景程序與三種檔案，並標示箭頭方向。
2. 計算 Buffer Cache 占 SGA 的比例。
3. 執行一次 `UPDATE` 但不提交，查 `SELECT dirty, COUNT(*) FROM v$bh GROUP BY dirty;`，觀察 dirty buffer。

<details><summary>參考答案</summary>

1. 對照第 5 節圖。最常畫錯的是讀寫 datafile 的方向。
2. 用 6-2 的 `DEFAULT buffer cache` 除以 `v$sgainfo` 中 `Maximum SGA Size`。
3. `DIRTY=Y` 的數量會增加；執行 `ALTER SYSTEM CHECKPOINT;`（環境異動）後會下降。

</details>

## 15. 自我測驗

1. （觀念）關閉 instance 後，哪些東西會消失、哪些還在？
2. （觀念）為什麼 COMMIT 不必等 datafile 寫入仍然安全？
3. （情境）主機斷電，10 秒前提交的交易還沒寫入 datafile，重開後資料還在嗎？
4. （情境）所有使用者的 DML 突然停住，但查詢正常，磁碟告警 archive 目錄已滿。原因是什麼？

<details><summary>答案與解析</summary>

1. SGA、背景程序消失；datafile、control file、redo log、參數檔仍在。
2. Redo 已在磁碟，可用來重做異動，這是 write-ahead logging。
3. 還在。啟動時 SMON 執行 instance recovery，以 online redo log 重做。
4. ARCn 無法封存，redo log 不能被覆寫，LGWR 無處可寫，DML 因此等待。清出空間或擴大 FRA 後會自動恢復。**不要直接用 OS 指令刪除 archive log**，應透過 RMAN。

</details>

## 16. 延伸閱讀

- [Database Concepts (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/cncpt/index.html)：Memory Architecture、Process Architecture、Oracle Database Instance
- [Database Concepts (19c)](https://docs.oracle.com/en/database/oracle/oracle-database/19/cncpt/index.html)
- [Database Administrator's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/admin/index.html)：Managing Memory

---

上一章：[Procedure、Function、Package 與 Trigger](../03-PLSQL/02-Stored-Program-Units.md) ｜ [回首頁](../README.md) ｜ 下一章：[實體檔案、Redo、Undo、SCN 與 Checkpoint](02-Files-Redo-Undo-SCN.md)

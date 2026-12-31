# 監控、診斷與健康檢查

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P1** | 75 分鐘 | 28、29 | 需要 |

**先備章節**：[程序、資源、網路與 Log 排查](../01-Linux/03-Process-Resource-Network-Logs.md)、[Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 找到並讀懂 alert log，使用 ADRCI。
- 分清 connection、session、process。
- 用 wait event 判斷「慢在哪裡」。
- 知道 AWR、ASH、ADDM 的用途與授權限制，執行每日健康檢查。

## 2. 專有名詞

| 縮寫／英文 | 全名 | 白話解釋 |
|---|---|---|
| Alert log | — | 資料庫的大事記：啟停、錯誤、log switch、參數修改 |
| Trace file | — | 單一程序的詳細診斷檔 |
| ADR | Automatic Diagnostic Repository | 診斷檔案的統一目錄 |
| ADRCI | ADR Command Interpreter | 查詢與打包 ADR 的工具 |
| Incident | 事件 | 重大錯誤（如 ORA-00600）的一次發生 |
| Wait event | 等待事件 | Session 沒在用 CPU 時，在等什麼 |
| DB time | — | 所有前景 session 用在資料庫工作的總時間，含 CPU 與非閒置等待 |
| AWR | Automatic Workload Repository | 每小時快照的效能歷史 |
| ASH | Active Session History | 每秒對活動 session 取樣 |
| ADDM | Automatic Database Diagnostic Monitor | 自動分析 AWR 並給建議 |
| Statspack | — | 不需額外授權的 AWR 前身 |

## 3. 基本觀念

### Connection、Session、Process

| | 意義 | 在哪裡看 |
|---|---|---|
| Connection | 用戶端與 server process 之間的通道 | 網路層 |
| Session | 登入後的邏輯狀態 | `V$SESSION` |
| Process | OS 程序 | `V$PROCESS`、`ps` |

Dedicated 模式下通常是一對一對一。Shared server 下，多個 session 共用少數 process。

### 時間導向的效能分析

使用者只感受到時間。所以調校的起點不是「命中率」，而是 **DB time 花在哪**：

> 回應時間 = CPU 時間 + 等待時間

## 4. 運作原理

### 診斷資料從哪來

1. 每個等待都由 Oracle 內部計時，累積到 `V$` view。
2. MMNL 每秒把活動中的 session 記到 ASH（在 SGA）。
3. MMON 每小時產生 AWR 快照寫入 SYSAUX，預設保留 8 天。
4. ADDM 在快照後自動分析。

### 常見 wait event

| Event | 意義 | 方向 |
|---|---|---|
| `db file sequential read` | 單一 block 讀取，多為索引 | SQL 讀太多、磁碟慢 |
| `db file scattered read` | 多 block 讀取，多為全表掃描 | 是否缺索引 |
| `log file sync` | 等待 COMMIT 完成 | 提交頻率、redo 磁碟 |
| `enq: TX - row lock contention` | 等待列鎖 | 找阻擋者 |
| `buffer busy waits` | 搶同一 block | 熱點 |
| `cursor: pin S wait on X`、`library cache lock` | 解析競爭 | Hard parse、尖峰時執行 DDL |
| `SQL*Net message from client` | 等待使用者 | **閒置事件，通常可忽略** |

### ADR 目錄

`$ORACLE_BASE/diag/rdbms/<db_unique_name>/<SID>/` 下有 `trace`（文字 alert log 與 trace）、`alert`（XML 版）、`incident`。

## 5. 流程圖

```mermaid
flowchart TD
    A["回報：系統很慢"] --> B{"全部慢<br/>還是單一功能？"}
    B -- 全部 --> C["OS：CPU、記憶體、I/O"]
    C --> D["V$SESSION wait event 分布"]
    D --> E["AWR 或 Statspack<br/>比較正常時段"]
    B -- 單一 --> F["找到 session 與 SQL_ID"]
    F --> G["實際執行計畫"]
    D --> H{"大量 enq: TX？"}
    H -- 是 --> I["找 blocker"]
    H -- 否 --> F
```

## 6. 實際操作

### 6-1 Alert log 與 ADR 位置

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
COL name FORMAT a22
COL value FORMAT a60
SELECT name, value FROM v$diag_info WHERE name IN ('ADR Home', 'Diag Trace', 'Diag Alert', 'Default Trace File', 'Active Incident Count');
```

執行結果（實測）：

```text
NAME                   VALUE
---------------------- ------------------------------------------------------------
ADR Home               /opt/oracle/diag/rdbms/free/FREE
Diag Trace             /opt/oracle/diag/rdbms/free/FREE/trace
Diag Alert             /opt/oracle/diag/rdbms/free/FREE/alert
Default Trace File     /opt/oracle/diag/rdbms/free/FREE/trace/FREE_ora_10401.trc
Active Incident Count  8

5 rows selected.
```

### 6-2 ADRCI

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
adrci exec="show homes"
adrci exec="set home diag/rdbms/free/FREE; show incident"
adrci exec="set home diag/rdbms/free/FREE; show alert -tail 3"
```

執行結果（實測）：

```text
ADR Homes:
diag/rdbms/free/FREE
diag/clients/user_oracle/host_3590646031_116
diag/tnslsnr/oralab/listener

ADR Home = /opt/oracle/diag/rdbms/free/FREE:
*************************************************************************
INCIDENT_ID          PROBLEM_KEY                                                 CREATE_TIME
-------------------- ----------------------------------------------------------- ----------------------------------------
41                   ORA 800                                                     2026-12-31 02:53:09.344000 +00:00
161                  ORA 800                                                     2026-12-31 02:53:09.541000 +00:00
1643                 ORA 800                                                     2026-12-31 03:04:03.399000 +00:00
1763                 ORA 800                                                     2026-12-31 03:04:03.624000 +00:00
3245                 ORA 800                                                     2026-12-31 03:04:07.888000 +00:00
3365                 ORA 800                                                     2026-12-31 03:04:08.139000 +00:00
4847                 ORA 800                                                     2026-12-31 03:08:32.028000 +00:00
4967                 ORA 800                                                     2026-12-31 03:08:32.235000 +00:00
8 rows fetched

2026-12-31 03:16:30.981000 +00:00
DW00 started with pid=96, OS id=10045, wid=1, job SYSTEM.SYS_IMPORT_FULL_01
2026-12-31 03:16:38.935000 +00:00
DM00 stopped with pid=95, OS id=10043, job SYSTEM.SYS_IMPORT_FULL_01
JIT: pid 10113 requesting full stop
```

### 6-3 用 SQL 查 alert log 錯誤

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
COL message_text FORMAT a80
COL ts FORMAT a17
SELECT TO_CHAR(originating_timestamp, 'YYYY-MM-DD HH24:MI') ts, message_text
FROM   v$diag_alert_ext
WHERE  originating_timestamp > SYSTIMESTAMP - INTERVAL '1' DAY AND message_text LIKE '%ORA-%'
ORDER  BY originating_timestamp DESC FETCH FIRST 5 ROWS ONLY;
```

執行結果（實測）：

```text
TS                MESSAGE_TEXT
----------------- --------------------------------------------------------------------------------
2026-12-31 03:08  ORA-439 signalled during: ALTER DATABASE MOVE DATAFILE '/opt/oracle/oradata/FREE
                  /FREEPDB1/app_small01.dbf'
                    TO '/opt/oracle/oradata/FREE/FREEPDB1/app_small01_new.dbf'...

2026-12-31 03:08  ORA-01653: unable to increase tablespace APP_DATA [FREEPDB1]  by 1MB during inse
                  rt or update on table LAB.BIG_T

2026-12-31 03:08  ORA-01653: unable to increase tablespace APP_DATA [FREEPDB1]  by 8MB during inse
                  rt or update on table LAB.BIG_T

2026-12-31 03:08  ORA-32771 signalled during: ALTER TABLESPACE app_data ADD DATAFILE '/opt/oracle/
                  oradata/FREE/FREEPDB1/x.dbf' SIZE 10M...

2026-12-31 03:08  Errors in file /opt/oracle/diag/rdbms/free/FREE/trace/FREE_ora_5838.trc:
                  ORA-65020: pluggable database T1 already closed

5 rows selected.
```

### 6-4 現在大家在等什麼

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
COL wait_class FORMAT a14
SELECT NVL(DECODE(state, 'WAITING', event), 'ON CPU') AS event,
       DECODE(state, 'WAITING', wait_class) AS wait_class, COUNT(*)
FROM   v$session WHERE type = 'USER' AND (wait_class <> 'Idle' OR state <> 'WAITING')
GROUP  BY NVL(DECODE(state, 'WAITING', event), 'ON CPU'), DECODE(state, 'WAITING', wait_class);
SELECT wait_class, total_waits, ROUND(time_waited/100, 1) sec
FROM   v$system_wait_class WHERE wait_class <> 'Idle' ORDER BY time_waited DESC FETCH FIRST 5 ROWS ONLY;
```

執行結果（實測）：

```text
EVENT                              WAIT_CLASS       COUNT(*)
---------------------------------- -------------- ----------
ON CPU                                                     1

1 row selected.

WAIT_CLASS     TOTAL_WAITS        SEC
-------------- ----------- ----------
Other                20594       13.4
System I/O            8680        2.9
User I/O             26275        2.5
Concurrency           1032        1.6
Application            247         .2

5 rows selected.
```

### 6-5 AWR 快照與報告

> 授權：在 EE 使用 AWR、ASH、ADDM 需要 **Diagnostics Pack**；SE2 不提供。官方授權表顯示 Free 版可使用。

> **[環境異動]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
EXEC DBMS_WORKLOAD_REPOSITORY.CREATE_SNAPSHOT
SELECT COUNT(*) FROM cdb_objects;
EXEC DBMS_WORKLOAD_REPOSITORY.CREATE_SNAPSHOT
COL begin_time FORMAT a17
SELECT snap_id, TO_CHAR(begin_interval_time, 'YYYY-MM-DD HH24:MI') begin_time
FROM   dba_hist_snapshot WHERE dbid = (SELECT dbid FROM v$database) ORDER BY snap_id DESC FETCH FIRST 3 ROWS ONLY;
```

執行結果（實測）：

```text
PL/SQL procedure successfully completed.

  COUNT(*)
----------
    145921

1 row selected.

PL/SQL procedure successfully completed.

   SNAP_ID BEGIN_TIME
---------- -----------------
         2 2026-12-31 03:16
         1 2026-12-31 03:08

2 rows selected.
```

### 6-6 耗用資源最多的 SQL

> **[唯讀查詢]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
COL sql_text FORMAT a60
SELECT sql_id, executions, ROUND(elapsed_time/1e6, 2) AS sec, buffer_gets, SUBSTR(sql_text, 1, 60) sql_text
FROM   v$sql WHERE parsing_schema_name = 'LAB'
ORDER  BY elapsed_time DESC FETCH FIRST 5 ROWS ONLY;
```

執行結果（實測）：

```text
SQL_ID        EXECUTIONS        SEC BUFFER_GETS SQL_TEXT
------------- ---------- ---------- ----------- ------------------------------------------------------------
3qkhfbf2kyvhk          1        .03        1477 SELECT POS+1 POS, VAL, NONNULLS, NDV, SPLIT, RSIZE, ROWCNT,
0n2sq40k21u1k          1        .02         443 select substrb(dump(val,16,0,64),1,240) ep,  freq, cdn, ndv,
2f002z1xcdb8a          8        .01         164 SELECT VALUE FROM SYS.NLS_SESSION_PARAMETERS WHERE PARAMETER
5w5npw9bvu8bt          8          0          11 SELECT VALUE FROM SYS.NLS_SESSION_PARAMETERS WHERE PARAMETER
f37ffk7tg76c7         20          0           0 select 'q''"' || SYS_CONTEXT('USERENV', 'CURRENT_USER') || '

5 rows selected.
```

### 6-7 每日健康檢查腳本

完整腳本：[healthcheck.sql](../15-Labs/scripts/healthcheck.sql)，全部為唯讀查詢。

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `adrci> show alert -tail -f` | 持續追蹤 alert log |
| `adrci> purge -age 43200 -type trace` | 刪除 30 天前的 trace（單位是分鐘），屬異動操作 |
| `CREATE_SNAPSHOT` | 立即產生 AWR 快照 |
| `@?/rdbms/admin/awrrpt.sql` | 互動式產生 AWR 報告 |
| `@?/rdbms/admin/spcreate.sql` | 安裝 Statspack |

## 8. 執行結果判讀

- **6-2**：`ORA 800` 是 `Set Priority Failed`，代表 LGWR、VKTM 在此容器內無法提高 OS 執行優先順序，是容器環境的限制。真實環境看到 incident 時，要用 `show incident -mode detail` 查明原因。
- **6-3**：有 ORA- 不一定嚴重。ORA-00600、ORA-07445、ORA-04031、ORA-01578 要立即處理。實驗中重啟或故意製造的錯誤也會出現。
- **6-4**：閒置環境幾乎沒有資料。出現多個 session 等同一事件，就是調查方向。
- **AWR 報告先看**：`DB Time` 與 `Elapsed` 的比值（平均活動 session 數）→ `Top 10 Foreground Events` → `SQL ordered by Elapsed Time`。

## 9. 實務應用

| 每日檢查 | 門檻範例 |
|---|---|
| Instance 與 PDB 狀態 | 全部 `READ WRITE` |
| Alert log 新增 ORA- | 0 或已知 |
| Tablespace 對 max 使用率 | < 85% |
| FRA（扣除可回收） | < 80% |
| 檔案系統 | < 85% |
| 最近一次備份 | 24 小時內成功 |
| INVALID 物件 | 與基準一致 |
| Processes 使用率 | < 80% |

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| Buffer cache hit ratio 99% 就沒問題 | 爛 SQL 反覆讀記憶體，命中率也會很高 |
| 所有 wait event 都要消除 | 看占 DB time 的比例 |
| 有安裝就能用 AWR | 功能可用不等於有授權 |
| `STATUS=INACTIVE` 的 session 應該清掉 | 連線池正常就會有大量閒置 session |

## 11. 風險與注意事項

- 沒有授權時，設定 `CONTROL_MANAGEMENT_PACK_ACCESS=NONE`，並避免查詢 `DBA_HIST_`、`V$ACTIVE_SESSION_HISTORY`。
- Trace 檔可能含有 SQL 與資料內容，對外提供前先檢查。
- 刪除舊 trace 用 ADRCI，不要直接刪除整個 `diag` 目錄。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「看 top five event」 | AWR 報告的主要等待事件 |
| 「DB time」 | 資料庫工作總時間 |
| 「六百錯誤」 | ORA-00600，內部錯誤，要找 Oracle Support |

## 13. 重點摘要

- 出事先看 alert log。
- 效能看時間：CPU 加等待。
- AWR、ASH、ADDM 需要授權，SE2 或無授權可用 Statspack。

## 14. 實作練習

1. 執行健康檢查腳本，記錄目前環境的基準值。
2. 製造一次 blocking，用 6-4 觀察等待事件。

## 15. 自我測驗

1. （觀念）`SQL*Net message from client` 時間很長，代表資料庫慢嗎？
2. （觀念）AWR 與 ASH 的差別？
3. （情境）使用者說昨天下午三點很慢，現在正常，要看什麼？

<details><summary>答案與解析</summary>

1. 不是，資料庫在等用戶端送下一個請求。
2. AWR 是定期的整體統計快照；ASH 是每秒對活動 session 的取樣，適合分析短時間問題。
3. 有授權看 AWR 與 ASH 該時段資料，與前一天同時段比較；沒有授權則看 Statspack、alert log 與 OS 監控。

</details>

## 16. 延伸閱讀

- [Database Performance Tuning Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/tgdba/index.html)
- [Database Administrator's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/admin/index.html)：Diagnosing and Resolving Problems
- [Licensing Information (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/dblic/Licensing-Information.html)

---

上一章：[自動維護工作與維護窗口](04-Automated-Maintenance.md) ｜ [回首頁](../README.md) ｜ 下一章：[SQL Tuning 與存取路徑](06-SQL-Tuning-Basics.md)

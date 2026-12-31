# 自動維護工作與維護窗口

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P1** | 45 分鐘 | 26、27 | 需要 |

**先備章節**：[資料字典與動態效能視圖](../09-Database-Objects/02-Data-Dictionary.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 說出三種預設自動維護工作與執行時間。
- 說明 Scheduler、window、AutoTask 的關係。
- 查詢執行狀況、調整窗口、停用或啟用工作。
- 對應課程單元「自動維護工作概述」「自動維護工作之管理工作與窗口」。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| Automated Maintenance Task（AutoTask） | 自動維護工作 | Oracle 內建、定期執行的維護作業 |
| Maintenance window | 維護窗口 | 允許這些工作執行的時段 |
| Window group | 窗口群組 | 一組窗口，如 `MAINTENANCE_WINDOW_GROUP` |
| `DBMS_SCHEDULER` | 排程套件 | Oracle 的排程引擎，角色類似 SQL Server Agent |
| Optimizer statistics | 最佳化統計資訊 | 表格列數、欄位分布等，供 optimizer 估算 |
| Stale statistics | 過期統計 | 資料異動超過門檻（預設約 10%） |
| Segment Advisor | 區段建議程式 | 找出可回收空間的物件 |
| SQL Tuning Advisor | SQL 調校建議程式 | 分析高負載 SQL 並提出建議 |

## 3. 基本觀念

| 工作 | 做什麼 | 沒有它會怎樣 |
|---|---|---|
| `auto optimizer stats collection` | 收集過期或缺少的統計 | 執行計畫逐漸變差 |
| `auto space advisor` | 分析可回收空間 | 沒有空間建議，影響較小 |
| `sql tuning advisor` | 分析高負載 SQL | 沒有自動建議 |

**最重要的是第一項。** 它相當於 MSSQL 的 auto update statistics，但 Oracle 主要集中在窗口批次執行，而不是查詢當下觸發。

SQL Tuning Advisor 屬於 Tuning Pack，**EE 需要額外授權**。沒有授權時，應停用該工作並設定 `CONTROL_MANAGEMENT_PACK_ACCESS`。

## 4. 運作原理

1. Scheduler 有七個預設窗口，`MONDAY_WINDOW` 到 `SUNDAY_WINDOW`。
2. 窗口開啟時，AutoTask 判斷哪些工作要執行，產生 `ORA$AT_` 開頭的 job。
3. 執行資源受 Resource Manager 的維護計畫限制，避免影響業務。
4. 窗口關閉時，尚未完成的統計工作會停止，下次優先處理未完成的物件。

預設時間：週一到週五 22:00 起 4 小時；週六、週日 06:00 起 20 小時。實際值以查詢結果為準，許多公司會調整。

## 5. 架構圖

```mermaid
flowchart TB
    W["Window<br/>MONDAY_WINDOW 22:00，4 小時"] --> G["MAINTENANCE_WINDOW_GROUP"]
    G --> AT["AutoTask"]
    AT --> S["統計收集"]
    AT --> P["Space Advisor"]
    AT --> Q["SQL Tuning Advisor<br/>需 Tuning Pack"]
    RM["Resource Plan"] -. "限制資源" .-> AT
```

## 6. 實際操作

### 6-1 工作與狀態

> **[唯讀查詢]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
COL client_name FORMAT a34
SELECT client_name, status FROM dba_autotask_client;
SHOW PARAMETER control_management_pack
```

執行結果（實測）：

```text
CLIENT_NAME                        STATUS
---------------------------------- --------
auto optimizer stats collection    ENABLED
auto space advisor                 ENABLED
sql tuning advisor                 ENABLED

3 rows selected.

NAME                                 TYPE        VALUE
------------------------------------ ----------- ------------------------------
control_management_pack_access       string      DIAGNOSTIC+TUNING
```

### 6-2 窗口時間

> **[唯讀查詢]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
COL window_name FORMAT a18
COL repeat_interval FORMAT a58
COL duration FORMAT a14
SELECT window_name, repeat_interval, duration, enabled FROM dba_scheduler_windows ORDER BY enabled DESC, window_name;
```

執行結果（實測）：

```text
WINDOW_NAME        REPEAT_INTERVAL                                            DURATION       ENABL
------------------ ---------------------------------------------------------- -------------- -----
FRIDAY_WINDOW      freq=daily;byday=FRI;byhour=22;byminute=0; bysecond=0      +000 04:00:00  TRUE
MONDAY_WINDOW      freq=daily;byday=MON;byhour=22;byminute=0; bysecond=0      +000 04:00:00  TRUE
SATURDAY_WINDOW    freq=daily;byday=SAT;byhour=6;byminute=0; bysecond=0       +000 20:00:00  TRUE
SUNDAY_WINDOW      freq=daily;byday=SUN;byhour=6;byminute=0; bysecond=0       +000 20:00:00  TRUE
THURSDAY_WINDOW    freq=daily;byday=THU;byhour=22;byminute=0; bysecond=0      +000 04:00:00  TRUE
TUESDAY_WINDOW     freq=daily;byday=TUE;byhour=22;byminute=0; bysecond=0      +000 04:00:00  TRUE
WEDNESDAY_WINDOW   freq=daily;byday=WED;byhour=22;byminute=0; bysecond=0      +000 04:00:00  TRUE
WEEKEND_WINDOW     freq=daily;byday=SAT;byhour=0;byminute=0;bysecond=0        +002 00:00:00  FALSE
WEEKNIGHT_WINDOW   freq=daily;byday=MON,TUE,WED,THU,FRI;byhour=22;byminute=0; +000 08:00:00  FALSE
                    bysecond=0

9 rows selected.
```

### 6-3 最近執行紀錄

> **[唯讀查詢]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
COL client_name FORMAT a32
COL job_status FORMAT a10
COL started FORMAT a17
SELECT client_name, job_status, TO_CHAR(job_start_time, 'YYYY-MM-DD HH24:MI') AS started, job_duration
FROM   dba_autotask_job_history ORDER BY job_start_time DESC FETCH FIRST 5 ROWS ONLY;
```

執行結果（實測）：

```text
no rows selected
```

### 6-4 調整窗口與停用工作

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
BEGIN
  DBMS_SCHEDULER.DISABLE('MONDAY_WINDOW');
  DBMS_SCHEDULER.SET_ATTRIBUTE('MONDAY_WINDOW', 'DURATION', NUMTODSINTERVAL(2, 'HOUR'));
  DBMS_SCHEDULER.ENABLE('MONDAY_WINDOW');
  DBMS_AUTO_TASK_ADMIN.DISABLE(client_name => 'sql tuning advisor', operation => NULL, window_name => NULL);
END;
/
COL client_name FORMAT a34
SELECT client_name, status FROM dba_autotask_client;
```

執行結果（實測）：

```text
PL/SQL procedure successfully completed.

CLIENT_NAME                        STATUS
---------------------------------- --------
auto optimizer stats collection    ENABLED
auto space advisor                 ENABLED
sql tuning advisor                 DISABLED

3 rows selected.
```


### 6-5 手動收集統計

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
UPDATE orders SET amount = amount + 1 WHERE MOD(order_id, 5) = 0;
COMMIT;
SELECT table_name, num_rows, stale_stats, last_analyzed FROM user_tab_statistics WHERE table_name = 'ORDERS';
EXEC DBMS_STATS.GATHER_TABLE_STATS(USER, 'ORDERS')
SELECT table_name, stale_stats FROM user_tab_statistics WHERE table_name = 'ORDERS';
```

執行結果（實測）：

```text
20000 rows updated.

Commit complete.

TABLE_NAME             NUM_ROWS STALE_S LAST_ANALYZED
-------------------- ---------- ------- ------------------
ORDERS                    99999 YES     31-DEC-26

1 row selected.

PL/SQL procedure successfully completed.

TABLE_NAME           STALE_S
-------------------- -------
ORDERS               NO

1 row selected.
```

### 6-6 建立自己的排程

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
BEGIN
  DBMS_SCHEDULER.CREATE_JOB(
    job_name        => 'LAB.JOB_DEMO',
    job_type        => 'PLSQL_BLOCK',
    job_action      => 'BEGIN DBMS_STATS.GATHER_TABLE_STATS(''LAB'',''ORDERS''); END;',
    repeat_interval => 'FREQ=DAILY;BYHOUR=2',
    enabled         => TRUE);
  DBMS_SCHEDULER.RUN_JOB('LAB.JOB_DEMO');
END;
/
COL job_name FORMAT a10
COL next_run FORMAT a18
SELECT job_name, enabled, state, TO_CHAR(next_run_date, 'YYYY-MM-DD HH24:MI') next_run FROM dba_scheduler_jobs WHERE job_name = 'JOB_DEMO';
SELECT job_name, status, error# FROM dba_scheduler_job_run_details WHERE job_name = 'JOB_DEMO';
EXEC DBMS_SCHEDULER.DROP_JOB('LAB.JOB_DEMO')
```

執行結果（實測）：

```text
PL/SQL procedure successfully completed.

JOB_NAME   ENABL STATE           NEXT_RUN
---------- ----- --------------- ------------------
JOB_DEMO   TRUE  SCHEDULED       2026-12-31 02:16

1 row selected.

JOB_NAME   STATUS                             ERROR#
---------- ------------------------------ ----------
JOB_DEMO   SUCCEEDED                               0

1 row selected.

PL/SQL procedure successfully completed.
```

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `DBMS_AUTO_TASK_ADMIN` | 管理 AutoTask 的啟用與停用 |
| `repeat_interval` | 日曆語法，如 `FREQ=WEEKLY;BYDAY=SAT;BYHOUR=2` |
| `NUMTODSINTERVAL(2,'HOUR')` | 產生 2 小時的 interval |
| `FLUSH_DATABASE_MONITORING_INFO` | 立即把異動計數寫入字典，讓 `STALE_STATS` 反映最新狀況。一般使用者沒有權限，由 DBA 執行 |

## 8. 執行結果判讀

- **6-3**：若沒有紀錄，表示還沒經過任何窗口，新環境常見。
- **6-5**：異動 20% 後 `STALE_STATS=YES`，重新收集後變成 `NO`。
- 正式環境要特別注意 `JOB_STATUS` 是否經常為 `STOPPED`，代表窗口太短，統計一直沒收集完。

## 9. 實務應用

- 夜間批次剛好在 22:00 開始？把統計窗口移到批次**之後**，才能收集到最新資料分布。
- 大量載入後手動收集統計，不必等窗口。
- 全天營運的系統，將長窗口拆成多個短窗口。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| 自動統計會收集所有表 | 只處理缺少或過期的 |
| 停用自動統計可避免計畫改變 | 長期會更糟，應用 SQL Plan Management 控制 |
| 窗口設定在 root 就全部生效 | 各 PDB 可有自己的設定，要逐一確認 |

## 11. 風險與注意事項

- 重新收集統計可能改變執行計畫。舊統計預設保留 31 天，可用 `DBMS_STATS.RESTORE_TABLE_STATS` 還原。
- 窗口期間 CPU 與 I/O 增加，避免與備份重疊。
- 沒有 Tuning Pack 授權，不要使用 SQL Tuning Advisor。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「autotask 有沒有跑」 | 查 `DBA_AUTOTASK_JOB_HISTORY` |
| 「window 開太短」 | 工作做不完 |

## 13. 重點摘要

- 三大工作：統計、空間建議、SQL 調校建議。
- Window 決定何時，AutoTask 決定做什麼，Resource Plan 決定用多少資源。
- 統計收集是最不能忽略的一項。

## 14. 實作練習

1. 建立每週六 03:00 執行 1 小時的窗口，並加入 `MAINTENANCE_WINDOW_GROUP`。
2. 找出 LAB schema 所有過期的統計。

<details><summary>參考答案</summary>

1. 用 `DBMS_SCHEDULER.CREATE_WINDOW`（`resource_plan`、`repeat_interval`、`duration`），再以 `DBMS_SCHEDULER.ADD_GROUP_MEMBER` 加入群組。
2. `SELECT table_name FROM dba_tab_statistics WHERE owner='LAB' AND stale_stats='YES';`

</details>

## 15. 自我測驗

1. （觀念）Window 與 job 的差別？
2. （情境）週一早上某 SQL 突然變慢，週末沒有改程式，可能原因與查法？

<details><summary>答案與解析</summary>

1. Window 是一段時間與資源計畫；job 是實際要執行的工作。
2. 週末窗口重新收集統計，執行計畫改變。查 `LAST_ANALYZED`、比較計畫，必要時還原舊統計或建立 SQL plan baseline。

</details>

## 16. 延伸閱讀

- [Database Administrator's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/admin/index.html)：Managing Automated Database Maintenance Tasks
- [SQL Tuning Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/tgsql/index.html)：Optimizer Statistics

---

上一章：[資料載入與傳輸](03-Data-Movement.md) ｜ [回首頁](../README.md) ｜ 下一章：[監控、診斷與健康檢查](05-Monitoring-and-Diagnostics.md)

# 空間使用、回收與 Undo 管理

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P1** | 75 分鐘 | 16、17 | 需要 |

**先備章節**：[交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md)、[Tablespace、Datafile 與邏輯儲存結構](01-Tablespace-and-Datafile.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 說明 HWM，以及為什麼刪除資料後空間沒有歸還。
- 使用 shrink、move 等方式回收空間，並知道副作用。
- 管理 undo：`UNDO_RETENTION`、active／unexpired／expired 的意義。
- 處理 ORA-01555、ORA-30036、ORA-01652。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| HWM | High Water Mark | Segment 曾經使用到的最高位置 |
| Shrink | 收縮 | 把列往前搬並降低 HWM |
| Row movement | 列搬移 | 允許資料列改變 ROWID |
| Row migration / chaining | 列遷移／串接 | 更新後放不下而搬走／一列大到跨多個 block |
| PCTFREE | 保留百分比 | 每個 block 保留給未來更新的空間 |
| Undo retention | 還原保留時間 | 希望 undo 在提交後保留幾秒 |
| Active / Unexpired / Expired | 使用中／未過期／已過期 | Undo extent 的三種狀態 |
| Compression | 壓縮 | 減少空間占用 |
| Resumable | 可恢復 | 空間不足時暫停而不是失敗 |

## 3. 基本觀念

### 刪除資料不等於釋放空間

`DELETE` 只是把列標記為刪除，block 仍屬於該 segment。空間會給同一張表後續的 INSERT 使用，但不會還給 tablespace，**HWM 也不會下降**。所以刪到剩一筆的大表，全表掃描仍然很慢。

| 方法 | 降低 HWM | 需要額外空間 | 索引 | 限制 |
|---|---|---|---|---|
| `SHRINK SPACE` | 是 | 很少 | 保持有效 | 需 ASSM 與 row movement |
| `MOVE` | 是 | 約等於新表大小 | **失效，需 rebuild** | 期間阻擋 DML |
| `MOVE ONLINE` | 是 | 約等於新表大小 | 自動維護 | Heap table 自 12.2 起，SE2 沒有此功能 |
| `TRUNCATE` | 是 | 無 | 有效 | 資料全部刪除 |

### Undo 的兩個用途決定保留策略

- 未提交的交易：undo **必須**保留（Active）。
- 已提交的交易：理論上可丟，但其他長查詢可能還需要（Unexpired）。
- 超過保留時間：可以重複使用（Expired）。

## 4. 運作原理

### Undo 空間的使用順序

新交易需要 undo extent 時：

1. 使用 Expired extent。
2. 沒有就擴展 datafile（若可 autoextend）。
3. 再不行，**搶用 Unexpired extent**：這時長查詢可能出現 ORA-01555。
4. 連 Unexpired 都沒有，全是 Active：DML 失敗，得到 ORA-30036。

若設定 `RETENTION GUARANTEE`，第 3 步不會發生，改由 DML 失敗。等於選擇「保護查詢」還是「保護異動」。

`UNDO_RETENTION` 是**目標值**，不是保證。Undo tablespace 固定大小時，系統會自動調整實際保留時間，可由 `V$UNDOSTAT.TUNED_UNDORETENTION` 查詢。

### TEMP 何時使用

排序、hash join、建立索引等操作，PGA 工作區放不下時會溢寫到 TEMP。ORA-01652 常出現在 TEMP，多半是 SQL 寫法不當（例如缺少 join 條件），不一定是空間太小。

## 5. 流程圖

```mermaid
flowchart TD
    A["交易需要新的 undo extent"] --> B{"有 Expired？"}
    B -- 有 --> Z["使用它"]
    B -- 沒有 --> C{"Datafile 可延伸？"}
    C -- 可以 --> Z
    C -- 不行 --> D{"有 Unexpired 且<br/>未設定 GUARANTEE？"}
    D -- 有 --> E["覆寫 Unexpired<br/>長查詢可能 ORA-01555"]
    D -- 沒有 --> F["DML 失敗 ORA-30036"]
```

## 6. 實際操作

### 6-1 DELETE 之後空間沒有變化

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
CREATE TABLE hwm_demo AS SELECT * FROM orders;
SELECT blocks, bytes/1024/1024 mb FROM user_segments WHERE segment_name = 'HWM_DEMO';
DELETE FROM hwm_demo WHERE order_id > 1000;
COMMIT;
SELECT blocks, bytes/1024/1024 mb FROM user_segments WHERE segment_name = 'HWM_DEMO';
ALTER TABLE hwm_demo ENABLE ROW MOVEMENT;
ALTER TABLE hwm_demo SHRINK SPACE;
SELECT blocks, bytes/1024/1024 mb FROM user_segments WHERE segment_name = 'HWM_DEMO';
```

執行結果（實測）：

```text
Table created.

    BLOCKS         MB
---------- ----------
       512          4

1 row selected.

99000 rows deleted.

Commit complete.

    BLOCKS         MB
---------- ----------
       512          4

1 row selected.

Table altered.

Table altered.

    BLOCKS         MB
---------- ----------
         8      .0625

1 row selected.
```

### 6-2 MOVE 會讓索引失效

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
CREATE INDEX ix_hwm ON hwm_demo (order_id);
ALTER TABLE hwm_demo MOVE;
SELECT index_name, status FROM user_indexes WHERE table_name = 'HWM_DEMO';
ALTER INDEX ix_hwm REBUILD;
SELECT index_name, status FROM user_indexes WHERE table_name = 'HWM_DEMO';
DROP TABLE hwm_demo PURGE;
```

執行結果（實測）：

```text
Index created.

Table altered.

INDEX_NAME
--------------------------------------------------------------------------------------------------------------------------------
STATUS
--------
IX_HWM
UNUSABLE

1 row selected.

Index altered.

INDEX_NAME
--------------------------------------------------------------------------------------------------------------------------------
STATUS
--------
IX_HWM
VALID

1 row selected.

Table dropped.
```

### 6-3 查看 undo 設定與狀態

> **[唯讀查詢]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
SHOW PARAMETER undo
SELECT tablespace_name, status, COUNT(*) extents, ROUND(SUM(bytes)/1024/1024, 1) mb
FROM   dba_undo_extents GROUP BY tablespace_name, status ORDER BY 2;
SELECT TO_CHAR(end_time, 'HH24:MI') t, undoblks, maxquerylen, ssolderrcnt, nospaceerrcnt, tuned_undoretention
FROM   v$undostat ORDER BY end_time DESC FETCH FIRST 3 ROWS ONLY;
```

執行結果（實測）：

```text
NAME                                 TYPE        VALUE
------------------------------------ ----------- ------------------------------
temp_undo_enabled                    boolean     FALSE
undo_management                      string      AUTO
undo_retention                       integer     900
undo_tablespace                      string      UNDOTBS1

TABLESPACE_NAME                STATUS       EXTENTS         MB
------------------------------ --------- ---------- ----------
UNDOTBS1                       EXPIRED           26        1.6
UNDOTBS1                       UNEXPIRED        115       25.9

2 rows selected.

T       UNDOBLKS MAXQUERYLEN SSOLDERRCNT NOSPACEERRCNT TUNED_UNDORETENTION
----- ---------- ----------- ----------- ------------- -------------------
03:08       1341           0           0             0                 900

1 row selected.
```

### 6-4 誰正在使用大量 undo

> **[唯讀查詢]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
SELECT s.sid, s.serial#, s.username, t.used_ublk, t.used_urec, t.start_time
FROM   v$transaction t JOIN v$session s ON s.taddr = t.addr
ORDER  BY t.used_ublk DESC;
```

執行結果（實測）：

```text
no rows selected
```

### 6-5 誰正在使用 TEMP

> **[唯讀查詢]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
SELECT tablespace_name, tablespace_size/1048576 mb, free_space/1048576 free_mb FROM dba_temp_free_space;
SELECT s.sid, s.username, u.segtype, u.blocks FROM v$tempseg_usage u JOIN v$session s ON s.saddr = u.session_addr;
```

執行結果（實測）：

```text
TABLESPACE_NAME                        MB    FREE_MB
------------------------------ ---------- ----------
TEMP                                   20         19

1 row selected.

no rows selected
```

### 6-6 切換 undo tablespace

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
CREATE UNDO TABLESPACE undotbs2
  DATAFILE '/opt/oracle/oradata/FREE/FREEPDB1/undotbs2_01.dbf' SIZE 50M AUTOEXTEND ON MAXSIZE 200M;
ALTER SYSTEM SET undo_tablespace = undotbs2;
SHOW PARAMETER undo_tablespace
ALTER SYSTEM SET undo_tablespace = undotbs1;
```

執行結果（實測）：

```text
Tablespace created.

System altered.

NAME                                 TYPE        VALUE
------------------------------------ ----------- ------------------------------
undo_tablespace                      string      UNDOTBS2

System altered.
```


### 6-7 23ai／26ai：收縮 tablespace

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
CREATE TABLESPACE shr_ts DATAFILE '/opt/oracle/oradata/FREE/FREEPDB1/shr_ts01.dbf' SIZE 60M;
ALTER USER lab QUOTA UNLIMITED ON shr_ts;
CREATE TABLE lab.s1 TABLESPACE shr_ts AS SELECT * FROM lab.orders;
CREATE TABLE lab.s2 TABLESPACE shr_ts AS SELECT * FROM lab.orders;
DROP TABLE lab.s1 PURGE;
SELECT bytes/1048576 mb FROM dba_data_files WHERE tablespace_name = 'SHR_TS';
SET SERVEROUTPUT ON
EXEC DBMS_SPACE.SHRINK_TABLESPACE('SHR_TS')
SELECT bytes/1048576 mb FROM dba_data_files WHERE tablespace_name = 'SHR_TS';
DROP TABLESPACE shr_ts INCLUDING CONTENTS AND DATAFILES;
```

執行結果（實測）：

```text
Tablespace created.

User altered.

Table created.

Table created.

Table dropped.

        MB
----------
        60

1 row selected.

-------------------SHRINK RESULT-------------------
Total Moved Objects: 0
Total Moved Size(GB): 0
Original Datafile Size(GB): .06
New Datafile Size(GB): .01
Process Time: +00 00:00:02.348492

PL/SQL procedure successfully completed.

        MB
----------
        15

1 row selected.

Tablespace dropped.
```

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `SHRINK SPACE COMPACT` | 只整理資料、不降低 HWM，可在尖峰時段先做 |
| `SHRINK SPACE CASCADE` | 連同索引一起收縮 |
| `V$UNDOSTAT` | 每 10 分鐘一列。`SSOLDERRCNT` 是 ORA-01555 次數，`NOSPACEERRCNT` 是空間不足次數 |
| `MAXQUERYLEN` | 該時段最長查詢秒數，可作為 `UNDO_RETENTION` 的參考 |
| `DBMS_SPACE.SHRINK_TABLESPACE` | 23ai 新增。19c 要手動 `MOVE` 物件再 `RESIZE` |

## 8. 執行結果判讀

- **6-1**：刪掉 99% 資料後 `MB` 完全沒變，`SHRINK` 後才下降。
- **6-2**：`MOVE` 後索引為 `UNUSABLE`，此時依賴它的查詢會改走全表掃描，或 DML 直接失敗。
- **6-3**：若 `UNEXPIRED` 接近整個 tablespace，`EXPIRED` 很少，代表 undo 空間偏緊。`SSOLDERRCNT` 大於 0 就要調查。
- **6-7**：輸出會說明移動了哪些物件、收縮前後的大小。

## 9. 實務應用

- 清理歷史資料後，評估是否值得 shrink。若表會再長回來，就不必做。
- 批次更新前，用測試資料的 `USED_UBLK` 推估 undo 需求。
- 長期方案是用 partitioning，直接 drop 舊 partition（EE 需額外授權）。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| 設定 `UNDO_RETENTION=86400` 就能保留一天 | 空間不夠時仍會被覆寫 |
| ORA-01555 就是把 undo 加大 | 也可能是查詢太慢或在迴圈中頻繁 COMMIT |
| 定期 rebuild 所有索引是好習慣 | 多數沒有必要，會產生大量 redo |
| TEMP 使用率 100% 就是問題 | TEMP extent 配置後會重複利用，要看實際使用中的量 |

## 11. 風險與注意事項

- Shrink 與 move 會產生大量 redo，影響 archive log 空間與 Data Guard 傳輸。
- 執行 `MOVE` 前先列出該表索引，完成後逐一確認 `STATUS`。
- 切換 undo tablespace 後，舊的要等其中的交易全部結束才能刪除。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「HWM 沒有降」 | 刪除後空間未回收，全表掃描仍讀到舊位置 |
| 「undo 被 steal」 | Unexpired extent 被新交易搶用 |
| 「開 resumable」 | 空間不足時讓作業暫停等待處理 |

## 13. 重點摘要

- `DELETE` 不還空間，要 shrink 或 move。
- `MOVE` 後檢查索引。
- Undo 狀態：Active 必留、Unexpired 盡量留、Expired 可用。
- `UNDO_RETENTION` 是目標不是保證，除非設定 GUARANTEE。

## 14. 實作練習

1. 建立一張 10 萬筆的表，刪除一半，比較刪除前後與 shrink 後的全表掃描 `consistent gets`。
2. 用 `V$UNDOSTAT` 計算每秒產生的 undo block，估算保留 1 小時需要多少空間。

<details><summary>參考答案</summary>

2. 公式：`UNDO_RETENTION × 每秒 undo block × block size`。例如每秒 100 個 8 KB block，保留 3600 秒，約 2.7 GB。

</details>

## 15. 自我測驗

1. （觀念）為什麼 `DELETE` 後查詢 `COUNT(*)` 還是一樣慢？
2. （觀念）`RETENTION GUARANTEE` 的代價是什麼？
3. （情境）夜間報表出現 ORA-01555，undo tablespace 使用率 95% 且固定大小，先查什麼？
4. （情境）`MOVE` 一張表後，應用程式回報 ORA-01502，原因？

<details><summary>答案與解析</summary>

1. HWM 沒有下降，仍讀取所有 block。
2. Undo 不足時，DML 會失敗，而不是犧牲查詢。
3. `V$UNDOSTAT` 的 `MAXQUERYLEN`、`TUNED_UNDORETENTION` 與同時段的大量異動；再決定加大空間、錯開時段或調校查詢。
4. 索引變成 `UNUSABLE`，需要 `REBUILD`。

</details>

## 16. 延伸閱讀

- [Database Administrator's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/admin/index.html)：Managing Space for Schema Objects、Managing Undo
- [PL/SQL Packages and Types Reference (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/arpls/index.html)：DBMS_SPACE

---

上一章：[Tablespace、Datafile 與邏輯儲存結構](01-Tablespace-and-Datafile.md) ｜ [回首頁](../README.md) ｜ 下一章：[ASM、OMF 與 FRA](03-ASM-OMF-FRA.md)

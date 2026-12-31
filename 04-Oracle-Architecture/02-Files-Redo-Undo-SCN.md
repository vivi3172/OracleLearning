# 實體檔案、Redo、Undo、SCN 與 Checkpoint

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P0** | 90 分鐘 | 1、14、17 | 需要 |

**先備章節**：[交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md)、[Instance、Database、記憶體與背景程序](01-Instance-and-Database.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 說出 datafile、control file、online redo log、archive log、參數檔、密碼檔的內容與損壞影響。
- 徹底分清 redo 與 undo。
- 解釋 SCN、checkpoint、log switch 如何讓資料庫知道「要從哪裡開始復原」。
- 區分 instance recovery 與 media recovery。

## 2. 專有名詞

| 縮寫／英文 | 全名 | 白話解釋 |
|---|---|---|
| Datafile | — | 存放實際資料的檔案 |
| Control file | — | 資料庫的「目錄卡」：記錄所有檔案位置、狀態、SCN 與備份紀錄 |
| Online redo log | — | 循環使用的異動紀錄 |
| Log group / member | — | 一個 group 可有多個內容相同的 member，用來防止單一磁碟損壞 |
| Archived redo log | — | 寫滿後複製保存的 redo log |
| Redo | — | 如何**重做**異動的紀錄 |
| Undo | — | 如何**還原**異動的紀錄（舊值） |
| SCN | System Change Number | 持續遞增的邏輯時鐘 |
| Checkpoint | — | 保證某個 SCN 之前的異動都已寫入 datafile |
| Log switch | — | 寫滿或手動切換到下一個 redo log group |
| Log sequence number | — | 每次 log switch 遞增的編號 |
| Instance recovery | 執行個體復原 | 異常關機後自動執行，使用 online redo log |
| Media recovery | 媒體復原 | 檔案損壞後由 DBA 執行，使用備份加 archive log |
| Roll forward / Rollback | 前滾／回滾 | 重做所有異動／撤銷未提交的異動 |

## 3. 基本觀念

### 檔案一覽

| 檔案 | 內容 | 遺失影響 |
|---|---|---|
| Control file | 檔案清單、SCN、備份紀錄 | 無法 MOUNT。應至少兩份放不同磁碟 |
| Datafile | 表格、索引、undo、字典 | 該 tablespace 無法使用；SYSTEM 遺失則整個資料庫不能開 |
| Online redo log | 最近的異動 | CURRENT group 全部遺失，可能損失已提交的資料 |
| Archive log | 歷史異動 | 復原鏈中斷，只能復原到缺口之前 |
| Tempfile | 排序等暫存 | 不含永久資料，可重建 |
| SPFILE / PFILE | 啟動參數 | 無法 NOMOUNT，但可重建 |
| Password file | SYSDBA 等遠端驗證 | 遠端無法以 SYSDBA 登入 |

Archive log、參數檔、密碼檔不屬於嚴格定義的「database files」，但備份時都要考慮。

### Redo 與 Undo

這是最常混淆的一組。假設 `UPDATE` 把餘額由 1000 改成 900：

| | Redo | Undo |
|---|---|---|
| 記錄 | 「把某個 block 的某位置改成 900」 | 「原本是 1000」 |
| 用途 | 重做，防止資料遺失 | ROLLBACK、讀取一致性、Flashback |
| 存放 | Redo log 檔 | UNDO tablespace（在 datafile 裡） |
| 寫入者 | LGWR | 與一般資料相同，由 DBWn 寫入 |
| 使用時機 | 當機或還原備份後 | 平時就一直在用 |
| 對應 ACID | 持久性 | 原子性與隔離性 |

**Undo 的異動本身也會產生 redo**。所以當機後，Oracle 先用 redo 重建出包含 undo 在內的所有 block，再用 undo 撤銷未提交的交易。

## 4. 運作原理

### SCN 與 Checkpoint

每次提交都會有一個 SCN。資料庫把 checkpoint SCN 記在兩個地方：control file 與每個 datafile 的檔頭。啟動時比對：

- 相同，且上次正常關閉：直接開啟。
- Instance 異常終止：從上次 checkpoint 位置開始套用 online redo log，即 **instance recovery**。
- Datafile 檔頭比 control file **舊**：代表檔案是由備份還原的，需要 **media recovery**。

Checkpoint 越頻繁，復原越快，但平時 I/O 越多。`FAST_START_MTTR_TARGET` 用來指定期望的復原秒數，由系統自動調整。

### Log switch 的過程

1. LGWR 寫滿 group 1，切換到 group 2，sequence 加 1。
2. Group 1 由 `CURRENT` 變成 `ACTIVE`，表示 instance recovery 仍需要它。
3. ARCn 將 group 1 複製成 archive log。
4. Checkpoint 推進後，group 1 變成 `INACTIVE`，才可重複使用。

若下一個 group 仍是 `ACTIVE` 或尚未封存，LGWR 就得等待，alert log 會出現 `Checkpoint not complete` 或 `cannot allocate new log`。

### Instance recovery 兩階段

1. **Roll forward（cache recovery）**：用 redo 重做所有異動，**包含未提交的**。
2. **Rollback（transaction recovery）**：用 undo 撤銷未提交的異動。第一階段完成後資料庫就能開啟，這一步可在背景進行。

## 5. 流程圖

```mermaid
flowchart LR
    subgraph RING["Online Redo Log 循環使用"]
        G1["Group 1<br/>INACTIVE"] --> G2["Group 2<br/>ACTIVE"] --> G3["Group 3<br/>CURRENT"] --> G1
    end
    LG["LGWR"] --> G3
    G2 -- "ARCn" --> AR[("Archive Log<br/>seq 101、102…")]
    AR --> DG["Data Guard 或 PITR 使用"]
```

```mermaid
flowchart TD
    A["異常關機後 STARTUP"] --> B["SMON 讀取 checkpoint 位置"]
    B --> C["Roll forward：以 redo 重做<br/>已提交與未提交的異動"]
    C --> D["開啟資料庫"]
    D --> E["Rollback：以 undo 撤銷<br/>未提交的異動"]
```

## 6. 實際操作

### 6-1 列出所有實體檔案

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
COL name FORMAT a62
SELECT con_id, file#, name, ROUND(bytes/1024/1024) mb FROM v$datafile ORDER BY file#;
SELECT con_id, name FROM v$tempfile;
SELECT name FROM v$controlfile;
COL member FORMAT a45
SELECT l.group#, l.sequence#, l.bytes/1024/1024 mb, l.members, l.archived, l.status, f.member
FROM   v$log l JOIN v$logfile f ON f.group# = l.group# ORDER BY 1;
```

執行結果（實測）：

```text
    CON_ID      FILE# NAME                                                                   MB
---------- ---------- -------------------------------------------------------------- ----------
         1          1 /opt/oracle/oradata/FREE/system01.dbf                                1080
         2          2 /opt/oracle/oradata/FREE/pdbseed/system01.dbf                         290
         1          3 /opt/oracle/oradata/FREE/sysaux01.dbf                                 680
         2          4 /opt/oracle/oradata/FREE/pdbseed/sysaux01.dbf                         400
         1          7 /opt/oracle/oradata/FREE/users01.dbf                                    7
         2          9 /opt/oracle/oradata/FREE/pdbseed/undotbs01.dbf                        100
         1         11 /opt/oracle/oradata/FREE/undotbs01.dbf                                 25
         3         12 /opt/oracle/oradata/FREE/FREEPDB1/system01.dbf                        300
         3         13 /opt/oracle/oradata/FREE/FREEPDB1/sysaux01.dbf                        410
         3         14 /opt/oracle/oradata/FREE/FREEPDB1/undotbs01.dbf                       100
         3         15 /opt/oracle/oradata/FREE/FREEPDB1/users01.dbf                          72

11 rows selected.

    CON_ID NAME
---------- --------------------------------------------------------------
         1 /opt/oracle/oradata/FREE/temp01.dbf
         2 /opt/oracle/oradata/FREE/pdbseed/temp01.dbf
         3 /opt/oracle/oradata/FREE/FREEPDB1/temp01.dbf

3 rows selected.

NAME
--------------------------------------------------------------
/opt/oracle/oradata/FREE/control01.ctl
/opt/oracle/oradata/FREE/control02.ctl

2 rows selected.

    GROUP#  SEQUENCE#         MB    MEMBERS ARC STATUS           MEMBER
---------- ---------- ---------- ---------- --- ---------------- ---------------------------------------------
         1          1        200          1 NO  CURRENT          /opt/oracle/oradata/FREE/redo01.log
         2          0        200          1 YES UNUSED           /opt/oracle/oradata/FREE/redo02.log
         3          0        200          1 YES UNUSED           /opt/oracle/oradata/FREE/redo03.log

3 rows selected.
```

### 6-2 手動 log switch，觀察狀態變化

> **[環境異動]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
SELECT group#, sequence#, status, archived FROM v$log ORDER BY 1;
ALTER SYSTEM SWITCH LOGFILE;
SELECT group#, sequence#, status, archived FROM v$log ORDER BY 1;
ALTER SYSTEM CHECKPOINT;
SELECT group#, sequence#, status, archived FROM v$log ORDER BY 1;
```

執行結果（實測）：

```text
    GROUP#  SEQUENCE# STATUS           ARC
---------- ---------- ---------------- ---
         1          1 CURRENT          NO
         2          0 UNUSED           YES
         3          0 UNUSED           YES

3 rows selected.

System altered.

    GROUP#  SEQUENCE# STATUS           ARC
---------- ---------- ---------------- ---
         1          1 ACTIVE           NO
         2          2 CURRENT          NO
         3          0 UNUSED           YES

3 rows selected.

System altered.

    GROUP#  SEQUENCE# STATUS           ARC
---------- ---------- ---------------- ---
         1          1 INACTIVE         NO
         2          2 CURRENT          NO
         3          0 UNUSED           YES

3 rows selected.
```

### 6-3 查看 archive log 狀態

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
ARCHIVE LOG LIST
COL name FORMAT a75
SELECT sequence#, name, completion_time FROM v$archived_log ORDER BY sequence# DESC FETCH FIRST 3 ROWS ONLY;
```

執行結果（實測）：

```text
Database log mode              Archive Mode
Automatic archival             Enabled
Archive destination            /opt/oracle/product/26ai/dbhomeFree/dbs/arch
Oldest online log sequence     2
Next log sequence to archive   2
Current log sequence           1

 SEQUENCE# NAME                                                                        COMPLETION_TIME
---------- --------------------------------------------------------------------------- ------------------
         1 /opt/oracle/product/26ai/dbhomeFree/dbs/arch1_1_1246941607.dbf              31-DEC-26

1 row selected.
```

### 6-4 SCN 與 checkpoint

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
SELECT current_scn, checkpoint_change# FROM v$database;
SELECT file#, checkpoint_change#, fuzzy, status FROM v$datafile_header WHERE con_id = 1;
SELECT SCN_TO_TIMESTAMP(current_scn) AS now FROM v$database;
```

執行結果（實測）：

```text
CURRENT_SCN CHECKPOINT_CHANGE#
----------- ------------------
    2109788            2109783

1 row selected.

     FILE# CHECKPOINT_CHANGE# FUZ STATUS
---------- ------------------ --- -------
         1            2109783 YES ONLINE
         3            2109783 YES ONLINE
         7            2109783 YES ONLINE
        11            2109783 YES ONLINE

4 rows selected.

NOW
---------------------------------------------------------------------------
31-DEC-26 03.03.57.000000000 AM

1 row selected.
```

### 6-5 一次 UPDATE 產生多少 redo 與 undo

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
SELECT n.name, s.value FROM v$mystat s JOIN v$statname n USING (statistic#)
WHERE  n.name IN ('redo size', 'undo change vector size');
UPDATE orders SET amount = amount + 1 WHERE order_id <= 10000;
SELECT n.name, s.value FROM v$mystat s JOIN v$statname n USING (statistic#)
WHERE  n.name IN ('redo size', 'undo change vector size');
SELECT used_ublk, used_urec FROM v$transaction;
ROLLBACK;
```

執行結果（實測）：

```text
NAME                                                                  VALUE
---------------------------------------------------------------- ----------
redo size                                                               636
undo change vector size                                                 172

2 rows selected.

10000 rows updated.

NAME                                                                  VALUE
---------------------------------------------------------------- ----------
redo size                                                           4619760
undo change vector size                                             1577052

2 rows selected.

 USED_UBLK  USED_UREC
---------- ----------
       151      10547

1 row selected.

Rollback complete.
```

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `ALTER SYSTEM SWITCH LOGFILE` | 立即切換到下一個 group，不等封存完成 |
| `ALTER SYSTEM ARCHIVE LOG CURRENT` | 切換並**等待封存完成**，備份腳本常用 |
| `ALTER SYSTEM CHECKPOINT` | 要求 DBWn 寫出 dirty buffer 並更新 checkpoint |
| `V$LOG` / `V$LOGFILE` | 前者一列一個 group，後者一列一個 member |
| `fuzzy` | `YES` 表示檔案可能含有 checkpoint 之後的異動，開啟中的 datafile 是正常現象 |
| `used_ublk` | 目前交易使用的 undo block 數量 |

## 8. 執行結果判讀

- **6-1**：每個 group 只有 1 個 member 時，該檔損壞就沒有備援。正式環境應該每組至少兩個 member，放在不同磁碟。
- **6-2**：Switch 後，原本的 `CURRENT` 變成 `ACTIVE`，checkpoint 完成後變成 `INACTIVE`。
- **6-3**：`Database log mode: Archive Mode` 表示已開啟封存。`Automatic archival Enabled` 表示由 ARCn 自動處理。
- **6-4**：`checkpoint_change#` 會小於或等於 `current_scn`，兩者的差距就是當機時需要重做的範圍概念。
- **6-5**：前後相減就是這次更新產生的量。Redo 通常比 undo 大，因為 redo 同時記錄了資料異動與 undo 異動。

## 9. 實務應用

- 用 `V$LOG_HISTORY` 統計每小時 log switch 次數。過於頻繁（例如每分鐘多次）通常表示 redo log 太小。
- 大量刪改資料前，預估 archive log 與 undo 空間。
- 規劃備份時，確認 control file、SPFILE、password file 都有納入。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| Redo 用來 ROLLBACK | ROLLBACK 用 undo |
| Redo 只記錄已提交的交易 | 未提交的也記錄，復原時再撤銷 |
| Log switch 等於 checkpoint | Log switch 會**觸發** checkpoint，但兩者是不同的事 |
| `.log` 結尾的 redo log 是可刪的紀錄檔 | 刪除 online redo log 是災難 |
| NOARCHIVELOG 就沒有 redo | 仍有 online redo log，只是不封存 |

## 11. 風險與注意事項

- **絕不可用 OS 指令刪除 online redo log、control file 或 datafile。**
- 刪除 archive log 要用 RMAN 的 `DELETE ARCHIVELOG`，並先確認已備份且 standby 不再需要。
- 從 NOARCHIVELOG 切換到 ARCHIVELOG 要重開到 MOUNT，屬於停機作業。切換後應立即做一次完整備份。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「multiplex control file」 | 多份存放在不同磁碟 |
| 「switch logfile」 | 手動切換 redo log |
| 「crash recovery」 | 就是 instance recovery。單機環境兩詞常混用 |
| 「fuzzy backup」 | 備份期間資料仍在變動，需要靠 redo 才能一致 |

## 13. 重點摘要

- Redo 往前重做，undo 往後還原。
- Control file 是目錄卡，MOUNT 時讀取。
- SCN 是邏輯時鐘，checkpoint 決定復原起點。
- Instance recovery 自動執行；media recovery 需要備份與 DBA。

## 14. 實作練習

1. 連續執行三次 `SWITCH LOGFILE`，記錄 sequence 與 status 的變化。
2. 寫出查詢，統計最近 24 小時每小時的 log switch 次數。


> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
-- 練習 2 參考解答
SELECT TO_CHAR(first_time, 'YYYY-MM-DD HH24') AS hour, COUNT(*) AS switches
FROM   v$log_history
WHERE  first_time > SYSDATE - 1
GROUP  BY TO_CHAR(first_time, 'YYYY-MM-DD HH24') ORDER BY 1;
```

執行結果（實測）：

```text
HOUR            SWITCHES
------------- ----------
2026-12-31 03          3

1 row selected.
```

## 15. 自我測驗

1. （觀念）為什麼 undo 的異動也要產生 redo？
2. （觀念）`ACTIVE` 與 `CURRENT` 的 redo log group 有何差別？
3. （情境）某個 datafile 從昨晚備份還原回來，可以直接開啟資料庫嗎？
4. （情境）Alert log 大量出現 `Checkpoint not complete`，可能的處理方式？

<details><summary>答案與解析</summary>

1. 當機後需要 undo 來撤銷未提交交易，而 undo block 可能還在記憶體沒寫入磁碟，必須能由 redo 重建。
2. `CURRENT` 是 LGWR 正在寫的；`ACTIVE` 已寫完，但 instance recovery 仍需要它。
3. 不行。檔頭 SCN 比 control file 舊，會得到 ORA-01113，需要 `RECOVER` 套用 archive log 與 online redo log。
4. 增加 redo log 大小或組數，並檢查 DBWn 寫入與磁碟速度。

</details>

## 16. 延伸閱讀

- [Database Concepts (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/cncpt/index.html)：Physical Storage Structures
- [Database Administrator's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/admin/index.html)：Managing the Redo Log、Managing Control Files
- 相關章節：[空間與 Undo 管理](../06-Storage/02-Space-and-Undo-Management.md)、[RMAN 備份基礎](../11-Backup-Recovery-HA/01-RMAN-Backup.md)

---

上一章：[Instance、Database、記憶體與背景程序](01-Instance-and-Database.md) ｜ [回首頁](../README.md) ｜ 下一章：[參數檔、啟動與關閉](03-Parameters-Startup-Shutdown.md)

# Restore、Recover 與 Flashback

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P1** | 75 分鐘 | 「學會技能」提及，無獨立單元 | 需要 |

**先備章節**：[RMAN 備份基礎](01-RMAN-Backup.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 分清 restore 與 recover，complete 與 incomplete recovery。
- 完成 datafile 遺失的完整復原，以及 PDB 的時間點復原。
- 依情境選擇適當的 Flashback 技術。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| Restore | 還原 | 從備份把檔案放回來 |
| Recover | 復原 | 用 redo 把檔案前滾到目標時間 |
| Complete recovery | 完整復原 | 恢復到最後一筆已提交交易 |
| Incomplete recovery / PITR | 不完整／時間點復原 | 恢復到過去某時間，之後的資料捨棄 |
| `RESETLOGS` | 重設日誌 | 不完整復原後開啟資料庫的方式 |
| Incarnation | 化身 | 每次 RESETLOGS 產生的新資料庫版本 |
| Flashback | 閃回 | 不用還原備份就回到過去的一組功能 |
| Restore point | 還原點 | 為某個 SCN 取的名稱 |
| Auxiliary instance | 輔助執行個體 | 復原部分資料時使用的暫時 instance |

## 3. 基本觀念

### Restore 與 Recover

| | Restore | Recover |
|---|---|---|
| 動作 | 複製檔案回來 | 套用增量備份與 redo |
| 需要 | 備份 | 增量備份、archived log、online redo |
| 結果 | 備份當時的舊資料 | 更新到目標時間 |

比喻：restore 是拿出上週的存檔，recover 是把這週的修改重做一遍。MSSQL 對應為 `RESTORE DATABASE ... NORECOVERY` 與 `RESTORE LOG ... RECOVERY`。

### 先判斷故障類型

| 情況 | 做法 |
|---|---|
| 主機斷電 | 直接 `STARTUP`，自動 instance recovery |
| Datafile 遺失或損壞 | Restore + complete recovery |
| 少數 block 損壞 | `RECOVER ... BLOCK` |
| 誤刪幾筆資料 | Flashback Query |
| 誤 `DROP TABLE` | Flashback Drop |
| 錯誤批次更新整張表 | Flashback Table |
| 錯誤部署影響整個 PDB | Flashback PDB 或 PDB PITR |

## 4. 運作原理

### Complete recovery

把檔案還原後，依序套用增量備份、archived log、online redo log。已提交的資料**零損失**。非 SYSTEM datafile 可在資料庫開啟時處理，只有該檔案離線。

### Incomplete recovery 與 RESETLOGS

復原到過去的時間後，原來的 redo 已不再適用。`OPEN RESETLOGS` 會重設 log sequence，並建立新的 incarnation，避免新舊 redo 混用。

### Flashback 家族

| 功能 | 依賴什麼 | 影響範圍 |
|---|---|---|
| Flashback Query | Undo | 只查詢 |
| Flashback Table | Undo，需啟用 row movement | 單一或多張表 |
| Flashback Drop | Recycle bin | 被刪除的表 |
| Flashback Database / PDB | Flashback logs（FRA） | 整個資料庫或 PDB |
| Flashback Data Archive | 專用 tablespace | 長期歷史 |

除了 Flashback Drop，都受限於 undo 或 flashback log 的保留時間。**Flashback 不能處理實體檔案遺失**。

版本：Flashback Table 與 Flashback Database 在 SE2 不提供（官方授權表），Flashback Query 與 Flashback Drop 請以授權文件確認。

## 5. 流程圖

```mermaid
flowchart LR
    B["備份<br/>SCN 1000"] -- RESTORE --> F["Datafile<br/>SCN 1000"]
    F -- "RECOVER：增量備份" --> F2["SCN 5000"]
    F2 -- "RECOVER：archived + online redo" --> F3["SCN 9000<br/>最新"]
    F2 -. "UNTIL TIME 停在中途" .-> F4["SCN 7000<br/>OPEN RESETLOGS"]
```

## 6. 實際操作

> 以下會實際刪除檔案與倒回資料，**只能在獨立測試環境執行**。先完成 [RMAN 備份](01-RMAN-Backup.md)的 6-3。

### 6-1 建立還原點

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
CREATE TABLESPACE rec_ts DATAFILE '/opt/oracle/oradata/FREE/FREEPDB1/rec01.dbf' SIZE 20M;
CREATE TABLE lab.rec_t (id NUMBER, note VARCHAR2(30)) TABLESPACE rec_ts;
ALTER USER lab QUOTA UNLIMITED ON rec_ts;
INSERT INTO lab.rec_t VALUES (1, 'before backup');
COMMIT;
```

執行結果（實測）：

```text
Tablespace created.

Table created.

User altered.

1 row created.

Commit complete.
```

> **[環境異動]** 執行身分：`OS 使用者 oracle`

```bash
rman target / <<'EOF' | grep -E 'Finished|input datafile'
BACKUP TABLESPACE freepdb1:rec_ts;
EOF
```

執行結果（實測）：

```text
input datafile file number=00036 name=/opt/oracle/oradata/FREE/FREEPDB1/rec01.dbf
Finished backup at 31-DEC-26
Finished Control File and SPFILE Autobackup at 31-DEC-26
```

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
INSERT INTO lab.rec_t VALUES (2, 'after backup');
COMMIT;
```

執行結果（實測）：

```text
1 row created.

Commit complete.
```

### 6-2 模擬 datafile 遺失

> **[高風險操作]** 執行身分：`OS 使用者 oracle`

```bash
rm /opt/oracle/oradata/FREE/FREEPDB1/rec01.dbf
sqlplus -s / as sysdba <<'EOF'
ALTER SYSTEM CHECKPOINT;
ALTER SESSION SET CONTAINER = FREEPDB1;
ALTER SYSTEM FLUSH BUFFER_CACHE;
SELECT * FROM lab.rec_t;
EOF
```

執行結果（實測）：

```text
System altered.

ERROR:
ORA-01089: immediate shutdown or close in progress - no operations are
permitted
Process ID: 12798
Session ID: 61 Serial number: 49676
Help: https://docs.oracle.com/error-help/db/ora-01089/

ERROR:
ORA-03114: not connected to ORACLE
Help: https://docs.oracle.com/error-help/db/ora-03114/

ERROR:
ORA-03114: not connected to ORACLE
Help: https://docs.oracle.com/error-help/db/ora-03114/
```

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
COL name FORMAT a10
SELECT name, open_mode FROM v$pdbs WHERE name = 'FREEPDB1';
COL error FORMAT a20
SELECT file#, error, change# FROM v$recover_file;
```

執行結果（實測）：

```text
NAME       OPEN_MODE
---------- ----------
FREEPDB1   MOUNTED

1 row selected.

     FILE# ERROR                   CHANGE#
---------- -------------------- ----------
        12                         3158416
        13                         3158416
        14                         3158416
        15                         3158416
        36 FILE NOT FOUND                0

5 rows selected.
```

### 6-3 完整復原

> **[高風險操作]** 執行身分：`OS 使用者 oracle`

```bash
rman target / <<'EOF' | grep -E 'sql statement|Starting|Finished|media recovery|restoring|Statement|RMAN-|ORA-'
RESTORE TABLESPACE freepdb1:rec_ts;
RECOVER TABLESPACE freepdb1:rec_ts;
ALTER PLUGGABLE DATABASE freepdb1 OPEN;
EOF
```

執行結果（實測）：

```text
Starting restore at 31-DEC-26
channel ORA_DISK_1: restoring datafile 00036 to /opt/oracle/oradata/FREE/FREEPDB1/rec01.dbf
Finished restore at 31-DEC-26
Starting recover at 31-DEC-26
starting media recovery
media recovery complete, elapsed time: 00:00:00
Finished recover at 31-DEC-26
Statement processed
```

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
SELECT * FROM rec_t ORDER BY id;
```

執行結果（實測）：

```text
        ID NOTE
---------- ------------------------------
         1 before backup
         2 after backup

2 rows selected.
```

### 6-4 PDB 時間點復原

先記下錯誤發生前的 SCN。實務上常用時間 `SET UNTIL TIME`，但 SCN 最精確。

> **[環境異動]** 執行身分：`OS 使用者 oracle`

```bash
sqlplus -s / as sysdba <<'EOF'
ALTER SESSION SET CONTAINER = FREEPDB1;
SELECT SUM(amount) AS before_batch FROM lab.orders;
SET HEADING OFF FEEDBACK OFF PAGES 0
SPOOL /tmp/lab/scn.txt
SELECT TO_CHAR(TIMESTAMP_TO_SCN(SYSTIMESTAMP)) FROM dual;
SPOOL OFF
EXEC DBMS_SESSION.SLEEP(4)
SET HEADING ON FEEDBACK ON PAGES 50
UPDATE lab.orders SET amount = 0;
COMMIT;
SELECT SUM(amount) AS after_batch FROM lab.orders;
EOF
```

執行結果（實測）：

```text
Session altered.

BEFORE_BATCH
------------
    49999500

3158488

100000 rows updated.

Commit complete.

AFTER_BATCH
-----------
          0

1 row selected.
```

> **[高風險操作]** 執行身分：`OS 使用者 oracle`

```bash
SCN=$(tr -d ' \n' < /tmp/lab/scn.txt)
cat > /tmp/lab/pitr.rman <<EOF
ALTER PLUGGABLE DATABASE freepdb1 CLOSE IMMEDIATE;
RUN {
  SET UNTIL SCN $SCN;
  RESTORE PLUGGABLE DATABASE freepdb1;
  RECOVER PLUGGABLE DATABASE freepdb1;
}
ALTER PLUGGABLE DATABASE freepdb1 OPEN RESETLOGS;
EOF
cat /tmp/lab/pitr.rman
echo '=== RMAN 輸出（節錄）'
rman target / cmdfile=/tmp/lab/pitr.rman | grep -E 'Starting|Finished|media recovery|Statement|RMAN-|ORA-|until'
```

執行結果（實測）：

```text
ALTER PLUGGABLE DATABASE freepdb1 CLOSE IMMEDIATE;
RUN {
  SET UNTIL SCN 3158488;
  RESTORE PLUGGABLE DATABASE freepdb1;
  RECOVER PLUGGABLE DATABASE freepdb1;
}
ALTER PLUGGABLE DATABASE freepdb1 OPEN RESETLOGS;
=== RMAN 輸出（節錄）
Statement processed
executing command: SET until clause (SCN)
Starting restore at 31-DEC-26
Finished restore at 31-DEC-26
Starting recover at 31-DEC-26
starting media recovery
media recovery complete, elapsed time: 00:00:00
Finished recover at 31-DEC-26
Statement processed
```

> **[唯讀查詢]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
SELECT SUM(amount) FROM lab.orders;
COL name FORMAT a10
SELECT con_id, name, open_mode FROM v$pdbs;
```

執行結果（實測）：

```text
SUM(AMOUNT)
-----------
   49999500

1 row selected.

    CON_ID NAME       OPEN_MODE
---------- ---------- ----------
         3 FREEPDB1   READ WRITE

1 row selected.
```

### 6-5 Flashback Query 與 Flashback Table

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
ALTER TABLE departments ENABLE ROW MOVEMENT;
VARIABLE scn NUMBER
EXEC SELECT TIMESTAMP_TO_SCN(SYSTIMESTAMP) INTO :scn FROM dual
EXEC DBMS_SESSION.SLEEP(4)
UPDATE departments SET dept_name = 'WRONG';
COMMIT;
SELECT dept_id, dept_name FROM departments;
SELECT dept_id, dept_name FROM departments AS OF SCN :scn;
FLASHBACK TABLE departments TO SCN :scn;
SELECT dept_id, dept_name FROM departments;
```

執行結果（實測）：

```text
Table altered.

PL/SQL procedure successfully completed.

PL/SQL procedure successfully completed.

4 rows updated.

Commit complete.

   DEPT_ID DEPT_NAME
---------- ------------------------------
        10 WRONG
        20 WRONG
        30 WRONG
        40 WRONG

4 rows selected.

   DEPT_ID DEPT_NAME
---------- ------------------------------
        10 IT
        20 SALES
        30 FINANCE
        40 LEGAL

4 rows selected.

Flashback complete.

   DEPT_ID DEPT_NAME
---------- ------------------------------
        10 IT
        20 SALES
        30 FINANCE
        40 LEGAL

4 rows selected.
```

### 6-6 Flashback PDB

> **[高風險操作]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
ALTER DATABASE FLASHBACK ON;
SELECT flashback_on FROM v$database;
ALTER SESSION SET CONTAINER = FREEPDB1;
CREATE RESTORE POINT rp_deploy GUARANTEE FLASHBACK DATABASE;
TRUNCATE TABLE lab.orders;
SELECT COUNT(*) FROM lab.orders;
ALTER PLUGGABLE DATABASE CLOSE IMMEDIATE;
FLASHBACK PLUGGABLE DATABASE TO RESTORE POINT rp_deploy;
ALTER PLUGGABLE DATABASE OPEN RESETLOGS;
SELECT COUNT(*) FROM lab.orders;
DROP RESTORE POINT rp_deploy;
```

執行結果（實測）：

```text
Database altered.

FLASHBACK_ON
------------------
YES

1 row selected.

Session altered.

Restore point created.

Table truncated.

  COUNT(*)
----------
         0

1 row selected.

Pluggable database altered.

Flashback complete.

Pluggable database altered.

  COUNT(*)
----------
    100000

1 row selected.

Restore point dropped.
```


## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `freepdb1:rec_ts` | 在 root 中指定某 PDB 的 tablespace |
| `SET UNTIL` | 設定目標時間或 SCN，要在 `RUN` 區塊內 |
| `OPEN RESETLOGS` | 不完整復原後必須使用 |
| `GUARANTEE FLASHBACK DATABASE` | 保證可回到該點，flashback log 不會被清除，**用完必須刪除** |
| `ENABLE ROW MOVEMENT` | 允許列的 ROWID 改變，Flashback Table 必要條件 |

## 8. 執行結果判讀

- **6-2**：checkpoint 要寫入 datafile 卻找不到檔案，**整個 PDB 因此被強制關閉**，正在執行的 session 中斷（ORA-01089、ORA-03114），之後查詢會得到 ORA-01219。CDB 與其他 PDB 不受影響。這是 26ai 的實測結果；不同版本、檔案類型與 ARCHIVELOG 設定下，也可能只有該檔案離線。`V$RECOVER_FILE` 指出需要復原的檔案，alert log 會有對應紀錄。
- **6-3**：PDB 已經關閉，所以直接還原再開啟。第 2 筆資料是備份**之後**寫入的，仍然回來了，這就是 `RECOVER` 套用 redo 的效果。
- **6-4**：總額恢復成錯誤更新前的數值。只影響 `FREEPDB1`，其他 PDB 不受影響。
- **6-6**：連 `TRUNCATE` 都能倒回，因為是整個 PDB 的 block 層級倒回。

## 9. 實務應用

重大部署前建立 guaranteed restore point，失敗可快速倒回。部署確認成功後立即刪除，否則 FRA 會被 flashback log 填滿。

復原決策順序：先確認影響範圍 → 選擇影響最小的方法 → **先保護現況**（不要覆蓋僅存的檔案）→ 執行 → 驗證 → 立即重新備份。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| Restore 完就好了 | 還要 recover |
| Flashback Database 可以代替備份 | 檔案遺失時無效 |
| 誤刪一筆資料就還原整個資料庫 | 先試 Flashback Query |
| PITR 只會影響錯誤的表 | 該資料庫或 PDB 之後的所有變更都會消失 |

## 11. 風險與注意事項

- 執行 PITR 前，確認時間點、通知使用者、保留目前狀態的備份。
- 復原前不要刪除或覆寫任何 online redo log。
- 單一表需要復原且 undo 已過期時，EE 可用 RMAN `RECOVER TABLE`，SE2 可在另一台主機還原後用 Data Pump 搬回。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「先 restore 再 recover」 | 還原檔案再套用 redo |
| 「open resetlogs」 | 不完整復原後開啟 |
| 「建一個 GRP」 | Guaranteed Restore Point |

## 13. 重點摘要

- Restore 放回檔案，recover 套用變更。
- 完整復原零損失；時間點復原會捨棄之後的資料。
- 邏輯錯誤優先用 Flashback，實體遺失用 RMAN。

## 14. 實作練習

1. 重做 6-2、6-3，改成在 PDB 內把 datafile `OFFLINE` 後復原，不關閉 PDB。
2. 只 `RESTORE` 不 `RECOVER`，嘗試開啟，記錄錯誤代碼。

<details><summary>參考答案</summary>

1. 切換到 PDB 執行 `ALTER DATABASE DATAFILE n OFFLINE;`，`RESTORE DATAFILE n; RECOVER DATAFILE n;`，再 `ONLINE`。
2. ORA-01113：file needs media recovery。

</details>

## 15. 自我測驗

1. （觀念）為什麼 `RESETLOGS` 之後要盡快做新的備份？
2. （情境）10:00 開發人員錯誤更新一張表，10:05 發現，其他人仍在使用系統，用什麼方法？
3. （情境）缺少第 105 號 archived log，還原後最多能復原到哪裡？

<details><summary>答案與解析</summary>

1. 進入新的 incarnation，為簡化日後復原並確保有乾淨的基準。舊備份在有完整 redo 時仍可使用。
2. Flashback Query 確認舊值，再用 Flashback Table 或以舊值更新，不影響其他表。
3. 第 104 號結束，之後的變更遺失。除非有增量備份跨過該區間。

</details>

## 16. 延伸閱讀

- [Backup and Recovery User's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/bradv/index.html)
- [Database Administrator's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/admin/index.html)

---

上一章：[RMAN 備份基礎](01-RMAN-Backup.md) ｜ [回首頁](../README.md) ｜ 下一章：[高可用：Data Guard、RAC 與 GoldenGate](03-DataGuard-RAC-GoldenGate.md)

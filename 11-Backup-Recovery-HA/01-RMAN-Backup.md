# RMAN 備份基礎

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P1** | 90 分鐘 | 「學會技能」提及，無獨立單元 | 需要 |

**先備章節**：[實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md)、[ASM、OMF 與 FRA](../06-Storage/03-ASM-OMF-FRA.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 說明為什麼 Oracle 線上備份需要 ARCHIVELOG 與 redo。
- 分辨 backup set 與 image copy、full 與 incremental level 0。
- 執行備份、驗證備份、管理保留政策，並看懂 RMAN 輸出。

> 課程大綱沒有獨立的 RMAN 單元，但「執行基本的備份與復原程序」列在官方學習目標中，恆逸另有備份與修復專門課程。這裡涵蓋 DBA 必備的基本能力。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| RMAN | Recovery Manager | Oracle 內建的備份復原工具 |
| Target database | 目標資料庫 | 要備份的資料庫 |
| Backup set / Backup piece | 備份集／備份片 | RMAN 專用格式，邏輯單位／實體檔案 |
| Image copy | 映像複本 | 與原 datafile 完全相同的複本 |
| Full backup | 完整備份 | 備份所有使用過的 block |
| Incremental level 0 / 1 | 增量第 0／1 級 | 增量的基準／只備份變更過的 block |
| Differential / Cumulative | 差異／累積 | 自上次 level 0 或 1 以來／自上次 level 0 以來 |
| Channel | 通道 | 執行備份的 server process |
| Retention policy | 保留政策 | 決定備份何時 obsolete |
| Obsolete / Expired | 過時／遺失 | 超過保留政策／紀錄存在但檔案不見 |
| Recovery catalog | 復原目錄 | 另一個存放備份紀錄的資料庫，選用 |
| Autobackup | 自動備份 | 自動備份 control file 與 SPFILE |
| Block Change Tracking | 區塊變更追蹤 | 記錄哪些 block 改過，加快增量備份 |

## 3. 基本觀念

### 為什麼線上備份可行

備份期間資料仍在變動，所以不同 block 屬於不同時間點，這份備份本身是**不一致**的。還原後用備份期間的 redo 前滾，就能變成一致。因此：

- **ARCHIVELOG**：可線上備份，可復原到最後一刻。
- **NOARCHIVELOG**：只能在 MOUNT 狀態備份，只能回到備份當下。

### MSSQL 對照

| MSSQL | Oracle |
|---|---|
| `BACKUP DATABASE` | `BACKUP DATABASE` |
| `BACKUP LOG`（同時截斷 log） | `BACKUP ARCHIVELOG` |
| Differential backup | Incremental level 1 **cumulative** |
| 沒有直接對應 | Incremental level 1 **differential** |
| `msdb` 備份歷程 | Control file 或 recovery catalog |

注意 Oracle 的 differential 是「自上次任何增量以來」，和 MSSQL 的 differential 意思不同。

## 4. 運作原理

### Backup set 與 image copy

| | Backup set | Image copy |
|---|---|---|
| 內容 | 略過未使用的 block，可壓縮 | 完整複本 |
| 大小 | 小 | 與原檔相同 |
| 還原 | 需由 RMAN 解出 | 可直接切換使用，速度快 |

### 增量範例

| 星期 | Differential 備份內容 | Cumulative 備份內容 |
|---|---|---|
| 日 | Level 0 | Level 0 |
| 一 | 週日以來 | 週日以來 |
| 二 | 週一以來 | 週日以來 |
| 三 | 週二以來 | 週日以來 |
| 復原需要 | 0＋一＋二＋三 | 0＋三 |

`BACKUP FULL` 與 level 0 內容相同，但 **full 不能作為增量的基準**。

### 紀錄存放

備份資訊存在 control file（或 recovery catalog）。這就是為什麼 control file autobackup 很重要：control file 全毀時，RMAN 要先找回它，才知道有哪些備份。

## 5. 架構圖

```mermaid
flowchart LR
    R["RMAN client"] --> TDB["Target database"]
    TDB --> CH1["Channel 1<br/>server process"]
    TDB --> CH2["Channel 2"]
    DF[("Datafiles")] --> CH1
    AL[("Archived redo logs")] --> CH2
    CH1 --> FRA[("FRA 或磁碟<br/>backup sets")]
    CH2 --> FRA
    CF["Control file<br/>備份紀錄"] <--> TDB
    RC["Recovery catalog<br/>選用"] -.-> TDB
    FRA --> OFF["異地或物件儲存"]
```

## 6. 實際操作

### 6-1 確認前提與目前設定

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
SELECT log_mode, force_logging FROM v$database;
```

執行結果（實測）：

```text
LOG_MODE     FORCE_LOGGING
------------ ---------------------------------------
ARCHIVELOG   YES

1 row selected.
```

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
rman target / <<'EOF' | grep -E '^CONFIGURE'
SHOW ALL;
EOF
```

執行結果（實測）：

```text
CONFIGURE RETENTION POLICY TO REDUNDANCY 1; # default
CONFIGURE BACKUP OPTIMIZATION OFF; # default
CONFIGURE DEFAULT DEVICE TYPE TO DISK; # default
CONFIGURE CONTROLFILE AUTOBACKUP ON; # default
CONFIGURE CONTROLFILE AUTOBACKUP FORMAT FOR DEVICE TYPE DISK TO '%F'; # default
CONFIGURE DEVICE TYPE DISK PARALLELISM 1 BACKUP TYPE TO BACKUPSET; # default
CONFIGURE DATAFILE BACKUP COPIES FOR DEVICE TYPE DISK TO 1; # default
CONFIGURE ARCHIVELOG BACKUP COPIES FOR DEVICE TYPE DISK TO 1; # default
CONFIGURE MAXSETSIZE TO UNLIMITED; # default
CONFIGURE ENCRYPTION FOR DATABASE OFF; # default
CONFIGURE ENCRYPTION ALGORITHM 'AES256'; # default
CONFIGURE COMPRESSION ALGORITHM 'BASIC' AS OF RELEASE 'DEFAULT' OPTIMIZE FOR LOAD TRUE ; # default
CONFIGURE RMAN OUTPUT TO KEEP FOR 7 DAYS; # default
CONFIGURE ARCHIVELOG DELETION POLICY TO NONE; # default
CONFIGURE RAFTLOG DELETION POLICY TO NONE; # default
CONFIGURE SNAPSHOT CONTROLFILE NAME TO '/opt/oracle/product/26ai/dbhomeFree/dbs/snapcf_FREE.f'; # default
```

### 6-2 設定保留政策

> **[環境異動]** 執行身分：`OS 使用者 oracle`

```bash
rman target / <<'EOF' | grep -E 'successfully|new RMAN|CONFIGURE'
CONFIGURE RETENTION POLICY TO RECOVERY WINDOW OF 7 DAYS;
CONFIGURE CONTROLFILE AUTOBACKUP ON;
EOF
```

執行結果（實測）：

```text
RMAN> CONFIGURE RETENTION POLICY TO RECOVERY WINDOW OF 7 DAYS;
new RMAN configuration parameters:
CONFIGURE RETENTION POLICY TO RECOVERY WINDOW OF 7 DAYS;
new RMAN configuration parameters are successfully stored
RMAN> CONFIGURE CONTROLFILE AUTOBACKUP ON;
new RMAN configuration parameters:
CONFIGURE CONTROLFILE AUTOBACKUP ON;
new RMAN configuration parameters are successfully stored
```

### 6-3 Level 0 備份 PDB

> **[環境異動]** 執行身分：`OS 使用者 oracle`

```bash
rman target / <<'EOF' | grep -vE '^$|Copyright|^RMAN>'
BACKUP INCREMENTAL LEVEL 0 AS COMPRESSED BACKUPSET PLUGGABLE DATABASE freepdb1 TAG 'PDB_L0';
EOF
```

執行結果（實測）：

```text
Recovery Manager: Release 23.26.4.0.0 - Production on Thu Dec 31 03:19:13 2026
Version 23.26.4.0.0
connected to target database: FREE (DBID=1518998245)
Starting backup at 31-DEC-26
using target database control file instead of recovery catalog
allocated channel: ORA_DISK_1
channel ORA_DISK_1: SID=214 device type=DISK
channel ORA_DISK_1: starting compressed incremental level 0 datafile backup set
channel ORA_DISK_1: specifying datafile(s) in backup set
input datafile file number=00013 name=/opt/oracle/oradata/FREE/FREEPDB1/sysaux01.dbf
input datafile file number=00012 name=/opt/oracle/oradata/FREE/FREEPDB1/system01.dbf
input datafile file number=00014 name=/opt/oracle/oradata/FREE/FREEPDB1/undotbs01.dbf
input datafile file number=00015 name=/opt/oracle/oradata/FREE/FREEPDB1/users01.dbf
channel ORA_DISK_1: starting piece 1 at 31-DEC-26
channel ORA_DISK_1: finished piece 1 at 31-DEC-26
piece handle=/opt/oracle/fra/FREE/5E1706E2311507E3E0630B00580ADA81/backupset/2026_12_31/o1_mf_nnnd0_PDB_L0_omclfmj8_.bkp tag=PDB_L0 comment=NONE
channel ORA_DISK_1: backup set complete, elapsed time: 00:00:15
Finished backup at 31-DEC-26
Starting Control File and SPFILE Autobackup at 31-DEC-26
piece handle=/opt/oracle/fra/FREE/autobackup/2026_12_31/o1_mf_s_1253416770_omclg2l6_.bkp comment=NONE
Finished Control File and SPFILE Autobackup at 31-DEC-26
Recovery Manager complete.
```

### 6-4 Level 1 與 archivelog

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
UPDATE orders SET amount = amount + 1 WHERE order_id <= 2000;
COMMIT;
```

> **[環境異動]** 執行身分：`OS 使用者 oracle`

```bash
rman target / <<'EOF' | grep -E 'Starting|Finished|incremental|tag='
BACKUP INCREMENTAL LEVEL 1 PLUGGABLE DATABASE freepdb1 TAG 'PDB_L1';
BACKUP ARCHIVELOG ALL NOT BACKED UP 1 TIMES TAG 'ARCH';
EOF
```

執行結果（實測）：

```text
Starting backup at 31-DEC-26
channel ORA_DISK_1: starting incremental level 1 datafile backup set
piece handle=/opt/oracle/fra/FREE/5E1706E2311507E3E0630B00580ADA81/backupset/2026_12_31/o1_mf_nnnd1_PDB_L1_omclg65o_.bkp tag=PDB_L1 comment=NONE
Finished backup at 31-DEC-26
Starting Control File and SPFILE Autobackup at 31-DEC-26
Finished Control File and SPFILE Autobackup at 31-DEC-26
Starting backup at 31-DEC-26
piece handle=/opt/oracle/fra/FREE/backupset/2026_12_31/o1_mf_annnn_ARCH_omclg8vg_.bkp tag=ARCH comment=NONE
Finished backup at 31-DEC-26
Starting Control File and SPFILE Autobackup at 31-DEC-26
Finished Control File and SPFILE Autobackup at 31-DEC-26
```

### 6-5 備份清單與報告

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
rman target / <<'EOF' | grep -vE '^$|Copyright|Recovery Manager|connected|Version'
LIST BACKUP SUMMARY;
REPORT OBSOLETE;
REPORT NEED BACKUP;
EOF
```

執行結果（實測）：

```text
RMAN> LIST BACKUP SUMMARY;
using target database control file instead of recovery catalog
List of Backups
===============
Key     TY LV S Device Type Completion Time #Pieces #Copies Compressed Tag
------- -- -- - ----------- --------------- ------- ------- ---------- ---
1       B  F  A DISK        31-DEC-26       1       1       NO         TAG20261231T031833
2       B  0  A DISK        31-DEC-26       1       1       YES        PDB_L0
3       B  F  A DISK        31-DEC-26       1       1       NO         TAG20261231T031930
4       B  1  A DISK        31-DEC-26       1       1       NO         PDB_L1
5       B  F  A DISK        31-DEC-26       1       1       NO         TAG20261231T031935
6       B  A  A DISK        31-DEC-26       1       1       NO         ARCH
7       B  F  A DISK        31-DEC-26       1       1       NO         TAG20261231T031937
RMAN> REPORT OBSOLETE;
RMAN retention policy will be applied to the command
RMAN retention policy is set to recovery window of 7 days
no obsolete backups found
RMAN> REPORT NEED BACKUP;
RMAN retention policy will be applied to the command
RMAN retention policy is set to recovery window of 7 days
Report of files that must be backed up to satisfy 7 days recovery window
File Days  Name
---- ----- -----------------------------------------------------
1    75    /opt/oracle/oradata/FREE/system01.dbf
2    75    /opt/oracle/oradata/FREE/pdbseed/system01.dbf
3    75    /opt/oracle/oradata/FREE/sysaux01.dbf
4    75    /opt/oracle/oradata/FREE/pdbseed/sysaux01.dbf
7    75    /opt/oracle/oradata/FREE/users01.dbf
9    75    /opt/oracle/oradata/FREE/pdbseed/undotbs01.dbf
11   75    /opt/oracle/oradata/FREE/undotbs01.dbf
RMAN>
```

### 6-6 驗證備份可以還原

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
rman target / <<'EOF' | grep -E 'Starting|Finished|validation|restored backup piece|ORA-|RMAN-'
RESTORE PLUGGABLE DATABASE freepdb1 VALIDATE;
EOF
```

執行結果（實測）：

```text
Starting restore at 31-DEC-26
channel ORA_DISK_1: starting validation of datafile backup set
channel ORA_DISK_1: restored backup piece 1
channel ORA_DISK_1: validation complete, elapsed time: 00:00:15
Finished restore at 31-DEC-26
```

### 6-7 備份工作歷程

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
COL input_type FORMAT a14
COL status FORMAT a12
COL started FORMAT a17
SELECT input_type, status, TO_CHAR(start_time, 'YYYY-MM-DD HH24:MI') started,
       ROUND(input_bytes/1048576) in_mb, ROUND(output_bytes/1048576) out_mb, elapsed_seconds
FROM   v$rman_backup_job_details ORDER BY start_time;
```

執行結果（實測）：

```text
INPUT_TYPE     STATUS       STARTED                IN_MB     OUT_MB ELAPSED_SECONDS
-------------- ------------ ----------------- ---------- ---------- ---------------
DB INCR        COMPLETED    2026-12-31 03:19         753        120              16
DB INCR        COMPLETED    2026-12-31 03:19        1117        384               6

2 rows selected.
```

### 6-8 正式環境的每日備份範例

```text
RUN {
  BACKUP INCREMENTAL LEVEL 1 DATABASE PLUS ARCHIVELOG;
  BACKUP CURRENT CONTROLFILE;
}
CROSSCHECK BACKUP;
DELETE NOPROMPT OBSOLETE;
```

> 這是 `環境異動` 與刪除操作的組合。`DELETE OBSOLETE` 依保留政策刪除備份，第一次執行前先用 `REPORT OBSOLETE` 檢查。

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `rman target /` | 以 OS 驗證連到本機資料庫 |
| `AS COMPRESSED BACKUPSET` | 壓縮備份。基本壓縮免額外授權，其他等級需 Advanced Compression |
| `PLUS ARCHIVELOG` | 備份前後各切換並備份 archived log，確保備份可復原 |
| `VALIDATE` | 讀取並檢查，不真的還原 |
| `CROSSCHECK` | 比對紀錄與實際檔案，找不到的標為 `EXPIRED` |
| `DELETE EXPIRED` | 刪除遺失檔案的**紀錄** |
| `DELETE OBSOLETE` | 刪除過時備份的**檔案與紀錄** |

## 8. 執行結果判讀

- **6-3**：看 `Finished backup`、`tag` 與最後的 `Control File and SPFILE Autobackup`。
- **6-5**：`LV` 欄：`0`、`1` 為增量層級，`F` 為 full（含 control file autobackup），`A` 為 archived log；`S` 欄 `A` 表示 available。`REPORT NEED BACKUP` 會列出 root 等尚未備份的檔案，因為本實驗只備份了一個 PDB。
- **6-6**：出現 `validation complete` 才表示備份片可讀。

## 9. 實務應用

- 3-2-1 原則：三份資料、兩種媒體、一份異地。FRA 與資料庫在同一台主機不算完整備份。
- 每日監控：最近成功時間、耗時與大小趨勢、FRA 空間。
- 每季至少做一次真正還原演練並記錄耗時，這才是實際的 RTO。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| 備份成功就能還原 | 沒有演練就不能確定 |
| 備份了 datafile 就夠 | 還需要 archived log、control file、SPFILE；使用 TDE 時還有 keystore |
| Full backup 可作為 level 1 的基準 | 必須是 level 0 |
| Data Guard 可以取代備份 | 誤刪資料會同步到 standby |

## 11. 風險與注意事項

- 直接用 `rm` 刪除 archive log，RMAN 紀錄不會更新，且可能造成復原鏈中斷。使用 `DELETE ARCHIVELOG ALL BACKED UP 1 TIMES TO DISK`。
- 備份消耗 I/O，避開尖峰。
- 備份檔等同完整資料，必須控管存取與加密（加密功能授權依版本確認）。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「level zero」 | 增量基準備份 |
| 「crosscheck 一下」 | 比對實際檔案 |
| 「這個 backup 已經 obsolete」 | 超過保留政策，可刪除 |

## 13. 重點摘要

- 線上備份依賴 redo 達到一致。
- Level 0 是增量的基準。
- `OBSOLETE` 是過期，`EXPIRED` 是檔案不見。
- 沒有還原測試的備份不算備份。

## 14. 實作練習

1. 對 `USERS` tablespace 做 image copy，用 `LIST COPY` 查看。
2. 手動把一個備份片改名，執行 `CROSSCHECK BACKUP`，觀察狀態，再改回來重新 crosscheck。

## 15. 自我測驗

1. （觀念）為什麼 NOARCHIVELOG 不能線上備份？
2. （觀念）`EXPIRED` 與 `OBSOLETE` 的差別？
3. （情境）備份作業一直成功，但 archive log 從未備份且每天被刪除，會有什麼問題？

<details><summary>答案與解析</summary>

1. 備份內容不一致，而使其一致所需的 redo 可能已被覆蓋。
2. `EXPIRED`：紀錄在、檔案不見。`OBSOLETE`：檔案在，但依政策不再需要。
3. 線上備份缺少必要的 redo，可能完全無法打開，也不能復原到備份之後的時間。

</details>

## 16. 延伸閱讀

- [Backup and Recovery User's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/bradv/index.html)
- [Backup and Recovery Reference (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/rcmrf/index.html)
- [Backup and Recovery User's Guide (19c)](https://docs.oracle.com/en/database/oracle/oracle-database/19/bradv/index.html)

---

上一章：[SQL Tuning 與存取路徑](../10-Administration/06-SQL-Tuning-Basics.md) ｜ [回首頁](../README.md) ｜ 下一章：[Restore、Recover 與 Flashback](02-Recovery-and-Flashback.md)

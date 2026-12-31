# Lab 01：接手一套陌生的資料庫

**目標**：只用唯讀查詢，畫出這套資料庫的架構圖。
**時間**：45 分鐘｜**層級**：P0｜**先備**：[Instance 與 Database](../04-Oracle-Architecture/01-Instance-and-Database.md)、[資料字典](../09-Database-Objects/02-Data-Dictionary.md)

## 情境

你剛接手一套沒有文件的資料庫，主管要你今天說明它的版本、檔案位置、備份狀態與風險。

## 任務

先自己寫查詢，再看參考答案：

1. 版本、Edition、啟動時間。
2. 有哪些 PDB？重啟後會自動開啟嗎？
3. Datafile、control file、redo log 在哪裡？control file 有幾份？
4. 是否為 ARCHIVELOG？
5. SGA 與 PGA 目標大小。
6. 最近一次成功備份。

<details><summary>參考查詢與結果</summary>

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
COL name FORMAT a50
COL member FORMAT a50
SELECT version_full, edition, startup_time FROM v$instance;
SELECT con_name, state FROM dba_pdb_saved_states;
SELECT name FROM v$controlfile;
SELECT group#, member FROM v$logfile;
SELECT con_id, name FROM v$datafile ORDER BY con_id;
SELECT log_mode FROM v$database;
SHOW PARAMETER sga_target
SHOW PARAMETER pga_aggregate_target
```

執行結果（實測）：

```text
VERSION_FULL      EDITION STARTUP_TIME
----------------- ------- ------------------
23.26.4.0.0       FREE    31-DEC-26

1 row selected.

CON_NAME       STATE
-------------- --------------
FREEPDB1       OPEN

1 row selected.

NAME
--------------------------------------------------
/opt/oracle/oradata/FREE/control01.ctl
/opt/oracle/oradata/FREE/control02.ctl

2 rows selected.

    GROUP# MEMBER
---------- --------------------------------------------------
         3 /opt/oracle/oradata/FREE/redo03.log
         2 /opt/oracle/oradata/FREE/redo02.log
         1 /opt/oracle/oradata/FREE/redo01.log

3 rows selected.

    CON_ID NAME
---------- --------------------------------------------------
         1 /opt/oracle/oradata/FREE/undotbs01.dbf
         1 /opt/oracle/oradata/FREE/users01.dbf
         1 /opt/oracle/oradata/FREE/sysaux01.dbf
         1 /opt/oracle/oradata/FREE/system01.dbf
         2 /opt/oracle/oradata/FREE/pdbseed/sysaux01.dbf
         2 /opt/oracle/oradata/FREE/pdbseed/system01.dbf
         2 /opt/oracle/oradata/FREE/pdbseed/undotbs01.dbf
         3 /opt/oracle/oradata/FREE/FREEPDB1/system01.dbf
         3 /opt/oracle/oradata/FREE/FREEPDB1/sysaux01.dbf
         3 /opt/oracle/oradata/FREE/FREEPDB1/undotbs01.dbf
         3 /opt/oracle/oradata/FREE/FREEPDB1/users01.dbf

11 rows selected.

LOG_MODE
------------
...（以下省略）
```

</details>

## 一次看完：健康檢查腳本

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
sqlplus -s / as sysdba @/tmp/lab/healthcheck.sql </dev/null
```

執行結果（實測）：

```text
=== 1. Instance 與 Database

INSTANCE_NAME    HOST_NAME      VERSION_FULL      STATUS         STARTED
---------------- -------------- ----------------- -------------- ----------------
FREE             oralab         23.26.4.0.0       OPEN           2026-12-31 03:08

NAME             OPEN_MODE            LOG_MODE     DATABASE_ROLE
---------------- -------------------- ------------ ----------------
FREE             READ WRITE           ARCHIVELOG   PRIMARY
=== 2. PDB 狀態（注意非 READ WRITE 或 RESTRICTED=YES）

    CON_ID NAME             OPEN_MODE  RES
---------- ---------------- ---------- ---
         2 PDB$SEED         READ ONLY  NO
         3 FREEPDB1         READ WRITE NO
=== 3. Tablespace 使用率（以 autoextend 上限計算，不含 TEMP 與 UNDO）

    CON_ID TABLESPACE_NAME      CUR_MB     MAX_MB    USED_MB PCT_OF_MAX
---------- ---------------- ---------- ---------- ---------- ----------
         1 SYSTEM                 1080   33554432       1073          0
         1 SYSAUX                  680   33554432        634          0
         3 USERS                    72   33554432         10          0
         3 SYSTEM                  300   33554432        295          0
         3 SYSAUX                  410   33554432        404          0
         1 USERS                     7   33554432          6          0
=== 4. FRA 使用率（沒有設定 FRA 時不會有資料）

FILE_DEST                    LIMIT_MB    USED_MB RECLAIMABLE_MB PCT_NET_USED
-------------------------- ---------- ---------- -------------- ------------
/opt/oracle/fra                  5120       1000            223         15.2
=== 5. 資源上限

RESOURCE_NAME  CURRENT_UTILIZATION MAX_UTILIZATION LIMIT_VALU
-------------- ------------------- --------------- ----------
processes                      101             106        200
sessions                       134             136        322
=== 6. 阻擋狀況（正常應無資料）
=== 7. INVALID 物件
=== 8. 最近 7 天 RMAN 備份

INPUT_TYPE     STATUS         STARTED                 SEC
-------------- -------------- ---------------- ----------
DATAFILE FULL  COMPLETED      2026-12-31 03:21          3
DATAFILE FULL  COMPLETED      2026-12-31 03:20          2
DATAFILE FULL  COMPLETED      2026-12-31 03:20          2
DB INCR        COMPLETED      2026-12-31 03:19          6
DB INCR        COMPLETED      2026-12-31 03:19         16
=== 9. 最近 24 小時 alert log 的 ORA- 訊息

TS          MESSAGE_TEXT
----------- ----------------------------------------------------------------------------------------
12-31 03:22 Errors in file /opt/oracle/diag/rdbms/free/FREE/trace/FREE_ora_12873.trc:
            ORA-01113: fil

12-31 03:22 Errors in file /opt/oracle/diag/rdbms/free/FREE/trace/FREE_ora_12873.trc:
            ORA-01113: fil

12-31 03:21 Errors in file /opt/oracle/diag/rdbms/free/FREE/trace/FREE_mz00_12800.trc:
            ORA-01110: da

12-31 03:21 Errors in file /opt/oracle/diag/rdbms/free/FREE/trace/FREE_ckpt_5755.trc:
            ORA-63999: dat

12-31 03:21 Errors in file /opt/oracle/diag/rdbms/free/FREE/trace/FREE_ora_12175.trc:
            ORA-01113: fil

12-31 03:21 Errors in file /opt/oracle/diag/rdbms/free/FREE/trace/FREE_ora_12175.trc:
            ORA-01113: fil

12-31 03:20 Errors in file /opt/oracle/diag/rdbms/free/FREE/trace/FREE_ckpt_5755.trc:
            ORA-63999: dat

12-31 03:20 Errors in file /opt/oracle/diag/rdbms/free/FREE/trace/FREE_ora_11807.trc:
            ORA-65020: plu

12-31 03:20 ORA-65020 signalled during: ALTER PLUGGABLE DATABASE CLOSE IMMEDIATE...
12-31 03:20 ORA-39862 signalled during: alter PLUGGABLE DATABASE freepdb1 OPEN RESETLOGS
            ...
```

腳本：[healthcheck.sql](scripts/healthcheck.sql)

## 驗收

- [ ] 能指出本環境至少兩個可用性風險（提示：control file 份數、redo log 每組成員數、檔案是否在同一顆磁碟）。
- [ ] 畫出 CDB、PDB 與檔案的關係。
- [ ] 用[實作紀錄模板](../Templates/Lab-Record-Template.md)記錄結果。

# Oracle DBA 管理指令速查表

標示：`R` 唯讀查詢｜`W` 環境異動｜`X` 高風險操作｜`D` 依情境判斷。
**動手前三問**：我在哪個 instance？哪個 container？是正式環境嗎？

```sql
-- 唯讀查詢
SELECT instance_name, host_name FROM v$instance;
SHOW CON_NAME
SHOW USER
```

## 啟停（執行前檢查見[啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md)）

| 指令 | 說明 | 類 |
|---|---|---|
| `STARTUP` / `STARTUP NOMOUNT` / `STARTUP MOUNT` | 啟動到指定階段 | X |
| `ALTER DATABASE MOUNT;`、`ALTER DATABASE OPEN;` | 往下一階段 | X |
| `SHUTDOWN IMMEDIATE` | 回復未完成交易後關閉 | X |
| `SHUTDOWN ABORT` | 強制關閉，最後手段 | X |
| `SELECT status FROM v$instance;` | 目前階段 | R |

## 參數

| 指令 | 說明 | 類 |
|---|---|---|
| `SHOW PARAMETER sga` | 查參數 | R |
| `ALTER SYSTEM SET p=v SCOPE=BOTH;` | 立即並永久生效 | D |
| `ALTER SYSTEM SET p=v SCOPE=SPFILE;` | 重啟後生效，用於靜態參數 | D |
| `CREATE PFILE='/tmp/init.ora' FROM SPFILE;` | 修改前備份 | W |

## CDB 與 PDB

| 指令 | 說明 | 類 |
|---|---|---|
| `SHOW PDBS` | 狀態 | R |
| `ALTER SESSION SET CONTAINER = pdb1;` | 切換 | D |
| `ALTER PLUGGABLE DATABASE pdb1 OPEN;` | 開啟 | W |
| `ALTER PLUGGABLE DATABASE pdb1 SAVE STATE;` | 重啟後自動開啟 | W |
| `ALTER PLUGGABLE DATABASE pdb1 CLOSE IMMEDIATE;` | 關閉，中斷連線 | X |
| `DROP PLUGGABLE DATABASE pdb1 INCLUDING DATAFILES;` | **永久刪除** | X |

## 儲存

| 指令 | 說明 | 類 |
|---|---|---|
| `SELECT * FROM dba_data_files;`、`dba_free_space` | 檔案與可用空間 | R |
| `CREATE TABLESPACE t DATAFILE '...' SIZE 1G AUTOEXTEND ON NEXT 100M MAXSIZE 10G;` | 建立 | W |
| `ALTER DATABASE DATAFILE '...' RESIZE 2G;` | 調整大小 | W |
| `ALTER TABLESPACE t ADD DATAFILE '...' SIZE 1G;` | 增加檔案，限 smallfile | W |
| `DROP TABLESPACE t INCLUDING CONTENTS AND DATAFILES;` | **刪除資料與檔案** | X |

## 使用者與權限

| 指令 | 說明 | 類 |
|---|---|---|
| `SELECT username, account_status FROM dba_users;` | 帳號狀態 | R |
| `CREATE USER u IDENTIFIED BY "..." DEFAULT TABLESPACE t QUOTA 1G ON t;` | 建立 | W |
| `GRANT CREATE SESSION TO u;` | 允許登入 | W |
| `ALTER USER u ACCOUNT UNLOCK;` | 解鎖 | W |
| `REVOKE ... FROM u;` | 可能使程式失效 | X |
| `DROP USER u CASCADE;` | **刪除該使用者所有資料** | X |

## 網路

| 指令 | 說明 | 類 |
|---|---|---|
| `lsnrctl status`、`lsnrctl services` | Listener 狀態 | R |
| `tnsping 別名` | 只測到 listener | R |
| `ALTER SYSTEM REGISTER;` | 立即註冊 | W |
| `lsnrctl reload` | 重新載入設定 | W |
| `lsnrctl stop` | 無法建立新連線 | X |

## Session 與鎖

```sql
-- 唯讀查詢：誰擋住誰
SELECT s.sid, s.serial#, s.username, s.blocking_session, s.event, s.seconds_in_wait
FROM   v$session s WHERE s.blocking_session IS NOT NULL;
```

```sql
-- 高風險操作：先確認 session 身分與業務影響
ALTER SYSTEM KILL SESSION 'sid,serial#' IMMEDIATE;
```

## 維護與診斷

| 指令 | 說明 | 類 |
|---|---|---|
| `adrci exec="show alert -tail 50"` | Alert log | R |
| `SELECT * FROM v$diag_info;` | 診斷目錄位置 | R |
| `EXEC DBMS_STATS.GATHER_TABLE_STATS('U','T')` | 收集統計，可能改變計畫 | W |
| `@?/rdbms/admin/utlrp.sql` | 重新編譯 INVALID | W |
| `$ORACLE_HOME/OPatch/opatch lspatches` | 已套用 patch | R |

`@?` 的 `?` 代表 `$ORACLE_HOME`。

## RMAN

| 指令 | 說明 | 類 |
|---|---|---|
| `LIST BACKUP SUMMARY;`、`REPORT NEED BACKUP;` | 備份狀態 | R |
| `RESTORE DATABASE VALIDATE;` | 驗證可還原 | R |
| `BACKUP DATABASE PLUS ARCHIVELOG;` | 完整備份 | W |
| `CROSSCHECK BACKUP;` | 比對實際檔案 | W |
| `DELETE OBSOLETE;` | 刪除過時備份 | X |
| `RESTORE ...; RECOVER ...;` | 還原與復原 | X |

## 資料搬移

```bash
# 環境異動：密碼由互動輸入
expdp system@PDB1 schemas=HR directory=DP_DIR dumpfile=hr_%U.dmp logfile=hr.log flashback_time=systimestamp
```

```bash
# 依情境判斷：只產生 DDL 預覽，不匯入
impdp system@PDB1 directory=DP_DIR dumpfile=hr_%U.dmp sqlfile=hr_ddl.sql
```

## 每日檢查

執行 [healthcheck.sql](../15-Labs/scripts/healthcheck.sql)（唯讀查詢），各項門檻見[監控與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md)。

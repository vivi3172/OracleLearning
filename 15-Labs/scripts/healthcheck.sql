-- 用途：Oracle 每日健康檢查（19c 與 23ai／26ai 適用）
-- 分類：唯讀查詢，不修改任何資料
-- 執行：sqlplus / as sysdba @healthcheck.sql      （在 CDB$ROOT 執行）
-- 說明：未使用 DBA_HIST_、V$ACTIVE_SESSION_HISTORY 等需要 Diagnostics Pack 的 view
SET LINESIZE 130 PAGESIZE 100 FEEDBACK OFF TAB OFF
COL name FORMAT a16
COL host_name FORMAT a14
COL tablespace_name FORMAT a16
COL file_dest FORMAT a26
COL message_text FORMAT a88
COL resource_name FORMAT a14
COL owner FORMAT a14
COL input_type FORMAT a14
COL status FORMAT a14

PROMPT === 1. Instance 與 Database
SELECT instance_name, host_name, version_full, status, TO_CHAR(startup_time,'YYYY-MM-DD HH24:MI') started FROM v$instance;
SELECT name, open_mode, log_mode, database_role FROM v$database;

PROMPT === 2. PDB 狀態（注意非 READ WRITE 或 RESTRICTED=YES）
SELECT con_id, name, open_mode, restricted FROM v$pdbs ORDER BY con_id;

PROMPT === 3. Tablespace 使用率（以 autoextend 上限計算，不含 TEMP 與 UNDO）
SELECT d.con_id, d.tablespace_name, ROUND(d.cur/1048576) cur_mb, ROUND(d.mx/1048576) max_mb,
       ROUND((d.cur - NVL(f.free,0))/1048576) used_mb, ROUND((d.cur - NVL(f.free,0))/d.mx*100,1) pct_of_max
FROM  (SELECT con_id, tablespace_name, SUM(bytes) cur, SUM(GREATEST(bytes, maxbytes)) mx FROM cdb_data_files GROUP BY con_id, tablespace_name) d
JOIN  cdb_tablespaces t ON t.con_id = d.con_id AND t.tablespace_name = d.tablespace_name AND t.contents = 'PERMANENT'
LEFT JOIN (SELECT con_id, tablespace_name, SUM(bytes) free FROM cdb_free_space GROUP BY con_id, tablespace_name) f
       ON f.con_id = d.con_id AND f.tablespace_name = d.tablespace_name
ORDER BY pct_of_max DESC;

PROMPT （max 為 33554432 MB 代表 bigfile 理論上限 32 TB，此時應改看檔案系統剩餘空間）
PROMPT === 4. FRA 使用率（沒有設定 FRA 時不會有資料）
SELECT name AS file_dest, ROUND(space_limit/1048576) limit_mb, ROUND(space_used/1048576) used_mb,
       ROUND(space_reclaimable/1048576) reclaimable_mb,
       ROUND((space_used - space_reclaimable)/NULLIF(space_limit,0)*100,1) pct_net_used FROM v$recovery_file_dest;

PROMPT === 5. 資源上限
SELECT resource_name, current_utilization, max_utilization, limit_value FROM v$resource_limit
WHERE  resource_name IN ('processes','sessions');

PROMPT === 6. 阻擋狀況（正常應無資料）
SELECT con_id, sid, serial#, blocking_session, event, seconds_in_wait FROM v$session WHERE blocking_session IS NOT NULL;

PROMPT === 7. INVALID 物件
SELECT con_id, owner, COUNT(*) cnt FROM cdb_objects WHERE status = 'INVALID' GROUP BY con_id, owner;

PROMPT === 8. 最近 7 天 RMAN 備份
SELECT input_type, status, TO_CHAR(start_time,'YYYY-MM-DD HH24:MI') started, elapsed_seconds sec
FROM   v$rman_backup_job_details WHERE start_time > SYSDATE - 7 ORDER BY start_time DESC FETCH FIRST 10 ROWS ONLY;

PROMPT === 9. 最近 24 小時 alert log 的 ORA- 訊息
SELECT TO_CHAR(originating_timestamp,'MM-DD HH24:MI') ts, SUBSTR(message_text,1,88) message_text FROM v$diag_alert_ext
WHERE  originating_timestamp > SYSTIMESTAMP - INTERVAL '1' DAY AND message_text LIKE '%ORA-%'
ORDER  BY originating_timestamp DESC FETCH FIRST 10 ROWS ONLY;
SET FEEDBACK ON

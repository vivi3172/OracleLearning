# 排錯手冊

## 使用方式

1. 用錯誤代碼找到下表的方向。
2. 依「由外往內」或「先看 log」的流程確認。
3. 解決後用[異常案例模板](../Templates/Incident-Case-Template.md)寫一篇放在 `cases/`，並在本頁最下方登錄。

官方錯誤說明網址格式為 `https://docs.oracle.com/error-help/db/ora-00942/`，把號碼換掉即可。

## 三個流程

### 連不上資料庫

```mermaid
flowchart TD
    A["連線失敗"] --> B{"錯誤代碼"}
    B -- "ORA-12154" --> C["用戶端：別名、TNS_ADMIN"]
    B -- "逾時 12170、12535" --> D["網路：防火牆、IP、port"]
    B -- "ORA-12541" --> E["主機：lsnrctl status"]
    B -- "ORA-12514" --> F["Service 是否註冊<br/>PDB 是否開啟"]
    B -- "ORA-01017、28000" --> G["帳號、密碼、container"]
    B -- "ORA-01034" --> H["Instance 未啟動<br/>查 alert log"]
```

### 資料庫開不起來

| 停在 | 原因方向 | 檢查 |
|---|---|---|
| 無法 NOMOUNT | 參數檔、記憶體、目錄權限 | ORA-01078、LRM-00109、alert log |
| NOMOUNT | Control file | ORA-00205，`SHOW PARAMETER control_files` |
| MOUNT | Datafile 或 redo log | ORA-01157、ORA-01113，`V$RECOVER_FILE` |
| OPEN 但應用不能用 | PDB 未開啟 | `SHOW PDBS` |

### 寫入停住或失敗

| 現象 | 檢查 |
|---|---|
| 所有交易停住，查詢正常 | Archive 目的地或 FRA 已滿（ORA-00257） |
| 單一表格寫不進去 | Tablespace（ORA-01653）或配額（ORA-01536、ORA-01950） |
| 單一 session 停住 | `V$SESSION.BLOCKING_SESSION` |

## 錯誤代碼速查

| 錯誤 | 意思 | 處理方向 | 章節 |
|---|---|---|---|
| ORA-00001 | 違反唯一約束 | 找重複值或 sequence 落後 | [Constraint](../02-SQL/03-Constraints-Indexes-Execution-Plans.md) |
| ORA-00054 | 資源忙碌 | 有未提交交易時執行 DDL | [交易與鎖](../02-SQL/02-Transactions-Locks-Read-Consistency.md) |
| ORA-00060 | 死結 | 統一更新順序，看 trace | [交易與鎖](../02-SQL/02-Transactions-Locks-Read-Consistency.md) |
| ORA-00257 | 歸檔空間不足 | 備份並刪除 archive log、擴充 FRA | [FRA](../06-Storage/03-ASM-OMF-FRA.md) |
| ORA-00439 | 功能未啟用 | 檢查 Edition | [版本差異](../12-Oracle-23ai-26ai/01-Version-Comparison.md) |
| ORA-00600 | 內部錯誤 | 收集 incident，聯絡 Oracle Support | [診斷](../10-Administration/05-Monitoring-and-Diagnostics.md) |
| ORA-00942 | 表不存在或無權限 | 查 owner、權限、container | [權限](../08-Security/01-Users-Privileges-Roles.md) |
| ORA-01017 | 帳號密碼錯誤 | 也確認連到正確的 PDB | [連線](../07-Network/02-Naming-SharedServer-Troubleshooting.md) |
| ORA-01031 | 權限不足 | 查直接授權與 role 差異 | [權限](../08-Security/01-Users-Privileges-Roles.md) |
| ORA-01113 | 檔案需要復原 | `RECOVER` | [復原](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md) |
| ORA-01555 | 快照過舊 | Undo 大小、查詢時間、提交頻率 | [Undo](../06-Storage/02-Space-and-Undo-Management.md) |
| ORA-01578 | Block 損壞 | RMAN block media recovery | [復原](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md) |
| ORA-01652 | TEMP 不足 | 找出大量排序的 SQL | [空間](../06-Storage/02-Space-and-Undo-Management.md) |
| ORA-01653 | Tablespace 無法擴充 | 加大 datafile，檢查磁碟 | [Tablespace](../06-Storage/01-Tablespace-and-Datafile.md) |
| ORA-02095 | 參數不可動態修改 | `SCOPE=SPFILE` 並重啟 | [參數](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md) |
| ORA-02292 | 有子資料 | 先處理子表 | [Constraint](../02-SQL/03-Constraints-Indexes-Execution-Plans.md) |
| ORA-04031 | Shared memory 不足 | Bind variable、SGA 大小 | [SQL 流程](../04-Oracle-Architecture/04-SQL-Execution-Flow.md) |
| ORA-04068 | Package 狀態失效 | 重新執行，檢查誰重新編譯 | [Package](../03-PLSQL/02-Stored-Program-Units.md) |
| ORA-12514 | 不認得 service | 註冊、PDB 狀態 | [Listener](../07-Network/01-Oracle-Net-and-Listener.md) |
| ORA-28000 | 帳號鎖定 | 找出來源後解鎖 | [Profile](../08-Security/02-Profiles-and-Auditing.md) |
| ORA-39002、39070 | Data Pump 無法開檔 | Directory 與 OS 權限 | [資料搬移](../10-Administration/03-Data-Movement.md) |
| ORA-47605 | SQL Firewall 違規 | 檢查允許清單 | [新功能](../12-Oracle-23ai-26ai/02-DBA-New-Features.md) |
| ORA-65096 | Common user 名稱錯誤 | 確認是否忘記切換到 PDB | [CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md) |

## 回報問題時要收集

時間點、完整錯誤（含代碼）、`VERSION_FULL`、影響範圍、最近異動、alert log 片段。放進知識庫前**移除主機名稱、IP、帳號與客戶資料**。

## 案例索引

| 日期 | 案例 | 環境 | 根因 |
|---|---|---|---|
| 2026-12-31 | [datafile 遺失導致 PDB 關閉](cases/2026-12-31-missing-datafile-closes-pdb.md) | 練習環境 | 檔案被刪除 |

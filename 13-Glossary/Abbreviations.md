# 常用縮寫速查表

共 75 個。「讀作」為業界常見唸法，老師可能不同。

| 縮寫 | 全名 | 說明 | 教材 |
|---|---|---|---|
| **ACID** | Atomicity, Consistency, Isolation, Durability | 交易四特性 | [交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md) |
| **ADDM** | Automatic Database Diagnostic Monitor | 自動效能診斷，讀作 adam | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md) |
| **ADG** | Active Data Guard | Standby 唯讀開啟同時套用 redo | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) |
| **ADR** | Automatic Diagnostic Repository | 診斷檔案目錄 | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md) |
| **ADRCI** | ADR Command Interpreter | ADR 命令列工具 | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md) |
| **ARCn** | Archiver Process | 歸檔程序 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| **ASH** | Active Session History | 活動 session 取樣，讀作 ash | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md) |
| **ASM** | Automatic Storage Management | 儲存管理 | [ASM、OMF 與 FRA](../06-Storage/03-ASM-OMF-FRA.md) |
| **ASMM** | Automatic Shared Memory Management | 自動調整 SGA 各區 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| **AWR** | Automatic Workload Repository | 效能快照 | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md) |
| **BCT** | Block Change Tracking | 加速增量備份 | [RMAN 備份基礎](../11-Backup-Recovery-HA/01-RMAN-Backup.md) |
| **CDB** | Container Database | 容器資料庫 | [Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md) |
| **CKPT** | Checkpoint Process | 檢查點程序 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| **CTAS** | Create Table As Select | 以查詢結果建表，讀作 C-tas | [Oracle SQL 基礎](../02-SQL/01-SQL-Fundamentals.md) |
| **DBCA** | Database Configuration Assistant | 建庫工具 | [安裝、DBCA 與手動建庫](../10-Administration/01-Install-DBCA-CreateDatabase.md) |
| **DBWn** | Database Writer | 資料寫入程序 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| **DCL** | Data Control Language | GRANT、REVOKE | [Oracle SQL 基礎](../02-SQL/01-SQL-Fundamentals.md) |
| **DDL** | Data Definition Language | CREATE、ALTER、DROP | [Oracle SQL 基礎](../02-SQL/01-SQL-Fundamentals.md) |
| **DG** | Data Guard | 備援方案 | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) |
| **DML** | Data Manipulation Language | INSERT、UPDATE、DELETE、MERGE | [Oracle SQL 基礎](../02-SQL/01-SQL-Fundamentals.md) |
| **DQL** | Data Query Language | SELECT | [Oracle SQL 基礎](../02-SQL/01-SQL-Fundamentals.md) |
| **DR** | Disaster Recovery | 災難復原 | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) |
| **DRCP** | Database Resident Connection Pooling | 資料庫端連線池 | [命名方法、Shared Server 與連線排錯](../07-Network/02-Naming-SharedServer-Troubleshooting.md) |
| **EE** | Enterprise Edition | 企業版 | [19c／23ai／26ai 版本差異](../12-Oracle-23ai-26ai/01-Version-Comparison.md) |
| **EM** | Enterprise Manager | 圖形化管理工具 | [安裝、DBCA 與手動建庫](../10-Administration/01-Install-DBCA-CreateDatabase.md) |
| **FGA** | Fine-Grained Auditing | 細緻稽核 | [Profile、資源限制與稽核](../08-Security/02-Profiles-and-Auditing.md) |
| **FK** | Foreign Key | 外鍵 | [Constraint、Index 與 Execution Plan](../02-SQL/03-Constraints-Indexes-Execution-Plans.md) |
| **FRA** | Fast Recovery Area | 快速復原區 | [ASM、OMF 與 FRA](../06-Storage/03-ASM-OMF-FRA.md) |
| **FSFO** | Fast-Start Failover | 自動故障切換 | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) |
| **GRP** | Guaranteed Restore Point | 保證還原點 | [Restore、Recover 與 Flashback](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md) |
| **HA** | High Availability | 高可用 | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) |
| **HNSW** | Hierarchical Navigable Small World | 記憶體向量索引 | [AI Vector Search、JSON Duality 與 Property Graph](../12-Oracle-23ai-26ai/03-AI-Vector-JSON-Graph.md) |
| **HWM** | High Water Mark | 高水位線 | [空間使用、回收與 Undo 管理](../06-Storage/02-Space-and-Undo-Management.md) |
| **IVF** | Inverted File Flat | 磁碟向量索引 | [AI Vector Search、JSON Duality 與 Property Graph](../12-Oracle-23ai-26ai/03-AI-Vector-JSON-Graph.md) |
| **LGWR** | Log Writer | 日誌寫入程序，讀作 log writer | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| **LMT** | Locally Managed Tablespace | 本地管理表格空間 | [Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md) |
| **LREG** | Listener Registration Process | 監聽註冊程序 | [Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md) |
| **MOS** | My Oracle Support | Oracle 支援網站 | [OPatch、RU 與 datapatch](../10-Administration/02-Patching.md) |
| **MRP** | Managed Recovery Process | Standby 套用程序 | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) |
| **MRP** | Monthly Recommended Patch | 每月建議修補。同縮寫，依上下文判斷 | [OPatch、RU 與 datapatch](../10-Administration/02-Patching.md) |
| **MV** | Materialized View | 實體化視圖 | [資料庫物件](../09-Database-Objects/01-Schema-Objects.md) |
| **MVCC** | Multi-Version Concurrency Control | 多版本並行控制 | [交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md) |
| **NETCA** | Oracle Net Configuration Assistant | 網路設定工具 | [安裝、DBCA 與手動建庫](../10-Administration/01-Install-DBCA-CreateDatabase.md) |
| **OJVM** | Oracle JavaVM | 資料庫內建 Java | [OPatch、RU 與 datapatch](../10-Administration/02-Patching.md) |
| **OMF** | Oracle Managed Files | 自動命名檔案 | [ASM、OMF 與 FRA](../06-Storage/03-ASM-OMF-FRA.md) |
| **OUI** | Oracle Universal Installer | 安裝程式 | [安裝、DBCA 與手動建庫](../10-Administration/01-Install-DBCA-CreateDatabase.md) |
| **PDB** | Pluggable Database | 可插拔資料庫 | [Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md) |
| **PGA** | Program Global Area | 程序私有記憶體 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| **PITR** | Point-in-Time Recovery | 時間點復原 | [Restore、Recover 與 Flashback](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md) |
| **PK** | Primary Key | 主鍵 | [Constraint、Index 與 Execution Plan](../02-SQL/03-Constraints-Indexes-Execution-Plans.md) |
| **PMON** | Process Monitor | 程序監控 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| **RAC** | Real Application Clusters | 叢集，讀作 rack | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) |
| **RAG** | Retrieval-Augmented Generation | 檢索增強生成 | [AI Vector Search、JSON Duality 與 Property Graph](../12-Oracle-23ai-26ai/03-AI-Vector-JSON-Graph.md) |
| **RBA** | Redo Byte Address | Redo 位址，由序號、block、位移組成 | [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) |
| **RFS** | Remote File Server | Standby 接收 redo 的程序 | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) |
| **RMAN** | Recovery Manager | 備份復原工具，讀作 R-man | [RMAN 備份基礎](../11-Backup-Recovery-HA/01-RMAN-Backup.md) |
| **RPO** | Recovery Point Objective | 可接受的資料遺失量 | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) |
| **RTO** | Recovery Time Objective | 可接受的停機時間 | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) |
| **RU** | Release Update | 季度更新 | [OPatch、RU 與 datapatch](../10-Administration/02-Patching.md) |
| **SCAN** | Single Client Access Name | RAC 單一連線名稱 | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) |
| **SCN** | System Change Number | 系統變更號碼 | [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) |
| **SE2** | Standard Edition 2 | 標準版 | [19c／23ai／26ai 版本差異](../12-Oracle-23ai-26ai/01-Version-Comparison.md) |
| **SGA** | System Global Area | 共用記憶體 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| **SID** | System Identifier | Instance 名稱 | [Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md) |
| **SID** | Session Identifier | V$SESSION 的 session 編號。同縮寫，依上下文判斷 | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md) |
| **SMON** | System Monitor | 系統監控程序 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| **SPFILE** | Server Parameter File | 伺服器參數檔，讀作 S-P-file | [參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md) |
| **SPM** | SQL Plan Management | 執行計畫管理 | [SQL Tuning 與存取路徑](../10-Administration/06-SQL-Tuning-Basics.md) |
| **SRL** | Standby Redo Log | 備用重做日誌 | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) |
| **TCL** | Transaction Control Language | COMMIT、ROLLBACK | [Oracle SQL 基礎](../02-SQL/01-SQL-Fundamentals.md) |
| **TDE** | Transparent Data Encryption | 透明資料加密 | [19c／23ai／26ai 版本差異](../12-Oracle-23ai-26ai/01-Version-Comparison.md) |
| **TNS** | Transparent Network Substrate | Oracle Net 底層 | [Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md) |
| **TTS** | Transportable Tablespace | 可傳輸表格空間 | [資料載入與傳輸](../10-Administration/03-Data-Movement.md) |
| **UGA** | User Global Area | Session 狀態記憶體 | [命名方法、Shared Server 與連線排錯](../07-Network/02-Naming-SharedServer-Troubleshooting.md) |
| **VPD** | Virtual Private Database | 依使用者自動加上查詢條件的列級安全 | [使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md) |

## 檔名與指令

| 名稱 | 說明 |
|---|---|
| `listener.ora` | 伺服器端 listener 設定 |
| `tnsnames.ora` | 連線別名 |
| `sqlnet.ora` | 命名順序、加密、逾時 |
| `/etc/oratab` | 主機上資料庫與 Oracle Home 的對照 |
| `catcdb.sql`、`catalog.sql`、`catproc.sql` | 建立資料字典與內建套件 |
| `utlrp.sql` | 重新編譯 INVALID 物件 |
| `lsnrctl`、`tnsping` | 管理 listener、測試別名 |
| `expdp`、`impdp`、`sqlldr` | 匯出、匯入、載入 |
| `orapwd` | 建立密碼檔 |
| `adrci`、`tkprof` | 診斷工具、trace 整理 |

# 課程內容與預備知識對照表

單元名稱取自[官方大綱](Course-Outline.md)；其餘欄位是本教材的學習建議。「預估時間」是對應章節的合計，同一章節支援多個單元時會重複出現，**不能直接加總**。完成後把 `[ ]` 改成 `[x]`。

| 層級 | 意義 | 章節時間合計 |
|---|---|---|
| **P0** | 上課前必須理解 | 24.2 小時 |
| **P1** | 建議熟悉 | 16.5 小時 |
| **P2** | 課程中或課後 | 2.8 小時 |

## 30 個單元

| # | 官方課程主題 | 先備知識 | 對應章節 | 預習順序 | 重要程度 | 預估時間 | 實作 | 完成 |
|---|---|---|---|---|---|---|---|---|
| 1 | Oracle資料庫介紹 | Instance、SGA、程序；Linux 程序 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md)<br>[實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md)<br>[一句 SQL 的完整旅程](../04-Oracle-Architecture/04-SQL-Execution-Flow.md) | 7 | P0 | 240 分 | 需要 | [ ] |
| 2 | 存取Oracle資料庫 | Shell 環境變數、SQL\*Plus、SYSDBA | [Shell、環境變數與 vi](../01-Linux/02-Shell-and-Oracle-Environment.md)<br>[資料字典與動態效能視圖](../09-Database-Objects/02-Data-Dictionary.md)<br>[安裝、DBCA 與手動建庫](../10-Administration/01-Install-DBCA-CreateDatabase.md) | 2 | P0 | 210 分 | 需要 | [ ] |
| 3 | 使用DBCA建立資料庫 | Oracle Home 與 Base、CDB 與 PDB | [安裝、DBCA 與手動建庫](../10-Administration/01-Install-DBCA-CreateDatabase.md) | 20 | P1 | 75 分 | 選做 | [ ] |
| 4 | 使用SQL指令建立資料庫 | 啟動階段、參數檔、控制檔 | [安裝、DBCA 與手動建庫](../10-Administration/01-Install-DBCA-CreateDatabase.md)<br>[參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md) | 9 | P1 | 150 分 | 選做 | [ ] |
| 5 | 開啟與關閉資料庫執行個體 | NOMOUNT、MOUNT、OPEN；交易 | [參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md) | 9 | P0 | 75 分 | 需要 | [ ] |
| 6 | 管理資料庫執行個體 | PFILE 與 SPFILE、資料字典、alert log | [參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md)<br>[資料字典與動態效能視圖](../09-Database-Objects/02-Data-Dictionary.md)<br>[監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md) | 9 | P0 | 210 分 | 需要 | [ ] |
| 7 | Oracle Net服務概述 | IP、port、程序 | [程序、資源、網路與 Log 排查](../01-Linux/03-Process-Resource-Network-Logs.md)<br>[Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md) | 3 | P0 | 165 分 | 需要 | [ ] |
| 8 | 設定命名方法 | 環境變數、文字檔編輯 | [命名方法、Shared Server 與連線排錯](../07-Network/02-Naming-SharedServer-Troubleshooting.md) | 16 | P0 | 75 分 | 需要 | [ ] |
| 9 | 設定與管理監聽器 | Service 與 SID、LREG | [Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md) | 15 | P0 | 90 分 | 需要 | [ ] |
| 10 | 設定共用伺服器架構 | Server process、SGA 與 PGA | [命名方法、Shared Server 與連線排錯](../07-Network/02-Naming-SharedServer-Troubleshooting.md) | 16 | P1 | 75 分 | 需要 | [ ] |
| 11 | 使用seed建立PDB | CDB、root、seed | [Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md)<br>[PDB 的建立、複製、插拔與管理](../05-Multitenant/02-PDB-Management.md) | 11 | P0 | 165 分 | 需要 | [ ] |
| 12 | 使用其他技術建立PDB | Redo 與 undo、ARCHIVELOG | [PDB 的建立、複製、插拔與管理](../05-Multitenant/02-PDB-Management.md) | 12 | P0 | 90 分 | 需要 | [ ] |
| 13 | 管理PDB | 啟動階段、參數 | [PDB 的建立、複製、插拔與管理](../05-Multitenant/02-PDB-Management.md) | 12 | P0 | 90 分 | 需要 | [ ] |
| 14 | 資料庫儲存概述 | Datafile 與 segment 的關係 | [Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md)<br>[ASM、OMF 與 FRA](../06-Storage/03-ASM-OMF-FRA.md) | 13 | P0 | 135 分 | 需要 | [ ] |
| 15 | 建立與管理表格空間 | Linux 磁碟空間、權限 | [Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md) | 13 | P0 | 90 分 | 需要 | [ ] |
| 16 | 改善儲存空間使用 | Block、高水位線、索引 | [空間使用、回收與 Undo 管理](../06-Storage/02-Space-and-Undo-Management.md) | 21 | P1 | 75 分 | 需要 | [ ] |
| 17 | 管理還原資料 | 交易、讀取一致性 | [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md)<br>[空間使用、回收與 Undo 管理](../06-Storage/02-Space-and-Undo-Management.md) | 8 | P0 | 165 分 | 需要 | [ ] |
| 18 | 建立與管理使用者帳戶 | Schema、tablespace 配額 | [使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md) | 14 | P0 | 75 分 | 需要 | [ ] |
| 19 | 設定權限與角色授權 | DCL、schema 物件 | [使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md)<br>[Procedure、Function、Package 與 Trigger](../03-PLSQL/02-Stored-Program-Units.md) | 14 | P0 | 150 分 | 需要 | [ ] |
| 20 | 設定使用者資源限制 | Session、密碼政策 | [Profile、資源限制與稽核](../08-Security/02-Profiles-and-Auditing.md) | 22 | P1 | 75 分 | 需要 | [ ] |
| 21 | 實施資料庫稽核 | 權限、tablespace | [Profile、資源限制與稽核](../08-Security/02-Profiles-and-Auditing.md) | 22 | P1 | 75 分 | 需要 | [ ] |
| 22 | 載入與傳輸資料介紹 | DDL 與 DML、檔案權限 | [資料載入與傳輸](../10-Administration/03-Data-Movement.md) | 17 | P0 | 90 分 | 需要 | [ ] |
| 23 | 載入資料 | CSV 格式、資料型別、約束 | [資料載入與傳輸](../10-Administration/03-Data-Movement.md) | 17 | P0 | 90 分 | 需要 | [ ] |
| 24 | 傳輸資料 | Schema、directory、tablespace | [資料載入與傳輸](../10-Administration/03-Data-Movement.md) | 17 | P0 | 90 分 | 需要 | [ ] |
| 25 | 使用外部表格載入與傳輸資料 | SELECT、資料型別 | [資料載入與傳輸](../10-Administration/03-Data-Movement.md) | 17 | P0 | 90 分 | 需要 | [ ] |
| 26 | 自動維護工作概述 | Optimizer 統計、排程 | [自動維護工作與維護窗口](../10-Administration/04-Automated-Maintenance.md) | 23 | P1 | 45 分 | 需要 | [ ] |
| 27 | 自動維護工作之管理工作與窗口 | Scheduler、Resource Manager 概念 | [自動維護工作與維護窗口](../10-Administration/04-Automated-Maintenance.md) | 23 | P1 | 45 分 | 需要 | [ ] |
| 28 | 資料庫監控與效能調校概述 | 程序、wait event | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md)<br>[程序、資源、網路與 Log 排查](../01-Linux/03-Process-Resource-Network-Logs.md) | 3 | P1 | 150 分 | 需要 | [ ] |
| 29 | 監控資料庫效能 | V$ view、alert log | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md) | 24 | P1 | 75 分 | 需要 | [ ] |
| 30 | 分析SQL與最佳化存取路徑 | 索引、執行計畫、統計 | [Constraint、Index 與 Execution Plan](../02-SQL/03-Constraints-Indexes-Execution-Plans.md)<br>[SQL Tuning 與存取路徑](../10-Administration/06-SQL-Tuning-Basics.md) | 19 | P1 | 135 分 | 需要 | [ ] |

「預習順序」對應下方的章節順序編號，取該單元最早要讀的章節。

## 預備知識與課程目標

| 官方要求 | 對應章節 | 重要程度 | 預估時間 | 完成 |
|---|---|---|---|---|
| Linux 系統基本操作 | [Linux 檔案系統、使用者與權限](../01-Linux/01-Filesystem-and-Permissions.md)<br>[Shell、環境變數與 vi](../01-Linux/02-Shell-and-Oracle-Environment.md)<br>[程序、資源、網路與 Log 排查](../01-Linux/03-Process-Resource-Network-Logs.md) | P0 | 240 分 | [ ] |
| SQL 基本知識 | [Oracle SQL 基礎](../02-SQL/01-SQL-Fundamentals.md)<br>[交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md)<br>[Constraint、Index 與 Execution Plan](../02-SQL/03-Constraints-Indexes-Execution-Plans.md) | P0 | 255 分 | [ ] |
| PL/SQL 基本知識 | [PL/SQL 基礎](../03-PLSQL/01-PLSQL-Fundamentals.md)<br>[Procedure、Function、Package 與 Trigger](../03-PLSQL/02-Stored-Program-Units.md) | P0 | 165 分 | [ ] |
| 基本備份與復原（課程目標） | [RMAN 備份基礎](../11-Backup-Recovery-HA/01-RMAN-Backup.md)<br>[Restore、Recover 與 Flashback](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md) | P1 | 165 分 | [ ] |

## 不在大綱內的章節

| 章節 | 層級 | 為什麼仍收錄 |
|---|---|---|
| [Oracle 與 MSSQL 差異比較](../02-SQL/04-Oracle-vs-MSSQL.md) | P0 | 利用你的 MSSQL 經驗加速理解 |
| [資料庫物件](../09-Database-Objects/01-Schema-Objects.md) | P1 | 管理權限與空間時會用到 |
| [19c／23ai／26ai 版本差異](../12-Oracle-23ai-26ai/01-Version-Comparison.md) | P1 | 避免混淆 19c、23ai、26ai |
| [DBA 必知的新功能](../12-Oracle-23ai-26ai/02-DBA-New-Features.md) | P1 | 日常管理可能遇到 |
| [OPatch、RU 與 datapatch](../10-Administration/02-Patching.md) | P2 | DBA 例行工作，你曾實作過 |
| [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) | P2 | 你曾實作 Data Guard，補足原理 |
| [AI Vector Search、JSON Duality 與 Property Graph](../12-Oracle-23ai-26ai/03-AI-Vector-JSON-Graph.md) | P2 | 聽到 AI 名詞時能理解 |

## 建議閱讀順序

| 順序 | 章節 | 層級 | 時間 |
|---|---|---|---|
| 1 | [Linux 檔案系統、使用者與權限](../01-Linux/01-Filesystem-and-Permissions.md) | P0 | 90 分 |
| 2 | [Shell、環境變數與 vi](../01-Linux/02-Shell-and-Oracle-Environment.md) | P0 | 75 分 |
| 3 | [程序、資源、網路與 Log 排查](../01-Linux/03-Process-Resource-Network-Logs.md) | P0 | 75 分 |
| 4 | [Oracle SQL 基礎](../02-SQL/01-SQL-Fundamentals.md) | P0 | 90 分 |
| 5 | [交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md) | P0 | 90 分 |
| 6 | [Oracle 與 MSSQL 差異比較](../02-SQL/04-Oracle-vs-MSSQL.md) | P0 | 45 分 |
| 7 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) | P0 | 90 分 |
| 8 | [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) | P0 | 90 分 |
| 9 | [參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md) | P0 | 75 分 |
| 10 | [資料字典與動態效能視圖](../09-Database-Objects/02-Data-Dictionary.md) | P0 | 60 分 |
| 11 | [Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md) | P0 | 75 分 |
| 12 | [PDB 的建立、複製、插拔與管理](../05-Multitenant/02-PDB-Management.md) | P0 | 90 分 |
| 13 | [Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md) | P0 | 90 分 |
| 14 | [使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md) | P0 | 75 分 |
| 15 | [Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md) | P0 | 90 分 |
| 16 | [命名方法、Shared Server 與連線排錯](../07-Network/02-Naming-SharedServer-Troubleshooting.md) | P0 | 75 分 |
| 17 | [資料載入與傳輸](../10-Administration/03-Data-Movement.md) | P0 | 90 分 |
| 18 | [PL/SQL 基礎](../03-PLSQL/01-PLSQL-Fundamentals.md) | P0 | 90 分 |
| 19 | [Constraint、Index 與 Execution Plan](../02-SQL/03-Constraints-Indexes-Execution-Plans.md) | P1 | 75 分 |
| 20 | [安裝、DBCA 與手動建庫](../10-Administration/01-Install-DBCA-CreateDatabase.md) | P1 | 75 分 |
| 21 | [空間使用、回收與 Undo 管理](../06-Storage/02-Space-and-Undo-Management.md) | P1 | 75 分 |
| 22 | [Profile、資源限制與稽核](../08-Security/02-Profiles-and-Auditing.md) | P1 | 75 分 |
| 23 | [自動維護工作與維護窗口](../10-Administration/04-Automated-Maintenance.md) | P1 | 45 分 |
| 24 | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md) | P1 | 75 分 |
| 25 | [SQL Tuning 與存取路徑](../10-Administration/06-SQL-Tuning-Basics.md) | P1 | 60 分 |
| 26 | [RMAN 備份基礎](../11-Backup-Recovery-HA/01-RMAN-Backup.md) | P1 | 90 分 |
| 27 | [Restore、Recover 與 Flashback](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md) | P1 | 75 分 |
| 28 | [一句 SQL 的完整旅程](../04-Oracle-Architecture/04-SQL-Execution-Flow.md) | P1 | 60 分 |
| 29 | [ASM、OMF 與 FRA](../06-Storage/03-ASM-OMF-FRA.md) | P1 | 45 分 |
| 30 | [Procedure、Function、Package 與 Trigger](../03-PLSQL/02-Stored-Program-Units.md) | P1 | 75 分 |
| 31 | [資料庫物件](../09-Database-Objects/01-Schema-Objects.md) | P1 | 60 分 |
| 32 | [19c／23ai／26ai 版本差異](../12-Oracle-23ai-26ai/01-Version-Comparison.md) | P1 | 45 分 |
| 33 | [DBA 必知的新功能](../12-Oracle-23ai-26ai/02-DBA-New-Features.md) | P1 | 60 分 |
| 34 | [OPatch、RU 與 datapatch](../10-Administration/02-Patching.md) | P2 | 45 分 |
| 35 | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) | P2 | 60 分 |
| 36 | [AI Vector Search、JSON Duality 與 Property Graph](../12-Oracle-23ai-26ai/03-AI-Vector-JSON-Graph.md) | P2 | 60 分 |

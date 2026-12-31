# 學習計畫：7 天、14 天、30 天

## 怎麼選

| 計畫 | 每天平均 | 涵蓋 | 適合 |
|---|---|---|---|
| [7 天](#7-天衝刺) | 3.8 小時 | P0 全部、Lab 00、01、04 | 時間不多，先求跟得上 |
| [14 天](#14-天標準) | 2.4 小時 | P0 全部＋主要 P1 | **多數情況建議** |
| [30 天](#30-天完整) | 1.7 小時 | 全部章節與 Lab | 有時間打底 |

時間是閱讀加操作的估計，請依實際速度調整。你已有 MSSQL 經驗，SQL 與索引章節可能較快；Linux 與架構章節請不要省。

**依開課日選擇**（以 2026-12-31 計算）：

| 班次 | 剩餘天數 | 建議 |
|---|---|---|
| 2027-01-25 | 25 天 | 14 天計畫，剩下的時間做 Lab 02、03、05、06 與補讀備份章節 |
| 2027-03-02 | 61 天 | 30 天計畫，再用兩週複習 |
| 2027-06-14 | 165 天 | 30 天計畫，隔月重做 Lab 並複習 |

## 每天的讀法

1. **5 分鐘**：看學習目標與第 2 節名詞，標出不懂的。
2. **主要時間**：讀第 3～5 節，再親手執行第 6 節。先預測結果，再按 Enter。
3. **15 分鐘**：做自我測驗。答錯的寫進筆記，隔天先複習。
4. **5 分鐘**：不看教材，口述今天的重點。

進度落後時，保留第 3、4、10、13、15 節，延後其他部分，不要整章跳過。

## 7 天衝刺

| 天 | 主題 | 章節 | 實作 | 時間 | 完成 |
|---|---|---|---|---|---|
| 1 | Linux 與環境 | [Linux 檔案系統、使用者與權限](../01-Linux/01-Filesystem-and-Permissions.md)<br>[Shell、環境變數與 vi](../01-Linux/02-Shell-and-Oracle-Environment.md) | [Lab 00 建立練習環境](../15-Labs/Lab-00-Environment-Setup.md) | 3.8 小時 | [ ] |
| 2 | Linux 排查與 SQL | [程序、資源、網路與 Log 排查](../01-Linux/03-Process-Resource-Network-Logs.md)<br>[Oracle SQL 基礎](../02-SQL/01-SQL-Fundamentals.md)<br>[Oracle 與 MSSQL 差異比較](../02-SQL/04-Oracle-vs-MSSQL.md) | — | 3.5 小時 | [ ] |
| 3 | 交易與 PL/SQL | [交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md)<br>[PL/SQL 基礎](../03-PLSQL/01-PLSQL-Fundamentals.md) | — | 3 小時 | [ ] |
| 4 | 核心架構 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md)<br>[實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) | [Lab 01 接手陌生的資料庫](../15-Labs/Lab-01-Explore-Architecture.md) | 3.8 小時 | [ ] |
| 5 | 啟停與 PDB | [參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md)<br>[Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md)<br>[PDB 的建立、複製、插拔與管理](../05-Multitenant/02-PDB-Management.md) | — | 4 小時 | [ ] |
| 6 | 儲存、安全、字典 | [Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md)<br>[使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md)<br>[資料字典與動態效能視圖](../09-Database-Objects/02-Data-Dictionary.md) | — | 3.8 小時 | [ ] |
| 7 | 網路與資料搬移 | [Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md)<br>[命名方法、Shared Server 與連線排錯](../07-Network/02-Naming-SharedServer-Troubleshooting.md)<br>[資料載入與傳輸](../10-Administration/03-Data-Movement.md) | [Lab 04 連線故障演練](../15-Labs/Lab-04-Connection-Troubleshooting.md) | 5 小時 | [ ] |

第 7 天結束前做一次 [P0 總測驗](../16-Quizzes/01-P0-Readiness.md)。

## 14 天標準

| 天 | 主題 | 章節 | 實作 | 時間 | 完成 |
|---|---|---|---|---|---|
| 1 | Linux 基礎 | [Linux 檔案系統、使用者與權限](../01-Linux/01-Filesystem-and-Permissions.md) | [Lab 00 建立練習環境](../15-Labs/Lab-00-Environment-Setup.md) | 2.5 小時 | [ ] |
| 2 | 環境與排查 | [Shell、環境變數與 vi](../01-Linux/02-Shell-and-Oracle-Environment.md)<br>[程序、資源、網路與 Log 排查](../01-Linux/03-Process-Resource-Network-Logs.md) | — | 2.5 小時 | [ ] |
| 3 | SQL | [Oracle SQL 基礎](../02-SQL/01-SQL-Fundamentals.md)<br>[Oracle 與 MSSQL 差異比較](../02-SQL/04-Oracle-vs-MSSQL.md) | — | 2.2 小時 | [ ] |
| 4 | 交易與鎖 | [交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md) | [Lab 01 接手陌生的資料庫](../15-Labs/Lab-01-Explore-Architecture.md) | 2.2 小時 | [ ] |
| 5 | PL/SQL | [PL/SQL 基礎](../03-PLSQL/01-PLSQL-Fundamentals.md) | — | 1.5 小時 | [ ] |
| 6 | 記憶體與程序 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md)<br>[資料字典與動態效能視圖](../09-Database-Objects/02-Data-Dictionary.md) | — | 2.5 小時 | [ ] |
| 7 | 檔案與 redo、undo | [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) | — | 1.5 小時 | [ ] |
| 8 | 啟停、CDB | [參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md)<br>[Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md) | — | 2.5 小時 | [ ] |
| 9 | PDB 管理 | [PDB 的建立、複製、插拔與管理](../05-Multitenant/02-PDB-Management.md) | [Lab 03 PDB 的一生](../15-Labs/Lab-03-PDB-Lifecycle.md) | 2.5 小時 | [ ] |
| 10 | 儲存 | [Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md)<br>[空間使用、回收與 Undo 管理](../06-Storage/02-Space-and-Undo-Management.md) | — | 2.8 小時 | [ ] |
| 11 | 使用者與稽核 | [使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md)<br>[Profile、資源限制與稽核](../08-Security/02-Profiles-and-Auditing.md) | — | 2.5 小時 | [ ] |
| 12 | 網路 | [Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md)<br>[命名方法、Shared Server 與連線排錯](../07-Network/02-Naming-SharedServer-Troubleshooting.md) | — | 2.8 小時 | [ ] |
| 13 | 資料搬移與維護 | [資料載入與傳輸](../10-Administration/03-Data-Movement.md)<br>[自動維護工作與維護窗口](../10-Administration/04-Automated-Maintenance.md) | — | 2.2 小時 | [ ] |
| 14 | 監控、索引與總複習 | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md)<br>[Constraint、Index 與 Execution Plan](../02-SQL/03-Constraints-Indexes-Execution-Plans.md) | [Lab 04 連線故障演練](../15-Labs/Lab-04-Connection-Troubleshooting.md) | 3.2 小時 | [ ] |

完成後做 [P0 總測驗](../16-Quizzes/01-P0-Readiness.md)與[情境題](../16-Quizzes/02-Scenarios.md)。

此計畫未包含：[Procedure、Function、Package 與 Trigger](../03-PLSQL/02-Stored-Program-Units.md)、[一句 SQL 的完整旅程](../04-Oracle-Architecture/04-SQL-Execution-Flow.md)、[ASM、OMF 與 FRA](../06-Storage/03-ASM-OMF-FRA.md)、[資料庫物件](../09-Database-Objects/01-Schema-Objects.md)、[安裝、DBCA 與手動建庫](../10-Administration/01-Install-DBCA-CreateDatabase.md)、[OPatch、RU 與 datapatch](../10-Administration/02-Patching.md)、[SQL Tuning 與存取路徑](../10-Administration/06-SQL-Tuning-Basics.md)、[RMAN 備份基礎](../11-Backup-Recovery-HA/01-RMAN-Backup.md)、[Restore、Recover 與 Flashback](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md)、[高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md)、[19c／23ai／26ai 版本差異](../12-Oracle-23ai-26ai/01-Version-Comparison.md)、[DBA 必知的新功能](../12-Oracle-23ai-26ai/02-DBA-New-Features.md)、[AI Vector Search、JSON Duality 與 Property Graph](../12-Oracle-23ai-26ai/03-AI-Vector-JSON-Graph.md)。行有餘力時，先讀 [SQL Tuning 與存取路徑](../10-Administration/06-SQL-Tuning-Basics.md)（單元 30）與 [安裝、DBCA 與手動建庫](../10-Administration/01-Install-DBCA-CreateDatabase.md)（單元 3、4），再讀 RMAN 與復原兩章。

## 30 天完整

| 天 | 主題 | 章節 | 實作 | 時間 | 完成 |
|---|---|---|---|---|---|
| 1 | Linux 檔案系統、使用者與權限 | [Linux 檔案系統、使用者與權限](../01-Linux/01-Filesystem-and-Permissions.md) | — | 1.5 小時 | [ ] |
| 2 | 練習環境 | — | [Lab 00 建立練習環境](../15-Labs/Lab-00-Environment-Setup.md) | 1 小時 | [ ] |
| 3 | 環境與排查 | [Shell、環境變數與 vi](../01-Linux/02-Shell-and-Oracle-Environment.md) | — | 1.2 小時 | [ ] |
| 4 | 環境與排查 | [程序、資源、網路與 Log 排查](../01-Linux/03-Process-Resource-Network-Logs.md) | — | 1.2 小時 | [ ] |
| 5 | SQL | [Oracle SQL 基礎](../02-SQL/01-SQL-Fundamentals.md) | — | 1.5 小時 | [ ] |
| 6 | 交易與鎖 | [交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md) | — | 1.5 小時 | [ ] |
| 7 | MSSQL 對照與索引 | [Oracle 與 MSSQL 差異比較](../02-SQL/04-Oracle-vs-MSSQL.md)<br>[Constraint、Index 與 Execution Plan](../02-SQL/03-Constraints-Indexes-Execution-Plans.md) | — | 2 小時 | [ ] |
| 8 | PL/SQL | [PL/SQL 基礎](../03-PLSQL/01-PLSQL-Fundamentals.md) | — | 1.5 小時 | [ ] |
| 9 | Stored program | [Procedure、Function、Package 與 Trigger](../03-PLSQL/02-Stored-Program-Units.md) | — | 1.2 小時 | [ ] |
| 10 | 記憶體與程序 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) | — | 1.5 小時 | [ ] |
| 11 | Redo、undo | [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) | — | 1.5 小時 | [ ] |
| 12 | 啟停 | [參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md) | [Lab 01 接手陌生的資料庫](../15-Labs/Lab-01-Explore-Architecture.md) | 2 小時 | [ ] |
| 13 | SQL 旅程與資料字典 | [一句 SQL 的完整旅程](../04-Oracle-Architecture/04-SQL-Execution-Flow.md)<br>[資料字典與動態效能視圖](../09-Database-Objects/02-Data-Dictionary.md) | — | 2 小時 | [ ] |
| 14 | CDB 與 PDB | [Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md) | — | 1.2 小時 | [ ] |
| 15 | PDB 管理 | [PDB 的建立、複製、插拔與管理](../05-Multitenant/02-PDB-Management.md) | — | 1.5 小時 | [ ] |
| 16 | PDB 實作與第 1 次複習 | — | [Lab 03 PDB 的一生](../15-Labs/Lab-03-PDB-Lifecycle.md) | 1 小時 | [ ] |
| 17 | Tablespace | [Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md) | — | 1.5 小時 | [ ] |
| 18 | 空間與 undo | [空間使用、回收與 Undo 管理](../06-Storage/02-Space-and-Undo-Management.md)<br>[ASM、OMF 與 FRA](../06-Storage/03-ASM-OMF-FRA.md) | — | 2 小時 | [ ] |
| 19 | 使用者 | [使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md) | [Lab 02 準備空間與帳號](../15-Labs/Lab-02-Storage-and-Users.md) | 2.2 小時 | [ ] |
| 20 | Profile 與稽核 | [Profile、資源限制與稽核](../08-Security/02-Profiles-and-Auditing.md) | — | 1.2 小時 | [ ] |
| 21 | Listener | [Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md) | — | 1.5 小時 | [ ] |
| 22 | 命名與排錯 | [命名方法、Shared Server 與連線排錯](../07-Network/02-Naming-SharedServer-Troubleshooting.md) | [Lab 04 連線故障演練](../15-Labs/Lab-04-Connection-Troubleshooting.md) | 2 小時 | [ ] |
| 23 | 資料搬移 | [資料載入與傳輸](../10-Administration/03-Data-Movement.md) | — | 1.5 小時 | [ ] |
| 24 | 物件與自動維護 | [資料庫物件](../09-Database-Objects/01-Schema-Objects.md)<br>[自動維護工作與維護窗口](../10-Administration/04-Automated-Maintenance.md) | — | 1.8 小時 | [ ] |
| 25 | 建庫與 patch | [安裝、DBCA 與手動建庫](../10-Administration/01-Install-DBCA-CreateDatabase.md)<br>[OPatch、RU 與 datapatch](../10-Administration/02-Patching.md) | — | 2 小時 | [ ] |
| 26 | 監控與調校 | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md)<br>[SQL Tuning 與存取路徑](../10-Administration/06-SQL-Tuning-Basics.md) | — | 2.2 小時 | [ ] |
| 27 | 備份 | [RMAN 備份基礎](../11-Backup-Recovery-HA/01-RMAN-Backup.md) | — | 1.5 小時 | [ ] |
| 28 | 復原 | [Restore、Recover 與 Flashback](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md) | [Lab 05 備份復原演練](../15-Labs/Lab-05-Backup-Recovery-Drill.md) | 2.8 小時 | [ ] |
| 29 | 版本與新功能 | [19c／23ai／26ai 版本差異](../12-Oracle-23ai-26ai/01-Version-Comparison.md)<br>[DBA 必知的新功能](../12-Oracle-23ai-26ai/02-DBA-New-Features.md) | — | 1.8 小時 | [ ] |
| 30 | 高可用、AI 名詞與總驗收 | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md)<br>[AI Vector Search、JSON Duality 與 Property Graph](../12-Oracle-23ai-26ai/03-AI-Vector-JSON-Graph.md) | [Lab 06 上課前總驗收](../15-Labs/Lab-06-Capstone.md) | 4 小時 | [ ] |

每 7 天安排一次 30 分鐘複習：重做錯題，並瀏覽[易混淆概念](../13-Glossary/Common-Confusions.md)。

## 上課前一天

- [ ] 重讀[易混淆概念](../13-Glossary/Common-Confusions.md)
- [ ] 快速瀏覽每章第 12 節「課堂常見用語」
- [ ] 準備[想問老師的問題](../17-Class-Notes/README.md)
- [ ] 不再讀新內容，早點休息

## 課程期間與課後

- 每晚 30 分鐘：整理筆記、預看隔天單元的第 2 與第 12 節。
- 課後第 1 週：重做課堂實作。
- 課後第 2～4 週：讀未完成的 P1 與 P2，完成 [Lab 05](../15-Labs/Lab-05-Backup-Recovery-Drill.md) 與 [Lab 06](../15-Labs/Lab-06-Capstone.md)。

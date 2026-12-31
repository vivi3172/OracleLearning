# 學習進度檢查表

「能做到」才打勾，不是「讀過」就打勾。完成後把 `[ ]` 改成 `[x]` 並提交 Git，就能看到進步。

## P0：上課前必須理解

| 完成 | 章節 | 我能做到 | 測驗答對 | 日期 |
|---|---|---|---|---|
| [ ] | [Linux 檔案系統、使用者與權限](../01-Linux/01-Filesystem-and-Permissions.md) | 看懂 `ls -l` 的每一欄，會設定 640、750 | ／ | |
| [ ] | [Shell、環境變數與 vi](../01-Linux/02-Shell-and-Oracle-Environment.md) | 能說明五個 Oracle 環境變數，會用 vi 修改檔案 | ／ | |
| [ ] | [程序、資源、網路與 Log 排查](../01-Linux/03-Process-Resource-Network-Logs.md) | 能用指令確認 instance、listener、port、磁碟 | ／ | |
| [ ] | [Oracle SQL 基礎](../02-SQL/01-SQL-Fundamentals.md) | 能寫含 JOIN、GROUP BY 與日期條件的查詢 | ／ | |
| [ ] | [交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md) | 能解釋 implicit commit 與讀取一致性，能找出 blocker | ／ | |
| [ ] | [Oracle 與 MSSQL 差異比較](../02-SQL/04-Oracle-vs-MSSQL.md) | 能說出五個最容易踩雷的 MSSQL 差異 | ／ | |
| [ ] | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) | 能畫出 SGA、PGA 與主要背景程序 | ／ | |
| [ ] | [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) | 能說明 COMMIT 時發生什麼，undo 與 redo 的分工 | ／ | |
| [ ] | [參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md) | 能說出三個啟動階段與各讀取什麼檔案 | ／ | |
| [ ] | [資料字典與動態效能視圖](../09-Database-Objects/02-Data-Dictionary.md) | 能自己找到需要的 view | ／ | |
| [ ] | [Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md) | 能說明 CDB、root、seed、PDB，以及 common 與 local user | ／ | |
| [ ] | [PDB 的建立、複製、插拔與管理](../05-Multitenant/02-PDB-Management.md) | 能建立、複製、拔插 PDB 並設定自動開啟 | ／ | |
| [ ] | [Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md) | 能建立 tablespace 並查使用率 | ／ | |
| [ ] | [使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md) | 能建立帳號並用 role 授權 | ／ | |
| [ ] | [Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md) | 能描述連線過程與兩種註冊 | ／ | |
| [ ] | [命名方法、Shared Server 與連線排錯](../07-Network/02-Naming-SharedServer-Troubleshooting.md) | 看到錯誤代碼能說出哪一層有問題 | ／ | |
| [ ] | [資料載入與傳輸](../10-Administration/03-Data-Movement.md) | 能載入 CSV，能用 Data Pump 匯出匯入 | ／ | |
| [ ] | [PL/SQL 基礎](../03-PLSQL/01-PLSQL-Fundamentals.md) | 能看懂含 cursor 與 exception 的區塊 | ／ | |

## P1：建議熟悉

| 完成 | 章節 | 我能做到 | 測驗答對 | 日期 |
|---|---|---|---|---|
| [ ] | [Constraint、Index 與 Execution Plan](../02-SQL/03-Constraints-Indexes-Execution-Plans.md) | 能讀取實際執行計畫並比較 Buffers | ／ | |
| [ ] | [安裝、DBCA 與手動建庫](../10-Administration/01-Install-DBCA-CreateDatabase.md) | 能說明手動建庫的步驟與原因 | ／ | |
| [ ] | [空間使用、回收與 Undo 管理](../06-Storage/02-Space-and-Undo-Management.md) | 能說明高水位線與 ORA-01555 | ／ | |
| [ ] | [Profile、資源限制與稽核](../08-Security/02-Profiles-and-Auditing.md) | 能建立 profile 與 audit policy | ／ | |
| [ ] | [自動維護工作與維護窗口](../10-Administration/04-Automated-Maintenance.md) | 能說出三個自動維護工作與查詢方式 | ／ | |
| [ ] | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md) | 能找到 alert log 並判讀主要 wait event | ／ | |
| [ ] | [SQL Tuning 與存取路徑](../10-Administration/06-SQL-Tuning-Basics.md) | 能比較 E-Rows 與 A-Rows | ／ | |
| [ ] | [RMAN 備份基礎](../11-Backup-Recovery-HA/01-RMAN-Backup.md) | 能做 level 0、level 1 備份並驗證 | ／ | |
| [ ] | [Restore、Recover 與 Flashback](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md) | 能依故障選擇 RMAN 或 Flashback | ／ | |
| [ ] | [一句 SQL 的完整旅程](../04-Oracle-Architecture/04-SQL-Execution-Flow.md) | 能描述 hard parse 與 soft parse | ／ | |
| [ ] | [ASM、OMF 與 FRA](../06-Storage/03-ASM-OMF-FRA.md) | 能說明 FRA 滿了的影響 | ／ | |
| [ ] | [Procedure、Function、Package 與 Trigger](../03-PLSQL/02-Stored-Program-Units.md) | 能說明 package 結構並處理 INVALID | ／ | |
| [ ] | [資料庫物件](../09-Database-Objects/01-Schema-Objects.md) | 能說出哪些物件占空間 | ／ | |
| [ ] | [19c／23ai／26ai 版本差異](../12-Oracle-23ai-26ai/01-Version-Comparison.md) | 能解釋 23.26.x 與 26ai | ／ | |
| [ ] | [DBA 必知的新功能](../12-Oracle-23ai-26ai/02-DBA-New-Features.md) | 能說明三個實用新功能 | ／ | |

## P2：課程中或課後

| 完成 | 章節 | 我能做到 | 測驗答對 | 日期 |
|---|---|---|---|---|
| [ ] | [OPatch、RU 與 datapatch](../10-Administration/02-Patching.md) | 能說明 OPatch 與 datapatch 分工 | ／ | |
| [ ] | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) | 能分辨 Data Guard、RAC、GoldenGate | ／ | |
| [ ] | [AI Vector Search、JSON Duality 與 Property Graph](../12-Oracle-23ai-26ai/03-AI-Vector-JSON-Graph.md) | 能用白話解釋 embedding 與向量搜尋 | ／ | |

## 實作

| 完成 | Lab | 日期 |
|---|---|---|
| [ ] | [Lab 00 建立練習環境](../15-Labs/Lab-00-Environment-Setup.md) | |
| [ ] | [Lab 01 接手陌生的資料庫](../15-Labs/Lab-01-Explore-Architecture.md) | |
| [ ] | [Lab 02 準備空間與帳號](../15-Labs/Lab-02-Storage-and-Users.md) | |
| [ ] | [Lab 03 PDB 的一生](../15-Labs/Lab-03-PDB-Lifecycle.md) | |
| [ ] | [Lab 04 連線故障演練](../15-Labs/Lab-04-Connection-Troubleshooting.md) | |
| [ ] | [Lab 05 備份復原演練](../15-Labs/Lab-05-Backup-Recovery-Drill.md) | |
| [ ] | [Lab 06 上課前總驗收](../15-Labs/Lab-06-Capstone.md) | |

## 測驗

| 完成 | 測驗 | 目標 | 分數 |
|---|---|---|---|
| [ ] | [P0 總測驗](../16-Quizzes/01-P0-Readiness.md) | 24／30 | |
| [ ] | [情境題](../16-Quizzes/02-Scenarios.md) | 9／12 | |
| [ ] | [名詞快問快答](../16-Quizzes/03-Term-Drill.md) | 每題 5 秒內回答 | |

## 上課前行政事項

- [ ] 確認開課日期與繳費期限
- [ ] 取得電子教材與實作環境的登入方式
- [ ] 準備筆記模板 `Day-1.md`

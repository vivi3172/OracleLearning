# Oracle DBA 課前學習知識庫

為恆逸課程「Oracle資料庫23ai/26ai之管理實作」準備的自學教材。適合有 MSSQL 與程式背景、正在建立 Oracle 基礎的 DBA。

## 從這裡開始

1. **[學習計畫](00-Learning-Roadmap/Learning-Plan.md)**：依開課日選 7、14 或 30 天。
2. **[Lab 00：建立練習環境](15-Labs/Lab-00-Environment-Setup.md)**：準備一套可以放心弄壞的資料庫。
3. **[第一章：Linux 檔案系統與權限](01-Linux/01-Filesystem-and-Permissions.md)**：接著照計畫往下讀。

只有一小時？直接讀 [Instance 與 Database](04-Oracle-Architecture/01-Instance-and-Database.md)，它是整門課的地基。

## 全景圖

```mermaid
flowchart LR
    L["Linux"] --> A["核心架構"]
    S["SQL"] --> A
    S --> P["PL/SQL"]
    A --> M["Multitenant"]
    M --> T["儲存"]
    M --> N["網路"]
    T --> E["使用者與安全"]
    E --> D["資料搬移"]
    A --> O["維護、監控與調校"]
    T --> B["備份與復原"]
    O --> V["23ai／26ai"]
```

## 章節

P0 上課前必讀（合計約 24.2 小時）｜P1 建議熟悉｜P2 延伸。

| 主題 | 章節 | 層級 | 時間 | 課程單元 |
|---|---|---|---|---|
| **Linux 基礎** | [Linux 檔案系統、使用者與權限](01-Linux/01-Filesystem-and-Permissions.md) | P0 | 90 分 | 預備知識或延伸 |
|  | [Shell、環境變數與 vi](01-Linux/02-Shell-and-Oracle-Environment.md) | P0 | 75 分 | 2、3 |
|  | [程序、資源、網路與 Log 排查](01-Linux/03-Process-Resource-Network-Logs.md) | P0 | 75 分 | 28、29 |
| **Oracle SQL** | [Oracle SQL 基礎](02-SQL/01-SQL-Fundamentals.md) | P0 | 90 分 | 預備知識或延伸 |
|  | [交易、鎖定與讀取一致性](02-SQL/02-Transactions-Locks-Read-Consistency.md) | P0 | 90 分 | 17 |
|  | [Constraint、Index 與 Execution Plan](02-SQL/03-Constraints-Indexes-Execution-Plans.md) | P1 | 75 分 | 30 |
|  | [Oracle 與 MSSQL 差異比較](02-SQL/04-Oracle-vs-MSSQL.md) | P0 | 45 分 | 1 |
| **PL/SQL** | [PL/SQL 基礎](03-PLSQL/01-PLSQL-Fundamentals.md) | P0 | 90 分 | 預備知識或延伸 |
|  | [Procedure、Function、Package 與 Trigger](03-PLSQL/02-Stored-Program-Units.md) | P1 | 75 分 | 預備知識或延伸 |
| **核心架構** | [Instance、Database、記憶體與背景程序](04-Oracle-Architecture/01-Instance-and-Database.md) | P0 | 90 分 | 1 |
|  | [實體檔案、Redo、Undo、SCN 與 Checkpoint](04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) | P0 | 90 分 | 1、14、17 |
|  | [參數檔、啟動與關閉](04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md) | P0 | 75 分 | 5、6 |
|  | [一句 SQL 的完整旅程](04-Oracle-Architecture/04-SQL-Execution-Flow.md) | P1 | 60 分 | 1、30 |
| **Multitenant** | [Multitenant 架構：CDB 與 PDB](05-Multitenant/01-CDB-PDB-Architecture.md) | P0 | 75 分 | 1、11 |
|  | [PDB 的建立、複製、插拔與管理](05-Multitenant/02-PDB-Management.md) | P0 | 90 分 | 11、12、13 |
| **儲存空間** | [Tablespace、Datafile 與邏輯儲存結構](06-Storage/01-Tablespace-and-Datafile.md) | P0 | 90 分 | 14、15 |
|  | [空間使用、回收與 Undo 管理](06-Storage/02-Space-and-Undo-Management.md) | P1 | 75 分 | 16、17 |
|  | [ASM、OMF 與 FRA](06-Storage/03-ASM-OMF-FRA.md) | P1 | 45 分 | 14、15 |
| **網路與連線** | [Oracle Net 與 Listener](07-Network/01-Oracle-Net-and-Listener.md) | P0 | 90 分 | 7、9 |
|  | [命名方法、Shared Server 與連線排錯](07-Network/02-Naming-SharedServer-Troubleshooting.md) | P0 | 75 分 | 8、10 |
| **使用者與安全** | [使用者、權限與角色](08-Security/01-Users-Privileges-Roles.md) | P0 | 75 分 | 18、19 |
|  | [Profile、資源限制與稽核](08-Security/02-Profiles-and-Auditing.md) | P1 | 75 分 | 20、21 |
| **物件與資料字典** | [資料庫物件](09-Database-Objects/01-Schema-Objects.md) | P1 | 60 分 | 預備知識或延伸 |
|  | [資料字典與動態效能視圖](09-Database-Objects/02-Data-Dictionary.md) | P0 | 60 分 | 2、6 |
| **安裝、維護與監控** | [安裝、DBCA 與手動建庫](10-Administration/01-Install-DBCA-CreateDatabase.md) | P1 | 75 分 | 2、3、4 |
|  | [OPatch、RU 與 datapatch](10-Administration/02-Patching.md) | P2 | 45 分 | 預備知識或延伸 |
|  | [資料載入與傳輸](10-Administration/03-Data-Movement.md) | P0 | 90 分 | 22、23、24、25 |
|  | [自動維護工作與維護窗口](10-Administration/04-Automated-Maintenance.md) | P1 | 45 分 | 26、27 |
|  | [監控、診斷與健康檢查](10-Administration/05-Monitoring-and-Diagnostics.md) | P1 | 75 分 | 28、29 |
|  | [SQL Tuning 與存取路徑](10-Administration/06-SQL-Tuning-Basics.md) | P1 | 60 分 | 30 |
| **備份、復原與高可用** | [RMAN 備份基礎](11-Backup-Recovery-HA/01-RMAN-Backup.md) | P1 | 90 分 | 「學會技能」提及，無獨立單元 |
|  | [Restore、Recover 與 Flashback](11-Backup-Recovery-HA/02-Recovery-and-Flashback.md) | P1 | 75 分 | 「學會技能」提及，無獨立單元 |
|  | [高可用：Data Guard、RAC 與 GoldenGate](11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) | P2 | 60 分 | 不在大綱內 |
| **23ai／26ai** | [19c／23ai／26ai 版本差異](12-Oracle-23ai-26ai/01-Version-Comparison.md) | P1 | 45 分 | 1（課程版本背景） |
|  | [DBA 必知的新功能](12-Oracle-23ai-26ai/02-DBA-New-Features.md) | P1 | 60 分 | 大綱未列為獨立單元 |
|  | [AI Vector Search、JSON Duality 與 Property Graph](12-Oracle-23ai-26ai/03-AI-Vector-JSON-Graph.md) | P2 | 60 分 | 不在大綱內 |


## 工具與參考

| 需要 | 檔案 |
|---|---|
| 課程資訊與對照 | [官方大綱](00-Learning-Roadmap/Course-Outline.md)、[內容對照表](00-Learning-Roadmap/Course-Knowledge-Mapping.md) |
| 追蹤進度 | [學習檢查表](00-Learning-Roadmap/Learning-Checklist.md) |
| 查名詞 | [英文名詞字典](13-Glossary/DBA-Glossary.md)、[縮寫](13-Glossary/Abbreviations.md)、[易混淆概念](13-Glossary/Common-Confusions.md) |
| 查指令 | [Linux](14-Cheat-Sheets/Linux-Commands.md)、[SQL](14-Cheat-Sheets/Oracle-SQL.md)、[DBA 管理](14-Cheat-Sheets/DBA-Administration.md) |
| 比較差異 | [Oracle 與 MSSQL](02-SQL/04-Oracle-vs-MSSQL.md)、[19c／23ai／26ai](12-Oracle-23ai-26ai/01-Version-Comparison.md) |
| 動手做 | [實作練習](15-Labs/README.md) |
| 測驗 | [測驗總覽](16-Quizzes/README.md) |
| 上課 | [課堂筆記](17-Class-Notes/README.md) |
| 出錯了 | [排錯手冊](18-Troubleshooting/README.md) |
| 官方文件 | [參考清單](19-References/Official-Documentation.md) |
| 模板 | [教材](Templates/Chapter-Template.md)、[課堂筆記](Templates/Class-Note-Template.md)、[實作紀錄](Templates/Lab-Record-Template.md)、[異常案例](Templates/Incident-Case-Template.md) |
| 建置狀態 | [PROGRESS.md](PROGRESS.md) |

## 指令安全分類

每段指令上方都有標示：

| 標示 | 意義 | 執行前 |
|---|---|---|
| **唯讀查詢** | 不改變資料或設定 | 仍要確認連到哪個環境；大型查詢會耗資源 |
| **環境異動** | 建立或修改物件、設定、資料 | 確認環境、container，知道如何還原 |
| **高風險操作** | 可能停機、刪除或造成資料遺失 | 有備份、有核准、有回復步驟，先在測試環境演練 |
| **依情境判斷** | 風險取決於對象與參數 | 讀完說明再決定 |

結果標示：

- **實測**：在獨立容器的 Oracle AI Database 26ai Free 23.26.4 實際執行並貼上輸出。你的版本、時間與編號會不同。
- **示意**：依文件撰寫，未執行。

**所有練習只在自己的測試環境進行。** 這個 repository 是公開的，不要放入公司的 IP、主機名稱、帳號、密碼、客戶資料或上課講義。

## 用瀏覽器閱讀

開啟 GitHub Pages 後的網址：<https://vivi3172.github.io/OracleLearning/>。左側有目錄與搜尋，圖表會直接顯示，推送新內容後會自動更新。

## 用 VS Code 閱讀

- `Ctrl+Shift+V` 開啟預覽，`Ctrl+K V` 並排顯示。
- 舊版 VS Code 看不到 Mermaid 圖時，安裝建議清單中的 Markdown Mermaid 擴充套件（開啟資料夾時會自動提示）。GitHub 網頁可直接顯示。
- `Ctrl+Shift+F` 可搜尋整個知識庫。

## 維護

新增或修改內容前先讀 [CLAUDE.md](CLAUDE.md)，完成後執行：

```bash
python3 tools/check_kb.py
```

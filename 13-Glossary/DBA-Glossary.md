# DBA 英文專有名詞字典

聽到或看到不懂的詞時查這裡，再點連結讀完整說明。縮寫請看[縮寫速查表](Abbreviations.md)，相似概念請看[易混淆概念](Common-Confusions.md)。

VS Code 可用 `Ctrl+F` 搜尋英文或中文。課堂遇到新詞，請加到對應分類。

**分類**：[架構與記憶體](#架構與記憶體)｜[檔案、Redo、Undo](#檔案redoundo)｜[啟動、關閉與復原](#啟動關閉與復原)｜[Multitenant](#multitenant)｜[儲存](#儲存)｜[網路](#網路)｜[安全](#安全)｜[SQL、交易與效能](#sql交易與效能)｜[PL/SQL 與物件](#plsql-與物件)｜[安裝、維護與資料搬移](#安裝維護與資料搬移)｜[備份與高可用](#備份與高可用)｜[23ai／26ai](#23ai26ai)

## 架構與記憶體

| 英文 | 中文 | 白話解釋 | 教材 |
|---|---|---|---|
| Instance | 執行個體 | 記憶體加背景程序，負責操作資料庫檔案 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| Database | 資料庫 | 磁碟上的檔案集合：datafile、control file、redo log | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| SGA | 系統全域區 | 所有程序共用的記憶體 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| PGA | 程序全域區 | 單一程序私有的記憶體，用於排序與 hash | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| Buffer Cache | 緩衝區快取 | 存放從 datafile 讀進來的 block | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| Shared Pool | 共用池 | 存放解析過的 SQL 與資料字典快取 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| Library Cache | 程式庫快取 | Shared Pool 中存放 SQL 與執行計畫的部分 | [一句 SQL 的完整旅程](../04-Oracle-Architecture/04-SQL-Execution-Flow.md) |
| Data Dictionary Cache | 字典快取 | 快取物件定義與權限 | [一句 SQL 的完整旅程](../04-Oracle-Architecture/04-SQL-Execution-Flow.md) |
| Redo Log Buffer | 重做日誌緩衝區 | 暫存 redo，等待 LGWR 寫入 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| Large Pool | 大型池 | RMAN、shared server 等使用的大塊記憶體 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| Dirty Buffer | 髒緩衝區 | 已修改但還沒寫回 datafile 的 block | [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) |
| Server Process | 伺服器程序 | 代替用戶端執行 SQL 的程序 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| Background Process | 背景程序 | instance 啟動時產生、各有專責的程序 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| DBWn | 資料寫入程序 | 把 dirty buffer 寫到 datafile | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| LGWR | 日誌寫入程序 | 把 redo 寫到 online redo log；COMMIT 要等它 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| CKPT | 檢查點程序 | 更新檔頭與 control file 的檢查點資訊 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| SMON | 系統監控程序 | Instance recovery 與清理 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| PMON | 程序監控程序 | 清理異常結束的程序 | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| ARCn | 歸檔程序 | 把寫滿的 redo log 複製成 archived log | [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md) |
| LREG | 監聽註冊程序 | 向 listener 登記服務 | [Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md) |
| MMON | 管理監控程序 | 產生 AWR 快照與警示 | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md) |

## 檔案、Redo、Undo

| 英文 | 中文 | 白話解釋 | 教材 |
|---|---|---|---|
| Datafile | 資料檔 | 存放表格與索引資料 | [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) |
| Tempfile | 暫存檔 | 存放排序等暫時資料，不需備份 | [Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md) |
| Control File | 控制檔 | 記錄資料庫結構與檢查點，遺失就無法 MOUNT | [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) |
| Online Redo Log | 線上重做日誌 | 循環使用的變更紀錄 | [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) |
| Archived Redo Log | 歸檔重做日誌 | 寫滿的 redo log 副本，復原必需 | [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) |
| Redo | 重做 | 記錄「改了什麼」，用來重做 | [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) |
| Undo | 還原 | 記錄「改之前是什麼」，用來 rollback 與一致性讀取 | [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) |
| SCN | 系統變更號碼 | Oracle 內部的邏輯時鐘 | [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) |
| Checkpoint | 檢查點 | 把記憶體變更寫到檔案，縮短復原時間 | [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) |
| Log Switch | 日誌切換 | 目前 redo log 寫滿，換下一組 | [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) |
| ARCHIVELOG | 歸檔模式 | 保存所有 redo，可線上備份與完整復原 | [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) |
| Password File | 密碼檔 | 遠端 SYSDBA 驗證用 | [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) |
| PFILE | 文字參數檔 | 可用編輯器修改，重啟才生效 | [參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md) |
| SPFILE | 伺服器參數檔 | 二進位，由 ALTER SYSTEM 修改 | [參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md) |

## 啟動、關閉與復原

| 英文 | 中文 | 白話解釋 | 教材 |
|---|---|---|---|
| NOMOUNT | — | 只有 instance，尚未開啟任何資料庫檔案 | [參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md) |
| MOUNT | 掛載 | 已讀取 control file | [參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md) |
| OPEN | 開啟 | Datafile 與 redo log 都已開啟，可使用 | [參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md) |
| Shutdown Immediate | 立即關閉 | 回復未完成交易後正常關閉，最常用 | [參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md) |
| Shutdown Abort | 強制關閉 | 等同斷電，下次啟動要做 instance recovery | [參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md) |
| Instance Recovery | 執行個體復原 | 異常關閉後自動進行 | [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md) |
| Media Recovery | 媒體復原 | 檔案遺失或損壞後，由 DBA 執行 | [Restore、Recover 與 Flashback](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md) |
| Restore | 還原 | 從備份取回檔案 | [Restore、Recover 與 Flashback](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md) |
| Recover | 復原 | 套用 redo 前滾 | [Restore、Recover 與 Flashback](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md) |
| Complete Recovery | 完整復原 | 恢復到最後一筆已提交交易 | [Restore、Recover 與 Flashback](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md) |
| Incomplete Recovery | 不完整復原 | 恢復到過去某時間，也稱 point-in-time recovery | [Restore、Recover 與 Flashback](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md) |
| RESETLOGS | 重設日誌 | 不完整復原後開啟資料庫的方式 | [Restore、Recover 與 Flashback](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md) |
| Incarnation | 化身 | RESETLOGS 後產生的新資料庫版本 | [Restore、Recover 與 Flashback](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md) |
| Flashback | 閃回 | 不用還原備份就能回到過去的功能群 | [Restore、Recover 與 Flashback](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md) |
| Restore Point | 還原點 | 為某個 SCN 命名 | [Restore、Recover 與 Flashback](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md) |

## Multitenant

| 英文 | 中文 | 白話解釋 | 教材 |
|---|---|---|---|
| CDB | 容器資料庫 | 包含 root、seed 與多個 PDB | [Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md) |
| PDB | 可插拔資料庫 | 對應用程式而言就是一個獨立資料庫 | [Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md) |
| CDB$ROOT | 根容器 | 存放 Oracle 中繼資料與 common user | [Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md) |
| PDB$SEED | 種子容器 | 建立新 PDB 的唯讀範本 | [Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md) |
| Container ID | 容器編號 | 0 整個 CDB、1 root、2 seed、3 起為 PDB | [Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md) |
| Common User | 共用使用者 | 在所有 container 都存在，名稱以 C## 開頭 | [Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md) |
| Local User | 本地使用者 | 只存在於某個 PDB | [Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md) |
| Local Undo | 本地還原 | 每個 PDB 有自己的 undo tablespace | [Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md) |
| Clone | 複製 | 由既有 PDB 建立新 PDB | [PDB 的建立、複製、插拔與管理](../05-Multitenant/02-PDB-Management.md) |
| Unplug / Plug | 拔出／插入 | 把 PDB 搬到另一個 CDB | [PDB 的建立、複製、插拔與管理](../05-Multitenant/02-PDB-Management.md) |
| Save State | 儲存狀態 | 讓 PDB 在 CDB 重啟後自動開啟 | [PDB 的建立、複製、插拔與管理](../05-Multitenant/02-PDB-Management.md) |

## 儲存

| 英文 | 中文 | 白話解釋 | 教材 |
|---|---|---|---|
| Tablespace | 表格空間 | 邏輯容器，由一或多個 datafile 組成 | [Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md) |
| Segment | 區段 | 一個物件占用的所有空間 | [Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md) |
| Extent | 範圍 | 連續的 block，空間配置單位 | [Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md) |
| Data Block | 資料區塊 | 最小 I/O 單位，常見為 8 KB | [Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md) |
| Bigfile Tablespace | 大檔表格空間 | 只有一個 datafile，可非常大 | [Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md) |
| SYSTEM / SYSAUX | 系統表格空間 | 資料字典／輔助元件如 AWR | [Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md) |
| Autoextend | 自動擴充 | Datafile 空間不足時自動變大 | [Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md) |
| Quota | 配額 | 使用者在某 tablespace 可用的空間 | [Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md) |
| High Water Mark | 高水位線 | 曾使用過的最高 block，全表掃描讀到這裡 | [空間使用、回收與 Undo 管理](../06-Storage/02-Space-and-Undo-Management.md) |
| Shrink | 收縮 | 壓縮資料並降低高水位線 | [空間使用、回收與 Undo 管理](../06-Storage/02-Space-and-Undo-Management.md) |
| Undo Retention | 還原保留時間 | 盡量保留已提交 undo 的秒數 | [空間使用、回收與 Undo 管理](../06-Storage/02-Space-and-Undo-Management.md) |
| ORA-01555 | 快照過舊 | 查詢所需的 undo 已被覆蓋 | [空間使用、回收與 Undo 管理](../06-Storage/02-Space-and-Undo-Management.md) |
| OMF | Oracle 管理檔案 | 由 Oracle 自動命名與放置檔案 | [ASM、OMF 與 FRA](../06-Storage/03-ASM-OMF-FRA.md) |
| FRA | 快速復原區 | 集中放備份、archived log 的位置 | [ASM、OMF 與 FRA](../06-Storage/03-ASM-OMF-FRA.md) |
| ASM | 自動儲存管理 | Oracle 專用的磁碟管理與檔案系統 | [ASM、OMF 與 FRA](../06-Storage/03-ASM-OMF-FRA.md) |
| Disk Group | 磁碟群組 | ASM 的儲存單位 | [ASM、OMF 與 FRA](../06-Storage/03-ASM-OMF-FRA.md) |

## 網路

| 英文 | 中文 | 白話解釋 | 教材 |
|---|---|---|---|
| Listener | 監聽器 | 在 port 等待連線並轉接給 server process | [Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md) |
| Service Name | 服務名稱 | 資料庫對外提供的服務，遠端連線使用 | [Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md) |
| SID | 系統識別碼 | Instance 的名稱 | [Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md) |
| TNS Alias | 連線別名 | 用戶端 tnsnames.ora 裡的簡稱 | [Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md) |
| Dynamic Registration | 動態註冊 | LREG 自動登記服務 | [Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md) |
| Static Registration | 靜態註冊 | 寫在 listener.ora | [Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md) |
| Easy Connect | 簡易連線 | host:port/service，不需設定檔 | [命名方法、Shared Server 與連線排錯](../07-Network/02-Naming-SharedServer-Troubleshooting.md) |
| Dedicated Server | 專用伺服器 | 一條連線一個程序 | [命名方法、Shared Server 與連線排錯](../07-Network/02-Naming-SharedServer-Troubleshooting.md) |
| Shared Server | 共用伺服器 | 多條連線共用少數程序 | [命名方法、Shared Server 與連線排錯](../07-Network/02-Naming-SharedServer-Troubleshooting.md) |
| Dispatcher | 分派程序 | Shared server 架構中接收請求 | [命名方法、Shared Server 與連線排錯](../07-Network/02-Naming-SharedServer-Troubleshooting.md) |

## 安全

| 英文 | 中文 | 白話解釋 | 教材 |
|---|---|---|---|
| Schema | 綱要 | 某個使用者擁有的所有物件 | [使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md) |
| SYSDBA | — | 最高管理權限，可啟停資料庫 | [使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md) |
| System Privilege | 系統權限 | 執行某類動作 | [使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md) |
| Object Privilege | 物件權限 | 對特定物件的動作 | [使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md) |
| Schema Privilege | 綱要權限 | 對整個 schema 授權，23ai 起 | [使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md) |
| Role | 角色 | 一組權限的集合 | [使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md) |
| Least Privilege | 最小權限 | 只給必要的權限 | [使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md) |
| Profile | 設定檔 | 密碼政策與資源限制 | [Profile、資源限制與稽核](../08-Security/02-Profiles-and-Auditing.md) |
| Unified Auditing | 統一稽核 | 集中式稽核，23ai 起唯一支援 | [Profile、資源限制與稽核](../08-Security/02-Profiles-and-Auditing.md) |
| Audit Policy | 稽核政策 | 定義要記錄的動作 | [Profile、資源限制與稽核](../08-Security/02-Profiles-and-Auditing.md) |
| SQL Firewall | SQL 防火牆 | 只允許已知的 SQL 執行，23ai 起 | [DBA 必知的新功能](../12-Oracle-23ai-26ai/02-DBA-New-Features.md) |

## SQL、交易與效能

| 英文 | 中文 | 白話解釋 | 教材 |
|---|---|---|---|
| DDL / DML / DCL / TCL | — | 定義、異動、授權、交易控制四類敘述 | [Oracle SQL 基礎](../02-SQL/01-SQL-Fundamentals.md) |
| Implicit Commit | 隱含提交 | DDL 前後自動 COMMIT | [交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md) |
| Savepoint | 儲存點 | 交易中可回復的中途點 | [交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md) |
| Read Consistency | 讀取一致性 | 查詢看到的是同一時間點的資料 | [交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md) |
| Row Lock | 列鎖 | 修改中的列被鎖定 | [交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md) |
| Blocking | 阻擋 | 一個 session 等待另一個釋放鎖 | [交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md) |
| Deadlock | 死結 | 兩個 session 互相等待 | [交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md) |
| Primary Key / Foreign Key | 主鍵／外鍵 | 識別唯一列／參照父表 | [Constraint、Index 與 Execution Plan](../02-SQL/03-Constraints-Indexes-Execution-Plans.md) |
| B-tree Index | B 樹索引 | 最常見的索引 | [Constraint、Index 與 Execution Plan](../02-SQL/03-Constraints-Indexes-Execution-Plans.md) |
| Execution Plan | 執行計畫 | Oracle 取得資料的步驟 | [Constraint、Index 與 Execution Plan](../02-SQL/03-Constraints-Indexes-Execution-Plans.md) |
| Cardinality | 基數 | 某步驟的列數估計 | [SQL Tuning 與存取路徑](../10-Administration/06-SQL-Tuning-Basics.md) |
| Optimizer | 最佳化器 | 選擇執行計畫的元件 | [一句 SQL 的完整旅程](../04-Oracle-Architecture/04-SQL-Execution-Flow.md) |
| Hard Parse / Soft Parse | 硬／軟解析 | 重新產生計畫／重用既有計畫 | [一句 SQL 的完整旅程](../04-Oracle-Architecture/04-SQL-Execution-Flow.md) |
| Bind Variable | 繫結變數 | 讓 SQL 可以共用的參數 | [一句 SQL 的完整旅程](../04-Oracle-Architecture/04-SQL-Execution-Flow.md) |
| Buffer Gets | 邏輯讀 | 讀取記憶體 block 的次數，衡量 SQL 工作量 | [SQL Tuning 與存取路徑](../10-Administration/06-SQL-Tuning-Basics.md) |
| Wait Event | 等待事件 | Session 正在等什麼 | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md) |
| DB Time | — | Session 用在資料庫工作的總時間 | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md) |
| AWR | 自動工作負載儲存庫 | 定期效能快照，EE 需 Diagnostics Pack | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md) |
| ASH | 活動 session 歷史 | 每秒取樣，EE 需 Diagnostics Pack | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md) |
| ADDM | 自動診斷監控 | 分析 AWR 並提出建議 | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md) |
| Optimizer Statistics | 最佳化統計 | 列數、分布等資訊，供估算 | [自動維護工作與維護窗口](../10-Administration/04-Automated-Maintenance.md) |
| Histogram | 直方圖 | 記錄欄位值分布 | [SQL Tuning 與存取路徑](../10-Administration/06-SQL-Tuning-Basics.md) |

## PL/SQL 與物件

| 英文 | 中文 | 白話解釋 | 教材 |
|---|---|---|---|
| Anonymous Block | 匿名區塊 | 沒有名稱、不儲存的 PL/SQL | [PL/SQL 基礎](../03-PLSQL/01-PLSQL-Fundamentals.md) |
| Cursor | 游標 | 逐列處理查詢結果的控制結構 | [PL/SQL 基礎](../03-PLSQL/01-PLSQL-Fundamentals.md) |
| Exception | 例外 | 執行錯誤與處理機制 | [PL/SQL 基礎](../03-PLSQL/01-PLSQL-Fundamentals.md) |
| Bulk Collect / FORALL | 批次處理 | 減少 SQL 與 PL/SQL 引擎切換 | [PL/SQL 基礎](../03-PLSQL/01-PLSQL-Fundamentals.md) |
| Procedure / Function | 程序／函數 | 儲存程式；函數有回傳值 | [Procedure、Function、Package 與 Trigger](../03-PLSQL/02-Stored-Program-Units.md) |
| Package | 套件 | 規格與本體分開的程式集合 | [Procedure、Function、Package 與 Trigger](../03-PLSQL/02-Stored-Program-Units.md) |
| Trigger | 觸發器 | 事件發生時自動執行 | [Procedure、Function、Package 與 Trigger](../03-PLSQL/02-Stored-Program-Units.md) |
| INVALID | 失效 | 相依物件變更後需重新編譯 | [Procedure、Function、Package 與 Trigger](../03-PLSQL/02-Stored-Program-Units.md) |
| Dynamic SQL | 動態 SQL | 執行時才組成的 SQL | [PL/SQL 基礎](../03-PLSQL/01-PLSQL-Fundamentals.md) |
| View | 視圖 | 儲存的查詢，不存資料 | [資料庫物件](../09-Database-Objects/01-Schema-Objects.md) |
| Materialized View | 實體化視圖 | 存下結果，需要更新 | [資料庫物件](../09-Database-Objects/01-Schema-Objects.md) |
| Sequence | 序列 | 產生唯一但不保證連續的號碼 | [資料庫物件](../09-Database-Objects/01-Schema-Objects.md) |
| Synonym | 同義詞 | 物件別名，不含權限 | [資料庫物件](../09-Database-Objects/01-Schema-Objects.md) |
| Database Link | 資料庫連結 | 存取另一個資料庫 | [資料庫物件](../09-Database-Objects/01-Schema-Objects.md) |
| Recycle Bin | 資源回收筒 | DROP TABLE 後的暫存處 | [資料庫物件](../09-Database-Objects/01-Schema-Objects.md) |
| Data Dictionary | 資料字典 | 描述資料庫本身的表與 view | [資料字典與動態效能視圖](../09-Database-Objects/02-Data-Dictionary.md) |
| Dynamic Performance View | 動態效能視圖 | V$ 開頭，反映即時狀態 | [資料字典與動態效能視圖](../09-Database-Objects/02-Data-Dictionary.md) |

## 安裝、維護與資料搬移

| 英文 | 中文 | 白話解釋 | 教材 |
|---|---|---|---|
| Oracle Base / Oracle Home | — | Oracle 檔案根目錄／軟體安裝目錄 | [Shell、環境變數與 vi](../01-Linux/02-Shell-and-Oracle-Environment.md) |
| Oracle Inventory | 安裝清冊 | 記錄本機的 Oracle Home | [安裝、DBCA 與手動建庫](../10-Administration/01-Install-DBCA-CreateDatabase.md) |
| DBCA | 資料庫設定助理 | 建立與刪除資料庫的工具 | [安裝、DBCA 與手動建庫](../10-Administration/01-Install-DBCA-CreateDatabase.md) |
| NETCA | 網路設定助理 | 設定 listener | [安裝、DBCA 與手動建庫](../10-Administration/01-Install-DBCA-CreateDatabase.md) |
| Response File | 回應檔 | 靜默安裝的答案檔 | [安裝、DBCA 與手動建庫](../10-Administration/01-Install-DBCA-CreateDatabase.md) |
| Release Update | 版本更新（RU） | 每季累積更新 | [OPatch、RU 與 datapatch](../10-Administration/02-Patching.md) |
| OPatch | — | 更新 Oracle Home 檔案 | [OPatch、RU 與 datapatch](../10-Administration/02-Patching.md) |
| datapatch | — | 更新資料庫內的 SQL 部分 | [OPatch、RU 與 datapatch](../10-Administration/02-Patching.md) |
| Alert Log | 警示日誌 | 資料庫大事記，出事先看它 | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md) |
| Trace File | 追蹤檔 | 單一程序的診斷細節 | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md) |
| ADR | 自動診斷儲存庫 | 診斷檔案的統一目錄 | [監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md) |
| Maintenance Window | 維護窗口 | 自動維護工作的執行時段 | [自動維護工作與維護窗口](../10-Administration/04-Automated-Maintenance.md) |
| Directory Object | 目錄物件 | 資料庫內指向 OS 目錄的別名 | [資料載入與傳輸](../10-Administration/03-Data-Movement.md) |
| SQL\*Loader | — | 文字檔載入工具 | [資料載入與傳輸](../10-Administration/03-Data-Movement.md) |
| External Table | 外部表 | 把檔案當表格查詢 | [資料載入與傳輸](../10-Administration/03-Data-Movement.md) |
| Data Pump | 資料幫浦 | expdp、impdp 邏輯匯出匯入 | [資料載入與傳輸](../10-Administration/03-Data-Movement.md) |
| Transportable Tablespace | 可傳輸表格空間 | 複製 datafile 搬移資料 | [資料載入與傳輸](../10-Administration/03-Data-Movement.md) |

## 備份與高可用

| 英文 | 中文 | 白話解釋 | 教材 |
|---|---|---|---|
| RMAN | 復原管理員 | Oracle 內建備份工具 | [RMAN 備份基礎](../11-Backup-Recovery-HA/01-RMAN-Backup.md) |
| Backup Set / Image Copy | 備份集／映像複本 | RMAN 專用格式／完整檔案複本 | [RMAN 備份基礎](../11-Backup-Recovery-HA/01-RMAN-Backup.md) |
| Incremental Level 0 / 1 | 增量第 0／1 級 | 基準備份／只含變更 | [RMAN 備份基礎](../11-Backup-Recovery-HA/01-RMAN-Backup.md) |
| Retention Policy | 保留政策 | 備份保留多久 | [RMAN 備份基礎](../11-Backup-Recovery-HA/01-RMAN-Backup.md) |
| Obsolete / Expired | 過時／遺失 | 超過政策／檔案不見 | [RMAN 備份基礎](../11-Backup-Recovery-HA/01-RMAN-Backup.md) |
| RPO / RTO | 復原點／復原時間目標 | 可遺失多少資料／可停機多久 | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) |
| Primary / Standby | 主要／備用資料庫 | 對外服務／同步備援 | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) |
| Redo Transport / Redo Apply | 重做傳輸／套用 | 送 redo／套 redo | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) |
| Switchover / Failover | 計畫切換／故障切換 | 雙方正常時互換／故障時接手 | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) |
| RAC | 真正應用叢集 | 多個 instance 共用一份資料庫 | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) |
| GoldenGate | — | 邏輯複製產品 | [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) |

## 23ai／26ai

| 英文 | 中文 | 白話解釋 | 教材 |
|---|---|---|---|
| VECTOR | 向量型別 | 儲存 embedding，23ai 起 | [AI Vector Search、JSON Duality 與 Property Graph](../12-Oracle-23ai-26ai/03-AI-Vector-JSON-Graph.md) |
| Embedding | 嵌入 | 代表語意的一串數字 | [AI Vector Search、JSON Duality 與 Property Graph](../12-Oracle-23ai-26ai/03-AI-Vector-JSON-Graph.md) |
| Vector Index | 向量索引 | HNSW 在記憶體、IVF 在磁碟 | [AI Vector Search、JSON Duality 與 Property Graph](../12-Oracle-23ai-26ai/03-AI-Vector-JSON-Graph.md) |
| RAG | 檢索增強生成 | 先搜尋資料再交給模型回答 | [AI Vector Search、JSON Duality 與 Property Graph](../12-Oracle-23ai-26ai/03-AI-Vector-JSON-Graph.md) |
| JSON Relational Duality | JSON 關聯雙重性 | 同一份資料以表格與 JSON 存取 | [AI Vector Search、JSON Duality 與 Property Graph](../12-Oracle-23ai-26ai/03-AI-Vector-JSON-Graph.md) |
| Property Graph | 屬性圖 | 用點與邊查詢關係 | [AI Vector Search、JSON Duality 與 Property Graph](../12-Oracle-23ai-26ai/03-AI-Vector-JSON-Graph.md) |
| Lock-Free Reservation | 無鎖預留 | 數值加減不互相阻擋 | [DBA 必知的新功能](../12-Oracle-23ai-26ai/02-DBA-New-Features.md) |
| COMPATIBLE | 相容性參數 | 控制新功能，提高後不能降回 | [19c／23ai／26ai 版本差異](../12-Oracle-23ai-26ai/01-Version-Comparison.md) |
| Edition / Option / Pack | 版本／選項／套件 | 授權的三個層次 | [19c／23ai／26ai 版本差異](../12-Oracle-23ai-26ai/01-Version-Comparison.md) |

# 易混淆概念比較

每組包含比較表、一句話記法與情境。讀完後試著不看表，用自己的話說一次。

## Instance 與 Database

| | Instance | Database |
|---|---|---|
| 是什麼 | 記憶體（SGA）加背景程序 | 磁碟上的檔案 |
| 關機後 | 消失 | 還在 |
| 查詢 | `V$INSTANCE` | `V$DATABASE` |
| 名稱參數 | `INSTANCE_NAME`、SID | `DB_NAME` |

**記法**：instance 是工人，database 是倉庫。**情境**：RAC 有兩個 instance、一個 database。MSSQL 的 instance 包含許多 database，概念不同。詳見 [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md)。

## SID、Service Name 與 TNS Alias

| | SID | Service Name | TNS Alias |
|---|---|---|---|
| 代表 | Instance | 對外服務 | 用戶端簡稱 |
| 誰定義 | 伺服器環境 | 資料庫 | 使用者自己的檔案 |
| 能連 PDB | 不能 | 可以 | 取決於內容 |

**情境**：同一個資料庫，你叫它 `PROD`，同事叫它 `ERP`，都能連，因為 alias 只是各自的通訊錄名稱。詳見 [Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md)。

## User 與 Schema

| | User | Schema |
|---|---|---|
| 是什麼 | 登入身分 | 該 user 擁有的物件集合 |
| 建立方式 | `CREATE USER` | 隨 user 自動產生 |
| MSSQL | Login 與 user 分開 | 可獨立建立 |

**注意**：`CREATE SCHEMA` 敘述存在，但它是在一個交易中建立多個物件，不會產生新 schema。詳見 [使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md)。

## Tablespace 與 Datafile

| | Tablespace | Datafile |
|---|---|---|
| 層次 | 邏輯 | 實體 |
| 誰看得到 | 只有 Oracle | OS 也看得到 |
| 關係 | 一個 tablespace 有一或多個 datafile | 一個 datafile 只屬於一個 tablespace |

**情境**：磁碟滿了要處理 datafile；`CREATE TABLE` 指定的是 tablespace。詳見 [Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md)。

## Undo 與 Redo

| | Undo | Redo |
|---|---|---|
| 記錄 | 改之前的值 | 做了什麼變更 |
| 用途 | Rollback、一致性讀取、Flashback Query | 當機與媒體復原、Data Guard |
| 位置 | Undo tablespace | Online redo log、archived log |
| 方向 | 往回 | 往前 |
| 滿了會怎樣 | ORA-01555、ORA-30036 | 等待 log switch，或歸檔失敗而停住 |

**記法**：undo 是橡皮擦，redo 是錄影帶。**重點**：undo 的變更本身也會產生 redo。詳見 [實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md)。

## SGA 與 PGA

| | SGA | PGA |
|---|---|---|
| 共用 | 所有程序 | 單一程序私有 |
| 內容 | Buffer Cache、Shared Pool、Redo Log Buffer | 排序、hash join、session 變數 |
| 參數 | `SGA_TARGET` | `PGA_AGGREGATE_TARGET`、`PGA_AGGREGATE_LIMIT` |

**情境**：大量排序寫到 TEMP，看 PGA；重複讀磁碟，看 Buffer Cache。詳見 [Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md)。

## Restore 與 Recover

| | Restore | Recover |
|---|---|---|
| 動作 | 複製備份檔回來 | 套用 redo |
| 結果 | 舊資料 | 更新到目標時間 |

**順序**：一定先 restore，再 recover。詳見 [Restore、Recover 與 Flashback](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md)。

## Instance Recovery 與 Media Recovery

| | Instance Recovery | Media Recovery |
|---|---|---|
| 原因 | 當機、`SHUTDOWN ABORT` | 檔案遺失或損壞 |
| 誰啟動 | Oracle 自動 | DBA |
| 使用 | Online redo log | 備份、archived 與 online redo log |

詳見 [Restore、Recover 與 Flashback](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md)。

## PFILE 與 SPFILE

| | PFILE | SPFILE |
|---|---|---|
| 格式 | 文字 | 二進位，**不可用編輯器修改** |
| 修改 | 編輯器，重啟生效 | `ALTER SYSTEM SET ... SCOPE=` |
| 檔名 | `init<SID>.ora` | `spfile<SID>.ora` |
| 用途 | 救援、複製設定 | 日常使用 |

詳見 [參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md)。

## NOMOUNT、MOUNT 與 OPEN

| | NOMOUNT | MOUNT | OPEN |
|---|---|---|---|
| 讀取的檔案 | 參數檔 | ＋ control file | ＋ datafile、redo log |
| 可做的事 | 建立資料庫、重建或還原 control file | 切換 ARCHIVELOG、還原整個資料庫 | 正常使用 |
| 卡在這裡代表 | Control file 有問題 | Datafile 或 redo log 有問題 | — |

詳見 [參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md)。

## Data Guard、RAC 與 GoldenGate

| | Data Guard | RAC | GoldenGate |
|---|---|---|---|
| 防什麼 | 機房、儲存故障 | 主機故障 | 遷移與異質整合 |
| 資料份數 | 多份 | 一份 | 多份 |
| 同步內容 | Redo | 不需同步 | 邏輯交易 |

**記法**：RAC 是一間倉庫多位工人，Data Guard 是另一座城市的複製倉庫，GoldenGate 是把指定貨物轉送到任何倉庫。詳見 [高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md)。

## Switchover 與 Failover

| | Switchover | Failover |
|---|---|---|
| 時機 | 計畫性維護 | Primary 失效 |
| 資料遺失 | 無 | 可能有 |
| 原 primary | 變成 standby | 需重建或 reinstate |

## CDB、PDB 與 MSSQL Database

| | CDB | PDB | MSSQL Database |
|---|---|---|---|
| 角色 | 整體容器 | 應用程式資料庫 | 應用程式資料庫 |
| 有自己的 redo log | 有 | 沒有（共用 CDB） | 有自己的 transaction log |
| 有自己的使用者 | Common user | Local user | Database user |

**注意**：PDB 與 MSSQL database 相似，但備份 log 的方式不同。詳見 [Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md)。

## DELETE、TRUNCATE 與 DROP

| | DELETE | TRUNCATE | DROP |
|---|---|---|---|
| 類型 | DML | DDL | DDL |
| 可 ROLLBACK | 可以 | **不行** | 不行，但可能從 recycle bin 救回 |
| 降低高水位線 | 不會 | 會 | — |
| MSSQL 差異 | 相同 | MSSQL 在交易中可 rollback | MSSQL 在交易中可 rollback |

詳見 [交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md)。

## 其他常被問到的組合

| A | B | 差別 |
|---|---|---|
| Archived log | Online redo log | 歷史副本／正在循環使用的檔案 |
| Full backup | Level 0 | 內容相同，但只有 level 0 能當增量基準 |
| Obsolete | Expired | 超過保留政策／檔案找不到 |
| Obsolete（備份） | Deprecated（功能） | 備份過時／功能已棄用 |
| OPatch | datapatch | 改檔案／改資料字典 |
| View | Materialized view | 查詢定義／實際資料 |
| Sequence | Identity | 獨立物件／綁定欄位 |
| `USER_` | `DBA_` | 自己的／全部的 |
| `V$` | `GV$` | 目前 instance／RAC 全部 instance |
| SYSDBA | DBA role | 可啟停、由外部驗證／資料庫內的權限集合 |
| Profile | Resource Manager | 單一 session 硬限制／群組間分配 |
| Linux profile | Oracle profile | Shell 設定檔／密碼與資源政策 |
| Control file（資料庫） | Control file（SQL\*Loader） | 資料庫結構紀錄／載入規則 |
| Data Pump | RMAN | 邏輯匯出／實體備份 |
| 23ai | 26ai | 同一產品線，26ai 為 23.26.0 起的名稱 |

MSSQL 的完整對照請看 [Oracle 與 MSSQL 差異比較](../02-SQL/04-Oracle-vs-MSSQL.md)。

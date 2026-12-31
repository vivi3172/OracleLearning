# 19c／23ai／26ai 版本差異

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P1** | 45 分鐘 | 1（課程版本背景） | 不需要 |

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 解釋 23ai 與 26ai 的關係，看懂 `23.26.x` 版本號。
- 查證某個功能從哪個版本開始、需要哪個 Edition。
- 分辨本課程會教的內容，與只需要知道名稱的內容。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| Long Term Release | 長期支援版 | 支援期較長，如 19c、23ai／26ai |
| Innovation Release | 創新版 | 支援期短，如 21c |
| Offering / Edition | 產品方案 | Free、SE2、EE、Exadata、雲端方案 |
| Option | 選項 | 在 EE 上另外付費的功能，如 Partitioning |
| Management Pack | 管理套件 | 如 Diagnostics Pack、Tuning Pack |
| `COMPATIBLE` | 相容性參數 | 決定可使用的新功能與檔案格式，**提高後不能降回** |
| Deprecated | 已棄用 | 還能用，但不建議，未來會移除 |
| Desupported | 停止支援 | 不再支援，可能已移除 |

## 3. 基本觀念

### 26ai 不是另一個全新的大版本

Oracle 在 2025 年 10 月的 23.26.0 更新中，把 Oracle Database 23ai 改名為 **Oracle AI Database 26ai**。官方說明：從 23ai 套用 RU 即可，不需要資料庫升級，也不需要應用程式重新認證。

所以 `V$INSTANCE` 的主版本仍是 **23**。官方文件網址中的 `/23/` 現在也會轉到 `/26/`。

| 名稱 | 版本號範例 | 說明 |
|---|---|---|
| Oracle Database 19c | 19.x | 長期支援版，目前正式環境很常見 |
| Oracle Database 21c | 21.x | 創新版 |
| Oracle Database 23ai | 23.4～23.9 等 | 第二碼是 RU 編號 |
| Oracle AI Database 26ai | 23.26.0 起 | 第二碼是年度，第三碼是該年度第幾次更新 |

因此說「26ai 新增」時，精確的說法是「**在 23.26.x 的某個 RU 新增**」。

### 本機部署

26ai Enterprise Edition 的 Linux x86-64 本機版於 2026 年 1 月以 23.26.1 推出。Free 版、雲端與 Exadata 較早可用。支援期限請查 My Oracle Support Doc ID 742060.1（**待確認**：需登入，本教材未查證確切日期）。

## 4. 運作原理：重要差異

### 架構與管理

| 項目 | 19c | 23ai／26ai |
|---|---|---|
| Non-CDB | 可用但已 deprecated | **停止支援**，一定是 CDB |
| 不需 Multitenant 授權的 PDB 數 | 3 個使用者建立的 PDB | 3 個 |
| 升級工具 | AutoUpgrade、DBUA、手動 | **AutoUpgrade 或 Replay Upgrade**，DBUA 與手動升級停止支援 |
| 稽核 | 傳統與 unified 並存 | 只有 unified auditing |
| 角色授權 | System、object privilege | 新增 schema privilege、`DB_DEVELOPER_ROLE` |
| 使用者建立的預設 tablespace 類型 | Smallfile | Bigfile |
| 背景程序的 OS 名稱（本機實測） | `ora_pmon_SID` | `db_pmon_SID` |
| 錯誤訊息 | 較簡短 | 常含物件名稱與說明連結 |
| 32 位元 client | 有 | 停止支援 |

### SQL

| 功能 | 19c | 起始版本 |
|---|---|---|
| `SELECT` 不寫 `FROM dual` | 不可 | 23ai |
| `BOOLEAN` 欄位型別 | 只有 PL/SQL | 23ai |
| `IF [NOT] EXISTS` | 不可 | 23ai |
| 多列 `VALUES` | 不可 | 23ai |
| `UPDATE ... FROM` 直接 join | 不可 | 23ai |
| `GROUP BY` 欄位別名 | 不可 | 23ai |
| `GROUP BY ALL`、非位置式 INSERT | 不可 | 23.9 |
| `QUALIFY` | 不可 | 23.26.0 |
| `DATEDIFF`、Assertions | 不可 | 23.26.1 |
| `DATEADD` | 不可 | 23.26.3 |

### AI 與資料模型

| 功能 | 19c | 起始版本 |
|---|---|---|
| 原生 `JSON` 型別 | 沒有（以 `VARCHAR2`、CLOB 存） | 21c |
| `VECTOR`、AI Vector Search | 沒有 | 23ai（23.4） |
| JSON Relational Duality View | 沒有 | 23ai |
| SQL Property Graph | 沒有（有獨立的 graph 功能） | 23ai |
| Hybrid Vector Index、sparse vector | 沒有 | 23.6 |

## 5. 時間軸

```mermaid
flowchart LR
    A["19c<br/>長期支援"] --> B["21c<br/>創新版<br/>只支援 CDB"]
    B --> C["23ai<br/>長期支援<br/>23.4 起"]
    C -- "套用 RU" --> D["26ai<br/>23.26.0 起<br/>改名與年度編號"]
    A -- "直接升級<br/>AutoUpgrade" --> D
```

## 6. 實際操作

### 6-1 確認版本與相容性

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
SELECT banner_full FROM v$version;
SELECT version, version_full, edition FROM v$instance;
SHOW PARAMETER compatible
```

執行結果（實測）：

```text
BANNER_FULL
----------------------------------------------------------------------------------------------------------------------------------
Oracle AI Database 26ai Free Release 23.26.4.0.0 - Develop, Learn, and Run for Free
Version 23.26.4.0.0

1 row selected.

VERSION           VERSION_FULL      EDITION
----------------- ----------------- -------
23.0.0.0.0        23.26.4.0.0       FREE

1 row selected.

NAME                                 TYPE        VALUE
------------------------------------ ----------- ------------------------------
compatible                           string      23.6.0
noncdb_compatible                    boolean     FALSE
```

### 6-2 確認有哪些選項啟用

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
COL parameter FORMAT a40
COL value FORMAT a8
SELECT parameter, value FROM v$option
WHERE  parameter IN ('Partitioning', 'Real Application Clusters', 'Online Datafile Move',
                     'Data Guard', 'Active Data Guard', 'Advanced Compression', 'Oracle Database Vault')
       OR LOWER(parameter) LIKE '%move%' ORDER BY 1;
```

執行結果（實測）：

```text
PARAMETER                                VALUE
---------------------------------------- --------
Active Data Guard                        FALSE
Advanced Compression                     TRUE
Oracle Database Vault                    FALSE
Partitioning                             TRUE
Real Application Clusters                FALSE

5 rows selected.
```

### 6-3 查功能使用紀錄

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
COL name FORMAT a46
SELECT name, detected_usages, currently_used, version FROM dba_feature_usage_statistics
WHERE  detected_usages > 0 ORDER BY name FETCH FIRST 8 ROWS ONLY;
```

執行結果（實測）：

```text
no rows selected
```

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `VERSION_FULL` | 含 RU 的完整版本。19c 起要看這一欄，`VERSION` 只有基礎版本 |
| `V$OPTION` | 軟體是否啟用該功能，**不代表有授權** |
| `DBA_FEATURE_USAGE_STATISTICS` | 每週更新，授權稽核常用的依據 |

## 8. 執行結果判讀

- **6-1**：`VERSION_FULL` 為 `23.26.x`，表示這是 26ai。
- **6-3**：新環境可能還沒有資料，因為取樣是週期性的。

## 9. 實務應用：Edition 與授權

以下取自 26ai 官方授權文件，簽約前請以最新版本與 Oracle 業務確認。

| 功能 | Free | SE2 | EE |
|---|---|---|---|
| CDB／PDB（3 個內） | 有 | 有 | 有 |
| RMAN 基本備份 | 有 | 有 | 有 |
| 平行備份、`RECOVER TABLE` | 無 | 無 | 有 |
| Block Change Tracking | 有 | 無 | 有 |
| Flashback Table／Database | 有 | 無 | 有 |
| Data Guard | 無 | 無 | 有 |
| Active Data Guard | 無 | 無 | 選項 |
| RAC | 無 | 無 | 選項 |
| Partitioning、Advanced Compression、TDE | 有 | 無 | 選項 |
| Diagnostics／Tuning Pack | 有 | 無 | 額外付費 |
| Resource Manager | 無 | 無 | 有 |
| Online datafile move | 無 | 無 | 有 |
| SQL Firewall | 有 | 無 | 有條件，含於 Database Vault 或 AVDF 授權 |
| AI Vector Search | 有 | 授權文件未列為付費選項（待確認） | 同左；部分加速功能限 Exadata |

Free 的資源上限為 2 CPU threads、2 GB 記憶體、12 GB 使用者資料。

### 本課程會教什麼

| 分類 | 內容 |
|---|---|
| 大綱明確列出 | 架構、建庫、instance、Oracle Net、shared server、PDB、儲存、undo、使用者與權限、稽核、資料載入與傳輸、自動維護、監控、SQL 存取路徑 |
| 只列在課程目標 | 基本備份與復原 |
| **大綱沒有列出** | AI Vector Search、JSON Duality、Property Graph、SQL Firewall、Data Guard、RAC、GoldenGate、patch |

版本雖然叫 AI，課程的核心仍是管理基本功。新功能屬於恆逸另一門「新功能 DBA 篇」課程的範圍。老師是否補充，以實際授課為準。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| 26ai 是 23ai 的下一個大版本 | 同一條產品線改名，以 RU 更新 |
| 版本號會顯示 26 | 主版本顯示 23 |
| 套了 RU 就能用所有新功能 | 部分功能還要提高 `COMPATIBLE`，官方說明新的 AI Vector 功能要 23.6.0 以上 |
| Free 能用就代表 EE 免費 | EE 可能是付費選項 |

## 11. 風險與注意事項

- 提高 `COMPATIBLE` **不能還原**，也會影響降版，屬高風險操作。
- 使用未授權的功能會留下使用紀錄。測試環境也要遵守授權。
- 從網路複製語法前，先確認適用版本。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「二十三點二十六」 | 26ai 的版本號 |
| 「這個 deprecated 了」 | 還能用但要準備替換 |
| 「要看 compatible」 | 檢查相容性參數 |

## 13. 重點摘要

- 26ai = 23ai 加上 23.26.0 之後的 RU。
- 從 19c 來看，最大的管理差異：只有 CDB、只有 unified auditing、只用 AutoUpgrade。
- 功能可用與授權是兩件事。

## 14. 實作練習

1. 查出你的 19c 測試環境的 `VERSION_FULL` 與 `COMPATIBLE`，列出升級到 26ai 前要處理的三個項目。

<details><summary>參考方向</summary>

1. 是否為 non-CDB、是否使用傳統稽核、是否有 32 位元或舊版 client 與舊密碼驗證方式（10G verifier 已停止支援）。

</details>

## 15. 自我測驗

1. （觀念）`23.26.1` 三段數字各代表什麼？
2. （情境）同事在 23.4 執行 `GROUP BY ALL` 失敗，網路文章說 23ai 支援，為什麼？
3. （情境）SE2 客戶想用 Data Guard，怎麼回答？

<details><summary>答案與解析</summary>

1. 主版本 23；2026 年度；該年度第 1 次更新。
2. 該功能在 23.9 才加入。要確認到 RU 層級。
3. SE2 不提供 Data Guard。可評估升級 EE，或使用自行傳送並套用 archived log 的方案。

</details>

## 16. 延伸閱讀

- [New Features Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/nfcoa/index.html)：可依 RU 查詢
- [Licensing Information (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/dblic/Licensing-Information.html)
- [停止支援與棄用項目 (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/upgrd/oracle-database-changes-deprecations-desupports.html)
- [版本編號說明 (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/upgrd/oracle-database-release-numbers.html)

---

上一章：[高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md) ｜ [回首頁](../README.md) ｜ 下一章：[DBA 必知的新功能](02-DBA-New-Features.md)

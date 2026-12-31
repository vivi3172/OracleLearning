# OPatch、RU 與 datapatch

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P2** | 45 分鐘 | 預備知識（非課程單元） | 選做 |

**先備章節**：[安裝、DBCA 與手動建庫](01-Install-DBCA-CreateDatabase.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 說明 RU、MRP、one-off patch、OJVM 的差別。
- 理解為什麼 patch 分成「換檔案」與「改資料庫」兩部分。
- 能規劃一次含回復方案的 patch 作業。

## 2. 專有名詞

| 縮寫 | 全名 | 白話解釋 |
|---|---|---|
| RU | Release Update | 每季發布的累積更新，含安全修補 |
| RUR | Release Update Revision | 舊制，已由 MRP 取代 |
| MRP | Monthly Recommended Patch | 針對某個 RU 每月發布的建議修補集合 |
| One-off / Interim patch | 單一修補 | 修正特定 bug |
| OJVM | Oracle JavaVM Component RU | 資料庫內建 Java 的更新 |
| OPatch | — | 套用 patch 的工具 |
| `datapatch` | — | 把 SQL 變更套進資料庫的工具 |
| Out-of-place patching | 異地修補 | 先建立新 Home 再切換 |

## 3. 基本觀念

一個 patch 有兩部分：

| | Binary | SQL |
|---|---|---|
| 改什麼 | `ORACLE_HOME` 內的檔案 | 資料字典、內建套件 |
| 工具 | OPatch | datapatch |
| 資料庫狀態 | 該 Home 的程序都要停止 | 必須 OPEN，PDB 也要開啟 |
| 紀錄 | `opatch lsinventory` | `DBA_REGISTRY_SQLPATCH` |

只做一半是最常見的錯誤：程式是新的，字典卻是舊的。

### 版本號碼

19c：`19.27.0.0.0`，第二碼是 RU 編號。26ai：`23.26.1`，依官方說明第二碼是年度（26 表示 2026），第三碼是該年度的第幾次更新。主版本號仍是 23，詳見[版本差異](../12-Oracle-23ai-26ai/01-Version-Comparison.md)。

## 4. 運作原理

`datapatch` 比對 `ORACLE_HOME` 的 patch 清單與每個 container 的 `DBA_REGISTRY_SQLPATCH`，只套用缺少的 SQL。**關閉中的 PDB 會被跳過**，日後開啟時就會有版本不一致的警告。

RU 是累積的：套用 19.27 就包含先前所有 RU。

## 5. 流程圖

```mermaid
flowchart TD
    A["閱讀 README、確認空間與備份"] --> B["更新 OPatch"]
    B --> C["衝突檢查"]
    C --> D["停止 listener 與資料庫"]
    D --> E["opatch apply"]
    E --> F["啟動資料庫，開啟所有 PDB"]
    F --> G["datapatch -verbose"]
    G --> H["檢查 DBA_REGISTRY_SQLPATCH<br/>與 INVALID 物件"]
    H --> I["應用程式驗證"]
```

## 6. 實際操作

### 6-1 目前的 patch 狀態

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
$ORACLE_HOME/OPatch/opatch version
$ORACLE_HOME/OPatch/opatch lspatches
```

執行結果（實測）：

```text
OPatch Version: 12.2.0.1.52

OPatch succeeded.
There are no Interim patches installed in this Oracle Home "/opt/oracle/product/26ai/dbhomeFree".

OPatch succeeded.
```

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
COL description FORMAT a50
COL action FORMAT a10
SELECT patch_id, patch_type, action, status, description, target_version FROM dba_registry_sqlpatch;
SELECT COUNT(*) AS invalid_objects FROM cdb_objects WHERE status = 'INVALID';
```

執行結果（實測）：

```text
no rows selected

INVALID_OBJECTS
---------------
              0

1 row selected.
```

### 6-2 標準套用流程

> **[高風險操作]** 未在實驗環境執行，請依你的環境調整

```bash
# 事前：備份資料庫、control file、ORACLE_HOME 與 inventory；取得停機窗口
cd /u01/stage/<patch_number>
$ORACLE_HOME/OPatch/opatch prereq CheckConflictAgainstOHWithDetail -ph ./
lsnrctl stop
sqlplus / as sysdba <<< 'shutdown immediate'
$ORACLE_HOME/OPatch/opatch apply
lsnrctl start
sqlplus / as sysdba <<'EOF'
startup
alter pluggable database all open;
EOF
$ORACLE_HOME/OPatch/datapatch -verbose
```

## 7. 指令解析

| 指令 | 說明 |
|---|---|
| `opatch lspatches` | 簡短列出已套用 patch |
| `opatch lsinventory` | 完整清單 |
| `opatch rollback -id 編號` | 移除 patch 的 binary，之後同樣要執行 `datapatch` |
| `datapatch -verbose` | 套用或回復 SQL 變更，並顯示細節 |

## 8. 執行結果判讀

- `DBA_REGISTRY_SQLPATCH.STATUS` 要是 `SUCCESS`。本實驗環境的 Free 版以完整映像發布，不是逐次套用 patch，因此清單內容可能與 EE 環境不同。
- `opatch lspatches` 與 SQL patch 清單不一致時，表示還沒有執行 `datapatch`。

## 9. 實務應用

- 在測試環境完整演練一次並記錄時間。
- 採用 out-of-place：安裝新 Home 並先套好 RU，停機時只切換 Home，回復也只要切回舊 Home（仍需處理 SQL 部分）。
- 有 Data Guard 時，依 README 安排 standby 與 primary 的順序，縮短停機。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| 執行完 `opatch apply` 就結束 | 還要 `datapatch` |
| RU 要依序一個個裝 | RU 是累積的，直接裝最新版 |
| 套 RU 等於升級 | 主版本不變，不需升級程序 |

## 11. 風險與注意事項

- 需要停機，屬高風險操作。
- 沒有備份 `ORACLE_HOME` 與 inventory，失敗時難以回復。
- 下載 patch 需要有效的 Oracle 支援合約。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「先升 OPatch」 | 更新 OPatch 工具本身，RU 常要求最低版本 |
| 「跑 datapatch」 | 套用 SQL 變更 |
| 「季度 RU」 | 1、4、7、10 月發布的更新 |

## 13. 重點摘要

- Patch 等於 binary 加 SQL。
- 執行 `datapatch` 前要開啟所有 PDB。
- RU 累積；先備份、先測試。

## 14. 實作練習

1. 寫一份你公司環境可用的 patch 檢查清單，包含事前、執行中、事後與回復步驟（不要放入真實主機資訊）。

## 15. 自我測驗

1. （觀念）為什麼 OPatch 要停機，datapatch 卻要開機？
2. （情境）Patch 後某個 PDB 以 RESTRICTED 開啟，原因與處理？

<details><summary>答案與解析</summary>

1. OPatch 替換使用中的執行檔與函式庫；datapatch 要在資料庫內執行 SQL。
2. 執行 `datapatch` 時該 PDB 是關閉的。開啟後重新執行 `datapatch`，並檢查 `PDB_PLUG_IN_VIOLATIONS`。

</details>

## 16. 延伸閱讀

- [About Oracle Database Release Numbers (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/upgrd/oracle-database-release-numbers.html)
- Patch 的 README 與 My Oracle Support Doc ID 555.1（官方文件引用的建議修補說明，需登入）

---

上一章：[安裝、DBCA 與手動建庫](01-Install-DBCA-CreateDatabase.md) ｜ [回首頁](../README.md) ｜ 下一章：[資料載入與傳輸](03-Data-Movement.md)

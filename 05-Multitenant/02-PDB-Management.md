# PDB 的建立、複製、插拔與管理

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P0** | 90 分鐘 | 11、12、13 | 需要 |

**先備章節**：[Multitenant 架構：CDB 與 PDB](01-CDB-PDB-Architecture.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 用 seed、clone、unplug／plug 三種方式建立 PDB，並說明各自適用情境。
- 管理 PDB 的開啟、關閉與自動啟動狀態。
- 在 PDB 層級修改參數、重新命名與刪除。
- 對應課程單元「使用 seed 建立 PDB」「使用其他技術建立 PDB」「管理 PDB」。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| Create from seed | 由種子建立 | 複製 `PDB$SEED` 得到空白 PDB |
| Local clone | 本地複製 | 在同一個 CDB 內複製既有 PDB |
| Remote clone | 遠端複製 | 透過 database link 從另一個 CDB 複製 |
| Hot clone | 熱複製 | 來源維持 READ WRITE 時複製，需要 local undo 與 ARCHIVELOG |
| Unplug / Plug | 拔出／插入 | 把 PDB 從 CDB 分離，再接到另一個 CDB |
| Manifest（XML） | 描述檔 | 記錄 PDB 的檔案與屬性 |
| PDB archive（`.pdb`） | PDB 封存檔 | 將 XML 與所有檔案壓縮成一個檔 |
| Relocate | 搬遷 | 近乎不停機地搬到另一個 CDB |
| Refreshable clone | 可更新複本 | 定期從來源更新的唯讀複本 |
| Snapshot copy | 快照複製 | 依賴儲存快照的快速複製 |
| `FILE_NAME_CONVERT` | 檔名轉換 | 指定新檔案的路徑對應規則 |
| Saved state | 保存狀態 | 記住 PDB 重啟後要恢復的開啟狀態 |

## 3. 基本觀念

建立 PDB 的本質是**複製一組 datafile，並登記到 control file 與資料字典**。不同方法的差異只在「複製的來源是誰」：

| 方法 | 來源 | 適用情境 |
|---|---|---|
| From seed | `PDB$SEED` | 全新系統 |
| Local clone | 同 CDB 的 PDB | 快速產生測試環境 |
| Remote clone | 其他 CDB 的 PDB 或 non-CDB | 跨主機複製、移轉 |
| Unplug／plug | XML 或 `.pdb` 檔 | 升級、搬移 |
| Relocate | 其他 CDB 的 PDB | 縮短停機時間的搬移 |

## 4. 運作原理

### PDB 的開啟模式

`MOUNTED` → `READ WRITE`、`READ ONLY` 或 `MIGRATE`。CDB 處於 OPEN 後，每個 PDB 仍有自己的開關。**CDB 啟動後，PDB 預設停在 MOUNTED**，除非之前執行過 `SAVE STATE`。這是 19c 開機後應用程式連不上的經典原因。

### 為什麼 hot clone 可行

複製期間來源仍在變動，複製出來的檔案彼此時間點不一致。Oracle 利用複製期間產生的 redo 將新檔案前滾到一致，再用 local undo 撤銷未提交的交易。原理和「備份加復原」相同。

### Plug 時的相容性

目標 CDB 會比較版本、已安裝元件、字元集與 patch 層級。差異記錄在 `PDB_PLUG_IN_VIOLATIONS`。常見情形是兩邊 RU 不同，需要在 PDB 執行 `datapatch`。

## 5. 流程圖

```mermaid
flowchart LR
    SEED["PDB$SEED"] -- "CREATE PLUGGABLE DATABASE" --> A["PDB_A<br/>MOUNTED"]
    A -- "OPEN" --> B["PDB_A<br/>READ WRITE"]
    B -- "FROM PDB_A" --> C["PDB_B<br/>複本"]
    B -- "CLOSE，UNPLUG INTO xml" --> D["XML＋datafile"]
    D -- "USING xml" --> E["另一個 CDB 的 PDB"]
```

## 6. 實際操作

> 以下會建立與刪除 PDB，只能在測試環境執行。執行前確認：磁碟空間、`v$pdbs` 數量與授權上限、目錄是否已被使用。

### 6-1 由 seed 建立並開啟

> **[環境異動]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
CREATE PLUGGABLE DATABASE pdb_a
  ADMIN USER pdbadmin IDENTIFIED BY "Lab_Only_1234"
  FILE_NAME_CONVERT = ('/opt/oracle/oradata/FREE/pdbseed/', '/opt/oracle/oradata/FREE/pdb_a/');
SHOW PDBS
ALTER PLUGGABLE DATABASE pdb_a OPEN;
ALTER PLUGGABLE DATABASE pdb_a SAVE STATE;
SHOW PDBS
```

執行結果（實測）：

```text
Pluggable database created.

    CON_ID CON_NAME                       OPEN MODE  RESTRICTED
---------- ------------------------------ ---------- ----------
         2 PDB$SEED                       READ ONLY  NO
         3 FREEPDB1                       READ WRITE NO
         4 PDB_A                          MOUNTED

Pluggable database altered.

Pluggable database altered.

    CON_ID CON_NAME                       OPEN MODE  RESTRICTED
---------- ------------------------------ ---------- ----------
         2 PDB$SEED                       READ ONLY  NO
         3 FREEPDB1                       READ WRITE NO
         4 PDB_A                          READ WRITE NO
```

### 6-2 放入資料，再做 local hot clone

> **[環境異動]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
ALTER SESSION SET CONTAINER = pdb_a;
CREATE TABLE system.marker AS SELECT 'data in pdb_a' AS note FROM dual;
ALTER SESSION SET CONTAINER = CDB$ROOT;
CREATE PLUGGABLE DATABASE pdb_b FROM pdb_a
  FILE_NAME_CONVERT = ('/pdb_a/', '/pdb_b/');
ALTER PLUGGABLE DATABASE pdb_b OPEN;
ALTER SESSION SET CONTAINER = pdb_b;
SELECT note FROM system.marker;
```

執行結果（實測）：

```text
Session altered.

Table created.

Session altered.

Pluggable database created.

Pluggable database altered.

Session altered.

NOTE
-------------
data in pdb_a

1 row selected.
```

### 6-3 Unplug 後再 plug 回來

> **[高風險操作]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
ALTER PLUGGABLE DATABASE pdb_b CLOSE IMMEDIATE;
ALTER PLUGGABLE DATABASE pdb_b UNPLUG INTO '/tmp/lab/pdb_b.xml';
SELECT pdb_name, status FROM cdb_pdbs WHERE pdb_name = 'PDB_B';
DROP PLUGGABLE DATABASE pdb_b KEEP DATAFILES;

SET SERVEROUTPUT ON
BEGIN
  DBMS_OUTPUT.PUT_LINE('相容：' || CASE WHEN DBMS_PDB.CHECK_PLUG_COMPATIBILITY('/tmp/lab/pdb_b.xml') THEN 'YES' ELSE 'NO' END);
END;
/
CREATE PLUGGABLE DATABASE pdb_c USING '/tmp/lab/pdb_b.xml' NOCOPY TEMPFILE REUSE;
ALTER PLUGGABLE DATABASE pdb_c OPEN;
SHOW PDBS
```

執行結果（實測）：

```text
Pluggable database altered.

Pluggable database altered.

PDB_NAME     STATUS
------------ ----------
PDB_B        UNPLUGGED

1 row selected.

Pluggable database dropped.

相容：YES

PL/SQL procedure successfully completed.

Pluggable database created.

Pluggable database altered.

    CON_ID CON_NAME                       OPEN MODE  RESTRICTED
---------- ------------------------------ ---------- ----------
         2 PDB$SEED                       READ ONLY  NO
         3 FREEPDB1                       READ WRITE NO
         4 PDB_A                          READ WRITE NO
         6 PDB_C                          READ WRITE NO
```

### 6-4 PDB 層級參數與保存狀態

> **[環境異動]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
ALTER SESSION SET CONTAINER = pdb_a;
ALTER SYSTEM SET open_cursors = 500 SCOPE = BOTH;
ALTER SESSION SET CONTAINER = CDB$ROOT;
COL value FORMAT a10
SELECT con_id, value FROM v$system_parameter WHERE name = 'open_cursors' ORDER BY con_id;
COL con_name FORMAT a12
SELECT con_name, state FROM dba_pdb_saved_states;
```

執行結果（實測）：

```text
Session altered.

System altered.

Session altered.

    CON_ID VALUE
---------- ----------
         0 300
         4 500

2 rows selected.

CON_NAME     STATE
------------ --------------
FREEPDB1     OPEN
PDB_A        OPEN

2 rows selected.
```

### 6-5 刪除 PDB

> **[高風險操作]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
ALTER PLUGGABLE DATABASE pdb_a CLOSE IMMEDIATE;
ALTER PLUGGABLE DATABASE pdb_c CLOSE IMMEDIATE;
DROP PLUGGABLE DATABASE pdb_a INCLUDING DATAFILES;
DROP PLUGGABLE DATABASE pdb_c INCLUDING DATAFILES;
SHOW PDBS
```

執行結果（實測）：

```text
Pluggable database altered.

Pluggable database altered.

Pluggable database dropped.

Pluggable database dropped.

    CON_ID CON_NAME                       OPEN MODE  RESTRICTED
---------- ------------------------------ ---------- ----------
         2 PDB$SEED                       READ ONLY  NO
         3 FREEPDB1                       READ WRITE NO
```


### 6-6 Remote clone（語法示意）

> **[環境異動]** 未在實驗環境執行，請依你的環境調整

```sql
-- 在目標 CDB$ROOT 執行；來源端需有 common user 或 PDB 使用者具備 CREATE PLUGGABLE DATABASE 權限
CREATE DATABASE LINK src_link CONNECT TO c##clone IDENTIFIED BY "密碼" USING 'SOURCE_CDB';
CREATE PLUGGABLE DATABASE hr_test FROM hr@src_link
  FILE_NAME_CONVERT = ('/src/hr/', '/dst/hr_test/');
```

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `ADMIN USER` | 建立 local user 並授予 `PDB_DBA` role，並非自動具備 DBA 權限 |
| `FILE_NAME_CONVERT` | 成對的「來源字串、目標字串」。使用 OMF 時可省略 |
| `SAVE STATE` | 記住**目前**的開啟狀態，CDB 重啟時自動恢復 |
| `CLOSE IMMEDIATE` | 中斷 session 並 rollback，等同 PDB 版的 `SHUTDOWN IMMEDIATE` |
| `UNPLUG INTO 'x.xml'` | 只產生描述檔，datafile 留在原位。副檔名寫 `.pdb` 會全部打包 |
| `NOCOPY` / `COPY` / `MOVE` | 直接使用原檔／複製／搬移 |
| `KEEP DATAFILES` | 刪除登記，保留檔案。**與 `INCLUDING DATAFILES` 差一個字，後果完全不同** |

## 8. 執行結果判讀

- **6-1**：剛建立時狀態是 `MOUNTED`，`OPEN` 後才是 `READ WRITE`。
- **6-2**：`pdb_a` 全程開啟仍可複製，證明 hot clone 有效。
- **6-3**：Unplug 之後狀態為 `UNPLUGGED`，此時只能刪除或備份，不能再開啟。`DROP ... KEEP DATAFILES` 後才能重新 plug 到同一個 CDB。
- **6-4**：root 與 `pdb_a` 顯示不同的值。沒有自己設定的 PDB 沿用 root 的值，不會單獨列出。
- 若 `OPEN` 時出現 `Warning: PDB altered with errors`，或 `RESTRICTED` 欄為 `YES`，查 `PDB_PLUG_IN_VIOLATIONS`。

## 9. 實務應用

- 開發測試：每晚由遮罩後的來源 PDB 重新 clone。
- 升級：19c 的 PDB 拔出，插入 26ai 的 CDB，再執行升級。26ai 只支援 AutoUpgrade 與 Replay Upgrade。
- 監控：每次 CDB 重啟後檢查是否有 PDB 不是 `READ WRITE`。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| CDB 啟動，PDB 就會跟著開 | 需要 `SAVE STATE` 或啟動 trigger |
| Unplug 會把檔案搬走 | 使用 XML 時檔案留在原位 |
| Clone 出來的 PDB 會持續同步 | 一般 clone 是獨立複本，只有 refreshable clone 可更新 |
| PDB 備份不重要，CDB 有備份就好 | 兩者都可由 RMAN 備份，但新建立或 plug 進來的 PDB 應立即備份 |

## 11. 風險與注意事項

- **`SET CONTAINER` 失敗時，session 會留在原本的 container，後面的指令照樣執行。** 建置本教材時就發生過：PDB 不存在，切換失敗，下一行 `ALTER SYSTEM` 改到了 `CDB$ROOT`。腳本開頭加上 `WHENEVER SQLERROR EXIT SQL.SQLCODE`，手動操作時每次切換後執行 `SHOW CON_NAME`。
- `DROP PLUGGABLE DATABASE ... INCLUDING DATAFILES` 會永久刪除資料。執行前確認名稱、`CON_ID`、備份可用，且已通知使用者。
- 沒有 Multitenant 選項時，使用者建立的 PDB 不可超過 3 個，包含關閉中的 PDB。可用 `MAX_PDBS` 參數預防超量。
- Clone 正式資料到測試環境前，先處理個資遮罩，並停用 scheduler job 與對外 database link。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「alter pluggable database all open」 | 開啟全部 PDB |
| 「記得 save state」 | 讓 PDB 重開機後自動開啟 |
| 「violation 有沒有清掉」 | 檢查 `PDB_PLUG_IN_VIOLATIONS` |

## 13. 重點摘要

- 建立 PDB 等於複製 datafile 加登記。
- 新 PDB 是 MOUNTED，要自己 OPEN，再 SAVE STATE。
- Unplug 後要先 DROP 才能重新 plug。
- `KEEP DATAFILES` 與 `INCLUDING DATAFILES` 務必看清楚。

## 14. 實作練習

1. 建立 `pdb_test`，建立一個 local user 與一張表，再 clone 成 `pdb_test2`，比較兩者資料是否獨立。
2. 未執行 `SAVE STATE` 時重啟 CDB，觀察 PDB 狀態。
3. 練習完刪除兩個 PDB，並用 `ls` 確認檔案已移除。

完整步驟見 [Lab 03](../15-Labs/Lab-03-PDB-Lifecycle.md)。

## 15. 自我測驗

1. （觀念）Hot clone 需要哪兩個前提？
2. （觀念）`UNPLUG INTO 'x.xml'` 與 `'x.pdb'` 有何不同？
3. （情境）主機重開機後，CDB 正常但應用程式得到 ORA-01109 或找不到服務，原因與處理？
4. （情境）PDB plug 進新 CDB 後只能以 RESTRICTED 開啟，如何查原因？

<details><summary>答案與解析</summary>

1. Local undo 與 ARCHIVELOG 模式。
2. 前者只有描述檔，需要另外處理 datafile；後者把描述與檔案打包成單一壓縮檔，方便搬移。
3. PDB 停在 MOUNTED。執行 `ALTER PLUGGABLE DATABASE 名稱 OPEN;`，再 `SAVE STATE`。
4. 查 `PDB_PLUG_IN_VIOLATIONS` 中 `STATUS <> 'RESOLVED'` 的列。常見原因是 patch 層級不同，要對該 PDB 執行 `datapatch`。

</details>

## 16. 延伸閱讀

- [Multitenant Administrator's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/multi/index.html)：Creating PDBs、Administering PDBs
- [CREATE PLUGGABLE DATABASE (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/sqlrf/CREATE-PLUGGABLE-DATABASE.html)

---

上一章：[Multitenant 架構：CDB 與 PDB](01-CDB-PDB-Architecture.md) ｜ [回首頁](../README.md) ｜ 下一章：[Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md)

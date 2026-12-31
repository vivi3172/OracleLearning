# Multitenant 架構：CDB 與 PDB

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P0** | 75 分鐘 | 1、11 | 需要 |

**先備章節**：[參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 畫出 CDB、`CDB$ROOT`、`PDB$SEED`、PDB 的關係。
- 說明哪些資源共用、哪些各自獨立。
- 隨時確認自己在哪個 container，避免在錯的地方執行指令。
- 分辨 common user 與 local user。
- 說出 19c 與 23ai／26ai 在 multitenant 上的關鍵差異。

## 2. 專有名詞

| 縮寫／英文 | 全名 | 中文 | 白話解釋 |
|---|---|---|---|
| CDB | Container Database | 容器資料庫 | 整個 Oracle database |
| PDB | Pluggable Database | 可插拔資料庫 | 使用者眼中獨立的資料庫 |
| `CDB$ROOT` | — | 根容器 | 存放 Oracle 系統定義與 common user |
| `PDB$SEED` | — | 種子容器 | 建立新 PDB 用的唯讀範本 |
| Application container | — | 應用程式容器 | 讓多個 PDB 共用應用程式定義 |
| Container ID（CON_ID） | — | 容器編號 | 1 是 root，2 是 seed，3 以後是使用者 PDB |
| Common user | — | 共同使用者 | 在所有 container 都存在，名稱預設以 `C##` 開頭 |
| Local user | — | 本地使用者 | 只存在一個 PDB |
| Non-CDB | — | 非容器資料庫 | 傳統架構，21c 起停止支援 |

## 3. 基本觀念

### 為什麼需要 multitenant

以前每個應用系統各建一個 database，就要各有一個 instance，每個都占 SGA 與一組背景程序。十個小系統就有十份固定開銷，patch 也要做十次。

Multitenant 讓多個 PDB **共用一個 instance**：合併記憶體與背景程序，一次 patch 整個 CDB，還能快速複製與搬移。

用公寓比喻：CDB 是整棟大樓，instance 是共用的水電與管理室，`CDB$ROOT` 是管理室，`PDB$SEED` 是樣品屋，每個 PDB 是一間獨立住戶。

### 對照 MSSQL

| MSSQL | Oracle |
|---|---|
| Instance | CDB 加它的 instance |
| `master` | `CDB$ROOT` |
| `model` | `PDB$SEED` |
| 使用者資料庫 | PDB |
| Login | Common user（部分相似） |
| Contained database user | Local user |

## 4. 運作原理

### 共用與獨立

| 資源 | 歸屬 |
|---|---|
| Instance（SGA、背景程序） | CDB 共用 |
| Control file | CDB 共用 |
| Online redo log、archive log | CDB 共用，每筆 redo 標記屬於哪個 container |
| SPFILE | CDB 一份；PDB 層級的參數另存於資料字典 |
| Alert log | CDB 共用，訊息前綴 `FREEPDB1(3):` |
| SYSTEM、SYSAUX tablespace | 每個 PDB 各有一份 |
| UNDO tablespace | Local undo 模式下每個 PDB 各有一份（建議） |
| TEMP tablespace | 每個 PDB 可有自己的 |
| 使用者資料與 local user | 每個 PDB 獨立 |
| 時區、字元集 | 主要由 CDB 決定，PDB 有條件可不同 |

因為 **redo 共用**，`SWITCH LOGFILE`、ARCHIVELOG 模式切換只能在 root 執行；因為 **instance 共用**，某個 PDB 過度耗用資源可能影響其他 PDB，需用 Resource Manager 或 PDB 層級參數限制。

### 資料字典如何共用

Oracle 內建套件的實際內容放在 `CDB$ROOT`，PDB 只保存指向 root 的連結。所以 PDB 的 SYSTEM tablespace 比 root 小很多，升級時也只需處理一次主要定義。

### 連線如何決定 container

- `sqlplus / as sysdba`：OS authentication，進入 `CDB$ROOT`。
- 使用 service name 連線：每個 PDB 自動有一個與 PDB 同名的預設 service，直接進入該 PDB。

## 5. 架構圖

```mermaid
flowchart TB
    subgraph CDB["CDB"]
        I["Instance：SGA＋背景程序（共用）"]
        ROOT["CDB$ROOT<br/>CON_ID 1<br/>common user、Oracle 定義"]
        SEED["PDB$SEED<br/>CON_ID 2<br/>READ ONLY 範本"]
        P1["PDB：HR<br/>CON_ID 3<br/>SYSTEM、SYSAUX、UNDO、USERS"]
        P2["PDB：SALES<br/>CON_ID 4<br/>SYSTEM、SYSAUX、UNDO、USERS"]
        SH["共用：control file、redo log、archive log"]
    end
    I --- ROOT
    I --- P1
    I --- P2
    SEED -. "複製建立" .-> P1
    SEED -. "複製建立" .-> P2
    ROOT --- SH
    U1["service hr"] --> P1
    U2["service sales"] --> P2
```

## 6. 實際操作

### 6-1 我在哪個 container

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
SHOW CON_NAME
SHOW CON_ID
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS con_name, cdb FROM v$database;
SHOW PDBS
```

執行結果（實測）：

```text
CON_NAME
------------------------------
CDB$ROOT

CON_ID
------------------------------
1

CON_NAME       CDB
-------------- ---
CDB$ROOT       YES

1 row selected.

    CON_ID CON_NAME                       OPEN MODE  RESTRICTED
---------- ------------------------------ ---------- ----------
         2 PDB$SEED                       READ ONLY  NO
         3 FREEPDB1                       READ WRITE NO
```

### 6-2 切換 container

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
ALTER SESSION SET CONTAINER = FREEPDB1;
SHOW CON_NAME
SHOW PDBS
ALTER SESSION SET CONTAINER = CDB$ROOT;
SHOW CON_NAME
```

執行結果（實測）：

```text
Session altered.

CON_NAME
------------------------------
FREEPDB1

    CON_ID CON_NAME                       OPEN MODE  RESTRICTED
---------- ------------------------------ ---------- ----------
         3 FREEPDB1                       READ WRITE NO

Session altered.

CON_NAME
------------------------------
CDB$ROOT
```

### 6-3 直接連線到 PDB

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS con_name,
       SYS_CONTEXT('USERENV', 'SERVICE_NAME') AS service_name,
       USER
FROM   dual;
```

執行結果（實測）：

```text
CON_NAME       SERVICE_NAME   USER
-------------- -------------- --------
FREEPDB1       freepdb1       LAB

1 row selected.
```

### 6-4 每個 PDB 有哪些 tablespace

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
COL pdb FORMAT a10
COL tbs FORMAT a50
SELECT NVL(p.name, 'CDB$ROOT') pdb, LISTAGG(t.name, ', ') WITHIN GROUP (ORDER BY t.name) tbs
FROM   v$tablespace t LEFT JOIN v$pdbs p ON p.con_id = t.con_id
GROUP  BY t.con_id, p.name ORDER BY t.con_id;
SELECT property_value AS local_undo FROM database_properties WHERE property_name = 'LOCAL_UNDO_ENABLED';
```

執行結果（實測）：

```text
PDB        TBS
---------- --------------------------------------------------
CDB$ROOT   SYSAUX, SYSTEM, TEMP, UNDOTBS1, USERS
PDB$SEED   SYSAUX, SYSTEM, TEMP, UNDOTBS1
FREEPDB1   SYSAUX, SYSTEM, TEMP, UNDOTBS1, USERS

3 rows selected.

LOCAL_UNDO
------------
TRUE

1 row selected.
```

### 6-5 Common user 與 local user

> **[環境異動]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
CREATE USER monitor1 IDENTIFIED BY "Lab_Only_1234";
CREATE USER c##monitor IDENTIFIED BY "Lab_Only_1234" CONTAINER = ALL;
GRANT CREATE SESSION TO c##monitor CONTAINER = ALL;
COL username FORMAT a12
SELECT con_id, username, common FROM cdb_users
WHERE  username IN ('C##MONITOR', 'LAB', 'SYSTEM') ORDER BY username, con_id;
DROP USER c##monitor CASCADE;
```

執行結果（實測）：

```text
CREATE USER monitor1 IDENTIFIED BY "Lab_Only_1234"
            *
ERROR at line 1:
ORA-65096: common user or role name must start with prefix C##
Help: https://docs.oracle.com/error-help/db/ora-65096/

User created.

Grant succeeded.

    CON_ID USERNAME     COM
---------- ------------ ---
         1 C##MONITOR   YES
         3 C##MONITOR   YES
         3 LAB          NO
         1 SYSTEM       YES
         3 SYSTEM       YES

5 rows selected.

User dropped.
```

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `ALTER SESSION SET CONTAINER` | 切換目前 session 的 container，需要 `SET CONTAINER` 權限 |
| `CONTAINER = ALL / CURRENT` | 作用於所有 container，或只作用於目前這個 |
| `CDB_` view | 在 root 查詢時彙總所有**已開啟**的 PDB，多一個 `CON_ID` 欄位 |
| `COMMON_USER_PREFIX` | 控制 common user 前綴的參數，預設 `C##` |

## 8. 執行結果判讀

- **6-1**：`CDB=YES` 表示這是 CDB。`PDB$SEED` 永遠是 `READ ONLY`，這是正常狀態。
- **6-2**：切到 PDB 後，`SHOW PDBS` 只列出自己。
- **6-3**：經由 service name 連線，直接進入 `FREEPDB1`。
- **6-5**：第一句失敗得到 ORA-65096，因為在 root 建立的使用者必須符合 common user 命名規則。看到這個錯誤，通常代表你**忘了切換到 PDB**。`LAB` 只出現在 `CON_ID=3`，`SYSTEM` 則每個 container 都有。

## 9. 實務應用

- 每個應用系統一個 PDB，帳號與資料互相隔離。
- 開發環境由正式 PDB clone 產生。
- 監控帳號建成 common user，一次涵蓋全部 PDB。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| 每個 PDB 有自己的 instance | 全部共用 CDB 的 instance |
| 可以把應用資料放在 root | 技術上可行，但不應該這樣做 |
| `ORACLE_SID` 可以設成 PDB 名稱 | 要用 service name 或 `SET CONTAINER` |
| `CDB_USERS` 會列出所有 PDB | 關閉中的 PDB 查不到 |
| `CDB$ROOT` 的使用者能看到所有 PDB 的資料 | 需要適當權限並切換 container |

## 11. 風險與注意事項

- 執行異動前先確認 `SHOW CON_NAME`。把 `SQLPROMPT` 設成顯示 container 名稱是好習慣。
- 在 root 執行 `SHUTDOWN IMMEDIATE` 會停掉**整個 CDB 與所有 PDB**；在 PDB 內執行只會關閉該 PDB。

### 版本與授權差異

| 項目 | 19c | 23ai／26ai |
|---|---|---|
| Non-CDB | 仍可使用（已 deprecated） | 不支援（21c 起） |
| 未購買 Multitenant 選項時的 PDB 數 | 每個 CDB 最多 3 個使用者建立的 PDB | 相同，最多 3 個 |
| 購買選項後（EE） | 252 | 252 |
| Free／XE | —（19c 沒有 XE） | Free 最多 16 個 |

從 19c non-CDB 升級，必須轉換成 PDB。這也是課程用三個單元講 PDB 的原因。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「你現在在 root 還是 PDB」 | 提醒確認 container |
| 「seed 是 read only」 | `PDB$SEED` 不能改 |
| 「local undo mode」 | 每個 PDB 有自己的 UNDO，才能做 hot clone 等操作 |
| 「plug 進來」 | 把 PDB 接到這個 CDB |

## 13. 重點摘要

- CDB 是整棟大樓，PDB 是獨立住戶，共用同一個 instance。
- Redo、control file 屬於 CDB；SYSTEM、SYSAUX、UNDO、資料屬於 PDB。
- 建使用者前先確認 container。
- 23ai／26ai 一定是 CDB。

## 14. 實作練習

1. 執行 `SET SQLPROMPT "_USER'@'_CONNECT_IDENTIFIER> "`，觀察提示字元。
2. 寫出查詢，列出每個 PDB 的大小。

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
-- 練習 2 參考解答
COL name FORMAT a12
SELECT con_id, name, open_mode, ROUND(total_size/1024/1024) AS mb FROM v$pdbs;
```

執行結果（實測）：

```text
    CON_ID NAME         OPEN_MODE          MB
---------- ------------ ---------- ----------
         2 PDB$SEED     READ ONLY         810
         3 FREEPDB1     READ WRITE        902

2 rows selected.
```

## 15. 自我測驗

1. （觀念）為什麼 `ALTER SYSTEM SWITCH LOGFILE` 不能在 PDB 執行？
2. （觀念）`CON_ID=2` 是什麼？
3. （情境）建立使用者時得到 ORA-65096，正確處理方式？
4. （情境）同事在 PDB 內執行 `SHUTDOWN IMMEDIATE`，其他系統會中斷嗎？

<details><summary>答案與解析</summary>

1. Redo log 屬於整個 CDB，不屬於單一 PDB。
2. `PDB$SEED`，建立 PDB 的唯讀範本。
3. 先 `ALTER SESSION SET CONTAINER = 目標PDB` 再建立。除非真的需要 common user，才使用 `C##` 前綴。不要用隱藏參數 `_ORACLE_SCRIPT` 規避。
4. 不會，只關閉該 PDB。若是在 root 執行就會全部中斷。

</details>

## 16. 延伸閱讀

- [Multitenant Administrator's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/multi/index.html)
- [Multitenant Administrator's Guide (19c)](https://docs.oracle.com/en/database/oracle/oracle-database/19/multi/index.html)
- [Licensing Information (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/dblic/Licensing-Information.html)：Consolidation 一節

---

上一章：[一句 SQL 的完整旅程](../04-Oracle-Architecture/04-SQL-Execution-Flow.md) ｜ [回首頁](../README.md) ｜ 下一章：[PDB 的建立、複製、插拔與管理](02-PDB-Management.md)

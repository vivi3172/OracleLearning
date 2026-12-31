# 命名方法、Shared Server 與連線排錯

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P0** | 75 分鐘 | 8、10 | 需要 |

**先備章節**：[Oracle Net 與 Listener](01-Oracle-Net-and-Listener.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 比較 local naming、EZConnect、LDAP 等命名方法，會寫 `tnsnames.ora`。
- 說明 dedicated server 與 shared server 的差異，以及何時不該用 shared server。
- 依錯誤代碼快速定位連線問題。
- 對應課程單元「設定命名方法」「設定共用伺服器架構」。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| Naming method | 命名方法 | 用戶端把名稱轉成連線資訊的方式 |
| Local naming | 本地命名 | 查用戶端的 `tnsnames.ora` |
| Directory naming | 目錄命名 | 查 LDAP 目錄伺服器 |
| `NAMES.DIRECTORY_PATH` | — | `sqlnet.ora` 中決定命名方法的嘗試順序 |
| Dedicated server | 專用伺服器 | 一條連線對應一個 server process |
| Shared server | 共用伺服器 | 多條連線共用少量 server process |
| Dispatcher（Dnnn） | 分派程序 | 接收請求並放入佇列 |
| Request / Response queue | 請求／回應佇列 | 位於 SGA，存放待處理與已完成的工作 |
| UGA | User Global Area | Session 狀態。Shared server 模式下移到 SGA |
| DRCP | Database Resident Connection Pooling | 資料庫端的連線池 |

## 3. 基本觀念

### 命名方法

| 方法 | 寫法 | 優點 | 缺點 |
|---|---|---|---|
| EZConnect | `user@//host:1521/service` | 不需設定檔 | 連線字串長，進階設定較不易閱讀 |
| Local naming | `user@ALIAS` | 可設定容錯與負載平衡 | 每台用戶端都要維護檔案 |
| Directory naming | `user@ALIAS` | 集中管理 | 需要 LDAP |

### 三個設定檔

| 檔案 | 位置 | 用途 |
|---|---|---|
| `listener.ora` | 伺服器 | Listener 聽哪裡、靜態註冊 |
| `tnsnames.ora` | 用戶端（伺服器做 DB link 時也算用戶端） | 別名對照 |
| `sqlnet.ora` | 兩端 | 命名順序、加密、逾時 |

預設在 `$ORACLE_HOME/network/admin`，設定 `TNS_ADMIN` 後改用該目錄。

### Dedicated 與 Shared

比喻：dedicated 像專屬服務員，shared 像餐廳叫號，幾位服務員輪流處理所有客人。

| | Dedicated（預設） | Shared |
|---|---|---|
| 程序數 | 等於連線數 | 少量固定 |
| 適合 | 一般情況、批次、連線池 | 大量連線但多數閒置 |
| 不適合 | 數千條直接連線 | 長時間查詢、大量資料處理 |
| 管理操作 | 可以 | **不能**用來 STARTUP、SHUTDOWN |

現代應用程式多半已使用連線池，shared server 需求減少，但它仍是課程的獨立單元。

## 4. 運作原理

### Shared server 流程

1. Listener 把連線交給負載較輕的 dispatcher。
2. Dispatcher 把請求放入**共用**的 request queue。
3. 任一閒置的 shared server（`S000`）取出執行。
4. 結果放入該 dispatcher 專屬的 response queue。
5. Dispatcher 回傳給用戶端。

因為同一個 session 的下一次呼叫可能由不同 shared server 處理，session 狀態（UGA）必須放在 SGA，建議配置 large pool。

## 5. 架構圖

```mermaid
flowchart LR
    subgraph Dedicated
        A1["Client 1"] --> B1["Server Process 1"]
        A2["Client 2"] --> B2["Server Process 2"]
    end
    subgraph Shared
        C1["Client 1"] --> D["Dispatcher D000"]
        C2["Client 2"] --> D
        C3["Client 3"] --> D
        D --> Q1["Request Queue<br/>（SGA）"]
        Q1 --> S0["Shared Server S000"]
        Q1 --> S1["Shared Server S001"]
        S0 --> Q2["Response Queue"]
        S1 --> Q2
        Q2 --> D
    end
```

## 6. 實際操作

### 6-1 撰寫 tnsnames.ora

> **[環境異動]** 執行身分：`OS 使用者 oracle`

```bash
mkdir -p /tmp/lab/tns
cat > /tmp/lab/tns/tnsnames.ora <<'EOF'
LABPDB =
  (DESCRIPTION =
    (CONNECT_TIMEOUT = 5)(RETRY_COUNT = 2)
    (ADDRESS = (PROTOCOL = TCP)(HOST = localhost)(PORT = 1521))
    (CONNECT_DATA =
      (SERVER = DEDICATED)
      (SERVICE_NAME = freepdb1)))
EOF
echo 'NAMES.DIRECTORY_PATH = (TNSNAMES, EZCONNECT)' > /tmp/lab/tns/sqlnet.ora
export TNS_ADMIN=/tmp/lab/tns
tnsping LABPDB
echo "SELECT USER, SYS_CONTEXT('USERENV','SERVICE_NAME') svc FROM dual;" | sqlplus -s lab/Lab_Only_1234@LABPDB | cut -c1-40
```

執行結果（實測）：

```text
TNS Ping Utility for Linux: Version 23.26.4.0.0 - Production on 31-DEC-2026 03:13:31

Copyright (c) 1997, 2026, Oracle.  All rights reserved.

Used parameter files:
/tmp/lab/tns/sqlnet.ora

Used TNSNAMES adapter to resolve the alias
Attempting to contact (DESCRIPTION = (CONNECT_TIMEOUT = 5)(RETRY_COUNT = 2) (ADDRESS = (PROTOCOL = TCP)(HOST = localhost)(PORT = 1521)) (CONNECT_DATA = (SERVER = DEDICATED) (SERVICE_NAME = freepdb1)))
OK (0 msec)

USER
----------------------------------------
SVC
----------------------------------------
LAB
freepdb1
```

### 6-2 tnsping 的限制

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
tnsping //localhost:1521/NO_SUCH_SERVICE | tail -1
```

執行結果（實測）：

```text
OK (0 msec)
```

### 6-3 重現四種常見錯誤

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
t() { echo "== $1"; sqlplus -s -L "$1" </dev/null 2>&1 | grep -m1 'ORA-'; }
t 'lab/x@NO_SUCH_ALIAS'
t 'lab/x@//localhost:1599/FREEPDB1'
t 'lab/x@//localhost:1521/NO_SUCH_SERVICE'
t 'lab/x@//localhost:1521/FREEPDB1'
```

執行結果（實測）：

```text
== lab/x@NO_SUCH_ALIAS
ORA-12154: Cannot connect to database. Cannot find alias NO_SUCH_ALIAS in
== lab/x@//localhost:1599/FREEPDB1
ORA-12541: Cannot connect. No listener at host 127.0.0.1 port 1599.
== lab/x@//localhost:1521/NO_SUCH_SERVICE
ORA-12514: Cannot connect to database. Service NO_SUCH_SERVICE is not
== lab/x@//localhost:1521/FREEPDB1
ORA-01017: invalid credential or not authorized; logon denied
```

### 6-4 啟用 shared server

> **[環境異動]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
SHOW PARAMETER dispatchers
ALTER SYSTEM SET dispatchers = '(PROTOCOL=TCP)(DISPATCHERS=2)' SCOPE = MEMORY;
ALTER SYSTEM SET shared_servers = 3 SCOPE = MEMORY;
EXEC DBMS_SESSION.SLEEP(3)
SELECT name, status, ROUND(busy/NULLIF(busy+idle,0)*100, 2) AS busy_pct FROM v$dispatcher;
SELECT name, status, requests FROM v$shared_server;
```

執行結果（實測）：

```text
NAME                                 TYPE        VALUE
------------------------------------ ----------- ------------------------------
dispatchers                          string      (PROTOCOL=TCP)(DISPATCHERS=2)
max_dispatchers                      integer

System altered.

System altered.

PL/SQL procedure successfully completed.

NAME STATUS             BUSY_PCT
---- ---------------- ----------
D000 WAIT                      0
D001 WAIT                    .01

2 rows selected.

NAME STATUS             REQUESTS
---- ---------------- ----------
S000 WAIT(COMMON)             55
S001 WAIT(COMMON)              0
S002 WAIT(COMMON)              0

3 rows selected.
```

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
sleep 3
echo "SELECT server, sid FROM v\$session WHERE sid = SYS_CONTEXT('USERENV','SID');" > /tmp/lab/srv.sql
echo '--- (SERVER=SHARED)'
sqlplus -s "lab/Lab_Only_1234@(DESCRIPTION=(ADDRESS=(PROTOCOL=TCP)(HOST=localhost)(PORT=1521))(CONNECT_DATA=(SERVER=SHARED)(SERVICE_NAME=freepdb1)))" @/tmp/lab/srv.sql </dev/null
echo '--- (SERVER=DEDICATED)'
sqlplus -s "lab/Lab_Only_1234@(DESCRIPTION=(ADDRESS=(PROTOCOL=TCP)(HOST=localhost)(PORT=1521))(CONNECT_DATA=(SERVER=DEDICATED)(SERVICE_NAME=freepdb1)))" @/tmp/lab/srv.sql </dev/null
```

執行結果（實測）：

```text
--- (SERVER=SHARED)

SERVER           SID
--------- ----------
SHARED           223

--- (SERVER=DEDICATED)

SERVER           SID
--------- ----------
DEDICATED        223
```


## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `tnsping 別名 [次數]` | 測試別名解析與 listener 是否回應 |
| `sqlplus -L` | 只嘗試登入一次，腳本必用 |
| `RETRY_COUNT`、`CONNECT_TIMEOUT` | 連線重試次數與逾時秒數 |
| `(SERVER = DEDICATED)` | 強制使用專用伺服器 |
| `dispatchers` | 設定 dispatcher 的協定與數量 |
| `shared_servers` | Shared server 的初始數量，0 表示停用 |

## 8. 執行結果判讀

- **6-2**：不存在的 service 也顯示 `OK`。**`tnsping` 只確認 listener 有回應，不驗證 service、帳號或資料庫狀態。**
- **6-4**：`SERVER` 欄位顯示 `SHARED` 或 `NONE`（閒置中，沒有占用 shared server）與 `DEDICATED`。

### 連線錯誤速查

| 錯誤 | 意思 | 卡在哪 | 先檢查 |
|---|---|---|---|
| ORA-12154 | 無法解析別名 | 用戶端 | `tnsnames.ora` 內容、`TNS_ADMIN`、拼字 |
| ORA-12541 | 沒有 listener | 網路到 listener | Listener 是否啟動、主機與 port |
| ORA-12170 / ORA-12535 | 逾時 | 網路 | 防火牆、路由 |
| ORA-12514 | Listener 不認得 service | Listener | `lsnrctl status`、PDB 是否開啟 |
| ORA-12505 | Listener 不認得 SID | Listener | 是否誤用 SID 連 PDB |
| ORA-01017 | 帳號或密碼錯誤 | 資料庫 | 是否連到正確的 PDB |
| ORA-28000 | 帳號被鎖 | 資料庫 | 見 [Profile](../08-Security/02-Profiles-and-Auditing.md) |
| ORA-01034 | Instance 未啟動 | 資料庫 | `ps`、alert log |
| ORA-01109 | 資料庫未開啟 | 資料庫 | `SHOW PDBS` |

26ai 的錯誤訊息常比 19c 詳細，並附上 `Help:` 連結，但錯誤代碼仍可用來查詢。

## 9. 實務應用

排錯固定由外往內：**名稱解析 → 網路 port → listener → service → 帳號 → 權限**。錯誤代碼已經告訴你卡在哪一層，前面的層次就不用再查。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| `tnsping` OK 就能連線 | 只代表 listener 有回應 |
| `tnsnames.ora` 要改伺服器上的 | 要改發起連線那一端 |
| ORA-01017 一定是密碼錯 | 也常是連到錯的 PDB，那裡沒有這個帳號 |
| Shared server 比較省資源所以比較好 | 長查詢會占住 shared server，讓其他人排隊 |

## 11. 風險與注意事項

- `tnsnames.ora` 括號不成對，可能讓該項與後面的別名都失效。修改前備份。
- 修改 `sqlnet.ora` 的加密或驗證設定會影響所有連線，先在測試環境驗證。
- 用監控工具建立大量 dedicated 連線可能達到 `PROCESSES` 上限（ORA-00020），屆時連 DBA 都難以登入。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「用 easy connect 連」 | `host:port/service` |
| 「12154 就是 TNS 沒解析到」 | 用戶端別名問題 |
| 「管理工作要用 dedicated」 | `(SERVER=DEDICATED)` |

## 13. 重點摘要

- 別名在用戶端解析，service 在 listener 比對，帳號在資料庫驗證。
- `tnsping` 只測到 listener。
- Shared server 適合大量閒置連線，不適合長查詢與管理工作。

## 14. 實作練習

1. 建立含兩個 `ADDRESS` 的別名，第一個使用錯誤的 port，加上 `(FAILOVER=ON)`，確認仍可連線。
2. 逐一製造 ORA-12154、12541、12514、01017，記錄到[排錯紀錄](../18-Troubleshooting/README.md)。

<details><summary>參考答案</summary>

1. 使用 `(ADDRESS_LIST=(FAILOVER=ON)(ADDRESS=...1599)(ADDRESS=...1521))`，用戶端會在第一個失敗後嘗試第二個。

</details>

## 15. 自我測驗

1. （觀念）ORA-12541 與 ORA-12514 分別代表連線走到哪一層？
2. （觀念）Shared server 模式中，為什麼 UGA 要放在 SGA？
3. （情境）同一個別名，A 電腦可以連、B 電腦得到 ORA-12154，問題在哪？
4. （情境）主機重啟後，CDB 與 listener 都正常，應用程式卻得到 ORA-12514，為什麼？

<details><summary>答案與解析</summary>

1. 12541：沒有連到 listener；12514：已連到 listener，但沒有該 service。
2. 每次呼叫可能由不同的 shared server 處理，狀態必須放在大家都能存取的地方。
3. 在 B 電腦：檔案位置、`TNS_ADMIN`、`NAMES.DIRECTORY_PATH` 或檔案內容。
4. PDB 可能停在 MOUNTED，或其 service 未啟動。執行 `SHOW PDBS`，開啟後 `SAVE STATE`。

</details>

## 16. 延伸閱讀

- [Database Net Services Administrator's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/netag/index.html)：Configuring Naming Methods、Configuring Shared Server
- [Oracle 錯誤代碼查詢](https://docs.oracle.com/en/error-help/db/)

---

上一章：[Oracle Net 與 Listener](01-Oracle-Net-and-Listener.md) ｜ [回首頁](../README.md) ｜ 下一章：[使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md)

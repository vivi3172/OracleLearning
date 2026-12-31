# Oracle Net 與 Listener

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P0** | 90 分鐘 | 7、9 | 需要 |

**先備章節**：[Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md)、[Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 完整描述一條遠端連線如何建立，listener 在其中扮演什麼角色。
- 徹底分清 SID、service name、TNS alias。
- 分辨動態註冊與靜態註冊，看懂 `lsnrctl status` 的 `READY` 與 `UNKNOWN`。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| Oracle Net | — | 負責用戶端與伺服器連線的網路層 |
| Listener | 監聽器 | 在伺服器上等待連線要求的獨立程式 |
| Service name | 服務名稱 | 資料庫**對外提供的服務**名稱 |
| SID | System Identifier | Instance 的名稱 |
| TNS | Transparent Network Substrate | Oracle Net 底層通訊技術，常出現在錯誤代碼與檔名 |
| TNS alias（net service name） | 連線別名 | 用戶端 `tnsnames.ora` 裡的簡稱 |
| Connect descriptor | 連線描述 | 完整的主機、port、service 資訊 |
| Dynamic registration | 動態註冊 | LREG 自動向 listener 登記服務 |
| Static registration | 靜態註冊 | 手動寫在 `listener.ora` |
| Handler | 處理者 | 實際服務連線的 dedicated server 或 dispatcher |
| EZConnect | Easy Connect | 直接寫 `主機:port/service`，不需設定檔 |

## 3. 基本觀念

Listener 像公司總機：你打電話進來說要找哪個部門（service name），總機轉接後就**離開這通電話**。所以：

- Listener 停止，**已建立的連線不受影響**，只是新連線進不來。
- Listener 正常，不代表資料庫是開啟的。

### 三個名稱

| | 是什麼 | 在哪裡定義 | 誰用 |
|---|---|---|---|
| SID | Instance 名稱 | 啟動時的 `ORACLE_SID` | 本機連線、靜態註冊 |
| Service name | 服務名稱 | 資料庫自動產生或 `DBMS_SERVICE` 建立 | 遠端連線，**PDB 必須用它** |
| TNS alias | 用戶端簡稱 | 用戶端 `tnsnames.ora` | 使用者輸入 |

例如 `sqlplus hr@PROD`：`PROD` 是 alias，由用戶端查出「主機 A、port 1521、service `hr.example.com`」，再送給 listener。別名叫什麼與伺服器完全無關。

## 4. 運作原理

### 連線建立過程（dedicated server）

1. 用戶端解析 alias，得到主機、port、service name。
2. 連到 listener 的 port。
3. Listener 查已登記的服務，找不到得到 ORA-12514。
4. Listener 產生一個 server process 並把連線交給它。
5. Server process 驗證帳號密碼，建立 session。

### 動態註冊

LREG 依 `LOCAL_LISTENER` 參數找到 listener，登記服務與負載資訊。參數未設定時，使用預設的主機與 port 1521。listener 重啟後要等 LREG 下次註冊（最多約 60 秒），可用 `ALTER SYSTEM REGISTER;` 立即觸發。

### 靜態註冊

| | 動態 | 靜態 |
|---|---|---|
| 設定位置 | 不用設定 | `listener.ora` 的 `SID_LIST_LISTENER` |
| Listener 知道資料庫是否存活 | 知道 | 不知道 |
| `lsnrctl` 顯示 | `READY`、`BLOCKED`、`RESTRICTED` | `UNKNOWN` |
| 使用時機 | 日常 | Instance 關閉或 NOMOUNT 時仍需遠端以 SYSDBA 連入，例如 RMAN `DUPLICATE`、Data Guard 建置 |

`UNKNOWN` 是**正常**的，意思是 listener 沒有收到 instance 回報，無法確認狀態。

## 5. 流程圖

```mermaid
sequenceDiagram
    participant C as Client
    participant T as tnsnames.ora
    participant L as Listener :1521
    participant I as Instance（LREG）
    participant S as Server Process
    I->>L: 註冊 service freepdb1
    C->>T: 解析 alias
    T-->>C: host、port、service name
    C->>L: 我要連 freepdb1
    L->>S: 產生 server process 並交接
    S-->>C: 驗證帳號，建立 session
    Note over L: 之後不再參與這條連線
```

## 6. 實際操作

### 6-1 Listener 狀態

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
lsnrctl status
```

執行結果（實測）：

```text
LSNRCTL for Linux: Version 23.26.4.0.0 - Production on 31-DEC-2026 03:11:15

Copyright (c) 1991, 2026, Oracle.  All rights reserved.

Connecting to (DESCRIPTION=(ADDRESS=(PROTOCOL=TCP)(HOST=0.0.0.0)(PORT=1521)))
STATUS of the LISTENER
------------------------
Alias                     LISTENER
Version                   TNSLSNR for Linux: Version 23.26.4.0.0 - Production
Start Date                31-DEC-2026 02:53:08
Uptime                    0 days 0 hr. 18 min. 7 sec
Trace Level               off
Security                  ON: Local OS Authentication
SNMP                      OFF
Default Service           FREE
Listener Parameter File   /opt/oracle/product/26ai/dbhomeFree/network/admin/listener.ora
Listener Log File         /opt/oracle/diag/tnslsnr/oralab/listener/alert/log.xml
Listening Endpoints Summary...
  (DESCRIPTION=(ADDRESS=(PROTOCOL=tcp)(HOST=0.0.0.0)(PORT=1521)))
  (DESCRIPTION=(ADDRESS=(PROTOCOL=ipc)(KEY=EXTPROC1521)))
Services Summary...
Service "5e1706e2311507e3e0630b00580ada81" has 1 instance(s).
  Instance "FREE", status READY, has 1 handler(s) for this service...
Service "FREE" has 1 instance(s).
  Instance "FREE", status READY, has 1 handler(s) for this service...
Service "FREEXDB" has 1 instance(s).
  Instance "FREE", status READY, has 1 handler(s) for this service...
Service "freepdb1" has 1 instance(s).
  Instance "FREE", status READY, has 1 handler(s) for this service...
The command completed successfully
```

### 6-2 資料庫端的服務清單

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
COL name FORMAT a20
COL network_name FORMAT a20
COL pdb FORMAT a10
SELECT name, network_name, pdb FROM cdb_services WHERE network_name IS NOT NULL;
SHOW PARAMETER local_listener
```

執行結果（實測）：

```text
NAME                 NETWORK_NAME         PDB
-------------------- -------------------- ----------
freeXDB              freeXDB              CDB$ROOT
free                 free                 CDB$ROOT
FREEPDB1             FREEPDB1             FREEPDB1

3 rows selected.

NAME                                 TYPE        VALUE
------------------------------------ ----------- ------------------------------
local_listener                       string
```

### 6-3 重新註冊

> **[環境異動]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
ALTER SYSTEM REGISTER;
```

執行結果（實測）：

```text
System altered.
```

### 6-4 Listener 停止時，既有連線與新連線的差別

> **[高風險操作]** 執行身分：`OS 使用者 oracle`

```bash
CONN='lab/Lab_Only_1234@//localhost/FREEPDB1'
( sleep 5; echo "SELECT 'old session still works' AS msg FROM dual;" ) | sqlplus -s $CONN > /tmp/lab/old.log &
sleep 2
lsnrctl stop | tail -1
sqlplus -s -L $CONN </dev/null 2>&1 | grep ORA-
wait; cat /tmp/lab/old.log
lsnrctl start | tail -1
echo "ALTER SYSTEM REGISTER;" | sqlplus -s / as sysdba
```

執行結果（實測）：

```text
The command completed successfully
ORA-12541: Cannot connect. No listener at host 127.0.0.1 port 1521.

MSG
-----------------------
old session still works

The command completed successfully

System altered.
```

### 6-5 建立自訂 service

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
EXEC DBMS_SERVICE.CREATE_SERVICE('hr_app', 'hr_app')
EXEC DBMS_SERVICE.START_SERVICE('hr_app')
SELECT name FROM v$active_services ORDER BY 1;
EXEC DBMS_SERVICE.STOP_SERVICE('hr_app')
EXEC DBMS_SERVICE.DELETE_SERVICE('hr_app')
```

執行結果（實測）：

```text
PL/SQL procedure successfully completed.

PL/SQL procedure successfully completed.

NAME
----------------------------------------------------------------
freepdb1
hr_app

2 rows selected.

PL/SQL procedure successfully completed.

PL/SQL procedure successfully completed.
```

### 6-6 靜態註冊設定範例

```text
# $ORACLE_HOME/network/admin/listener.ora
LISTENER =
  (DESCRIPTION_LIST =
    (DESCRIPTION = (ADDRESS = (PROTOCOL = TCP)(HOST = dbhost)(PORT = 1521))))

SID_LIST_LISTENER =
  (SID_LIST =
    (SID_DESC =
      (GLOBAL_DBNAME = ORCL_DGMGRL)
      (ORACLE_HOME = /u01/app/oracle/product/19.0.0/dbhome_1)
      (SID_NAME = ORCL)))
```

修改後執行 `lsnrctl reload`，不需要停止 listener。

## 7. 指令解析

| 指令 | 說明 |
|---|---|
| `lsnrctl status [名稱]` | 摘要。預設名稱為 `LISTENER` |
| `lsnrctl services` | 更詳細，含每個 handler 已建立的連線數 |
| `lsnrctl reload` | 重新讀取 `listener.ora`，不中斷服務 |
| `lsnrctl stop` / `start` | 停止／啟動，停止期間無法建立新連線 |
| `ALTER SYSTEM REGISTER` | 立即觸發註冊，安全但仍屬異動類指令 |

## 8. 執行結果判讀

- **6-1**：重點看三處：`Listening Endpoints`（聽哪個 IP 與 port）、`Listener Log File`（log 位置）、`Services Summary`（有哪些服務）。`freepdb1` 的 `READY` 表示可以連線。以 32 位十六進位命名的服務是 PDB 的 GUID，`FREEXDB` 供 XML DB 使用，都屬正常。
- **6-4**：新連線得到 ORA-12541（no listener），既有 session 仍能執行查詢。這證明 listener 只負責「接線」。

## 9. 實務應用

- 為不同應用建立不同 service，就能分別監控與分流。RAC 與 Data Guard 也依賴 service 做連線切換。
- 變更 IP 或 port 後，要同步修改 `listener.ora`、`LOCAL_LISTENER` 與用戶端設定。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| Listener 停掉，所有使用者會斷線 | 既有連線不受影響 |
| `UNKNOWN` 表示有問題 | 只是靜態註冊 |
| Service name 等於資料庫名稱 | 預設相同，但可以有很多個 service |
| PDB 可以用 SID 連線 | SID 對應 CDB，連 PDB 必須用 service name |
| 每個 PDB 要一個 listener | 一個 listener 可服務多個資料庫與 PDB |

## 11. 風險與注意事項

- 停止 listener 會影響新連線，正式環境需要維護窗口。改設定優先使用 `reload`。
- 不要把 listener 直接暴露在公開網路。
- 26ai 文件指出 `SERVICE_NAMES` 參數已 deprecated，應改用 `DBMS_SERVICE` 或 `SRVCTL` 管理服務。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「service 有沒有 register 上來」 | `lsnrctl status` 是否看得到 |
| 「lsnr reload 一下」 | 重新載入設定 |
| 「listener 不認得這個 service」 | ORA-12514 |

## 13. 重點摘要

- Listener 只負責接線。
- SID 是 instance，service name 是服務，alias 是用戶端簡稱。
- LREG 負責動態註冊；`UNKNOWN` 代表靜態註冊。

## 14. 實作練習

1. 停止並啟動 listener，每 5 秒執行 `lsnrctl status`，觀察服務多久後重新出現。
2. 建立 service `report_svc`，用 EZConnect 連線並查 `SYS_CONTEXT('USERENV','SERVICE_NAME')`。

## 15. 自我測驗

1. （觀念）SID 與 service name 的差別？
2. （觀念）為什麼 RMAN `DUPLICATE` 常需要靜態註冊？
3. （情境）重啟 listener 後立刻連線得到 ORA-12514，一分鐘後正常，為什麼？

<details><summary>答案與解析</summary>

1. SID 識別 instance；service name 識別對外提供的服務，一個 instance 可有多個。
2. 目標 instance 處於 NOMOUNT 甚至關閉，動態註冊的服務不可用，必須由 listener 靜態得知該 instance。
3. LREG 尚未重新註冊。可用 `ALTER SYSTEM REGISTER` 加速。

</details>

## 16. 延伸閱讀

- [Database Net Services Administrator's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/netag/index.html)
- [Net Services Administrator's Guide (19c)](https://docs.oracle.com/en/database/oracle/oracle-database/19/netag/index.html)

---

上一章：[ASM、OMF 與 FRA](../06-Storage/03-ASM-OMF-FRA.md) ｜ [回首頁](../README.md) ｜ 下一章：[命名方法、Shared Server 與連線排錯](02-Naming-SharedServer-Troubleshooting.md)

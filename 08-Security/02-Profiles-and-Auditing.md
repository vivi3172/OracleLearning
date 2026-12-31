# Profile、資源限制與稽核

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P1** | 75 分鐘 | 20、21 | 需要 |

**先備章節**：[使用者、權限與角色](01-Users-Privileges-Roles.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 用 profile 設定密碼政策與資源限制，並知道 `RESOURCE_LIMIT` 的作用範圍。
- 處理帳號鎖定與密碼過期。
- 說明 unified auditing，並建立、啟用、查詢稽核政策。
- 對應課程單元「設定使用者資源限制」「實施資料庫稽核」。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| Profile | 設定檔 | 一組密碼與資源限制，指派給使用者 |
| Password verify function | 密碼檢查函數 | 檢查複雜度的 PL/SQL 函數 |
| Account lock | 帳號鎖定 | 失敗次數過多或人工鎖定 |
| Grace time | 寬限期 | 密碼過期後仍可登入並被提醒的天數 |
| Resource Manager | 資源管理員 | 依群組分配 CPU 等資源 |
| Auditing | 稽核 | 記錄誰在什麼時候做了什麼 |
| Unified auditing | 統一稽核 | 12c 引入，把各類稽核集中到一處 |
| Traditional auditing | 傳統稽核 | 舊方式，23ai 起停止支援 |
| FGA | Fine-Grained Auditing | 細緻稽核，可依欄位或條件觸發 |

## 3. 基本觀念

### Profile 與 Resource Manager

| | Profile | Resource Manager |
|---|---|---|
| 作用 | 對單一 session 或使用者設**硬上限** | 在群組間**分配比例** |
| 超過時 | 中斷敘述或 session | 排隊或降低優先順序 |
| 密碼政策 | 有 | 沒有 |
| 版本 | 所有版本 | Enterprise Edition |

### 為什麼要稽核

權限管理回答「誰**可以**做什麼」，稽核回答「誰**做了**什麼」。即使是合法授權的 DBA，也需要留下紀錄。

## 4. 運作原理

### Profile 生效規則

- 每個使用者只有一個 profile，沒指定就是 `DEFAULT`。
- **密碼相關限制永遠生效**。
- **資源相關限制**（如 `SESSIONS_PER_USER`、`IDLE_TIME`）需要 `RESOURCE_LIMIT=TRUE`。12.1.0.2 起預設就是 `TRUE`，但較早建立或升級的資料庫可能是 `FALSE`。

### Unified auditing

1. `CREATE AUDIT POLICY` 定義要稽核什麼，此時**尚未生效**。
2. `AUDIT POLICY` 啟用，可以限定使用者與成功或失敗。
3. 紀錄寫入 `AUDSYS` schema，透過 `UNIFIED_AUDIT_TRAIL` 查詢。

| 版本 | 傳統稽核 | Unified auditing |
|---|---|---|
| 19c | 可用，預設為 mixed mode | 可用 |
| 21c | Deprecated | 建議使用 |
| 23ai／26ai | **Desupported** | 唯一支援的方式 |

所以網路上常見的 `AUDIT SELECT TABLE BY hr;` 與 `AUDIT_TRAIL` 參數屬於舊方式。

## 5. 流程圖

```mermaid
flowchart LR
    A["CREATE AUDIT POLICY<br/>定義動作"] --> B["AUDIT POLICY ... BY user<br/>啟用"]
    B --> C["使用者執行動作"]
    C --> D{"符合政策？"}
    D -- 是 --> E["寫入 AUDSYS<br/>UNIFIED_AUDIT_TRAIL"]
    D -- 否 --> F["不記錄"]
    E --> G["DBMS_AUDIT_MGMT<br/>定期清理"]
```

## 6. 實際操作

### 6-1 查看 DEFAULT profile

> **[唯讀查詢]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
COL limit FORMAT a20
SELECT resource_name, resource_type, limit FROM dba_profiles
WHERE  profile = 'DEFAULT' ORDER BY resource_type, resource_name;
SHOW PARAMETER resource_limit
```

執行結果（實測）：

```text
RESOURCE_NAME                    RESOURCE LIMIT
-------------------------------- -------- --------------------
COMPOSITE_LIMIT                  KERNEL   UNLIMITED
CONNECT_TIME                     KERNEL   UNLIMITED
CPU_PER_CALL                     KERNEL   UNLIMITED
CPU_PER_SESSION                  KERNEL   UNLIMITED
IDLE_TIME                        KERNEL   UNLIMITED
LOGICAL_READS_PER_CALL           KERNEL   UNLIMITED
LOGICAL_READS_PER_SESSION        KERNEL   UNLIMITED
PRIVATE_SGA                      KERNEL   UNLIMITED
SESSIONS_PER_USER                KERNEL   UNLIMITED
FAILED_LOGIN_ATTEMPTS            PASSWORD 10
INACTIVE_ACCOUNT_TIME            PASSWORD 365
PASSWORD_GRACE_TIME              PASSWORD 7
PASSWORD_LIFE_TIME               PASSWORD 180
PASSWORD_LOCK_TIME               PASSWORD 1
PASSWORD_REUSE_MAX               PASSWORD UNLIMITED
PASSWORD_REUSE_TIME              PASSWORD UNLIMITED
PASSWORD_ROLLOVER_TIME           PASSWORD 0
PASSWORD_VERIFY_FUNCTION         PASSWORD NULL

18 rows selected.

NAME                                 TYPE        VALUE
------------------------------------ ----------- ------------------------------
resource_limit                       boolean     TRUE
```

### 6-2 建立 profile 並觸發帳號鎖定

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
CREATE PROFILE app_profile LIMIT
  FAILED_LOGIN_ATTEMPTS 3
  PASSWORD_LOCK_TIME    1
  PASSWORD_LIFE_TIME    90
  PASSWORD_REUSE_MAX    5
  PASSWORD_REUSE_TIME   365
  SESSIONS_PER_USER     2
  IDLE_TIME             30;
ALTER USER app_user PROFILE app_profile;
```

執行結果（實測）：

```text
Profile created.

User altered.
```

> **[環境異動]** 執行身分：`OS 使用者 oracle`

```bash
for i in 1 2 3 4; do
  sqlplus -s -L 'app_user/wrong@//localhost/FREEPDB1' </dev/null 2>&1 | grep -m1 ORA-
done
```

執行結果（實測）：

```text
ORA-01017: invalid credential or not authorized; logon denied
ORA-01017: invalid credential or not authorized; logon denied
ORA-01017: invalid credential or not authorized; logon denied
ORA-28000: The account is locked; login denied.
```

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
SELECT username, account_status, lock_date, expiry_date, profile FROM dba_users WHERE username = 'APP_USER';
ALTER USER app_user ACCOUNT UNLOCK;
SELECT username, account_status FROM dba_users WHERE username = 'APP_USER';
```

執行結果（實測）：

```text
USERNAME       ACCOUNT_STATUS                   LOCK_DATE          EXPIRY_DATE        PROFILE
-------------- -------------------------------- ------------------ ------------------ --------------
APP_USER       LOCKED(TIMED)                    31-DEC-26          31-MAR-27          APP_PROFILE

1 row selected.

User altered.

USERNAME       ACCOUNT_STATUS
-------------- --------------------------------
APP_USER       OPEN

1 row selected.
```

### 6-3 SESSIONS_PER_USER 生效

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
C='app_user/Lab_Only_1234@//localhost/FREEPDB1'
(sleep 3 | sqlplus -s $C >/dev/null) & (sleep 3 | sqlplus -s $C >/dev/null) &
sleep 1
sqlplus -s -L $C </dev/null 2>&1 | grep -m1 ORA-
wait
```

執行結果（實測）：

```text
ORA-02391: exceeded simultaneous SESSIONS_PER_USER limit
```

### 6-4 建立並啟用稽核政策

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
CREATE AUDIT POLICY pol_orders_dml ACTIONS UPDATE ON lab.orders, DELETE ON lab.orders;
AUDIT POLICY pol_orders_dml BY app_user;
CREATE AUDIT POLICY pol_priv_change ACTIONS CREATE USER, DROP USER, GRANT, REVOKE;
AUDIT POLICY pol_priv_change;
COL policy_name FORMAT a26
COL entity_name FORMAT a12
SELECT policy_name, enabled_option, entity_name, success, failure FROM audit_unified_enabled_policies;
```

執行結果（實測）：

```text
Audit policy created.

Audit succeeded.

Audit policy created.

Audit succeeded.

POLICY_NAME                ENABLED_OPTION  ENTITY_NAME  SUC FAI
-------------------------- --------------- ------------ --- ---
POL_ORDERS_DML             BY USER         APP_USER     YES YES
ORA_SECURECONFIG           BY USER         ALL USERS    YES YES
ORA_LOGIN_LOGOUT           BY USER         ALL USERS    NO  YES
ORA$DICTIONARY_SENS_COL_AC BY USER         ALL USERS    YES YES
CESS

ORA$DICTIONARY_SNET_RPC_AC BY USER         ALL USERS    YES YES
CESS

ORA_DV_SCHEMA_CHANGES      BY USER         ALL USERS    YES YES
ORA_DV_DEFAULT_PROTECTION  BY USER         ALL USERS    YES YES
POL_PRIV_CHANGE            BY USER         ALL USERS    YES YES

8 rows selected.
```

> **[環境異動]** 執行身分：`APP_USER @ FREEPDB1`

```sql
UPDATE lab.orders SET amount = amount WHERE order_id = 1;
ROLLBACK;
```

執行結果（實測）：

```text
1 row updated.

Rollback complete.
```

### 6-5 查詢稽核紀錄

> **[唯讀查詢]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
COL dbusername FORMAT a10
COL action_name FORMAT a10
COL object_name FORMAT a10
COL sql_text FORMAT a58
COL ts FORMAT a9
SELECT TO_CHAR(event_timestamp, 'HH24:MI:SS') ts, dbusername, action_name, object_name, return_code, sql_text
FROM   unified_audit_trail
WHERE  unified_audit_policies = 'POL_ORDERS_DML' ORDER BY event_timestamp DESC;
```

執行結果（實測）：

```text
TS        DBUSERNAME ACTION_NAM OBJECT_NAM RETURN_CODE SQL_TEXT
--------- ---------- ---------- ---------- ----------- ----------------------------------------------------------
03:13:49  APP_USER   UPDATE     ORDERS               0 UPDATE lab.orders SET amount = amount WHERE order_id = 1

03:11:36  APP_USER   UPDATE     ORDERS               0 UPDATE lab.orders SET amount = amount WHERE order_id = 1

2 rows selected.
```

### 6-6 停用與清除

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
NOAUDIT POLICY pol_orders_dml BY app_user;
NOAUDIT POLICY pol_priv_change;
DROP AUDIT POLICY pol_orders_dml;
DROP AUDIT POLICY pol_priv_change;
```

執行結果（實測）：

```text
Noaudit succeeded.

Noaudit succeeded.

Audit Policy dropped.

Audit Policy dropped.
```


## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `PASSWORD_LOCK_TIME 1` | 鎖定 1 天後自動解除。可用 `1/24` 表示一小時 |
| `PASSWORD_REUSE_MAX` 與 `PASSWORD_REUSE_TIME` | 兩者要一起設定才有實際效果 |
| `ACCOUNT UNLOCK` | 解鎖，不會變更密碼 |
| `AUDIT POLICY ... BY` / `EXCEPT` | 只稽核／排除指定使用者 |
| `WHENEVER NOT SUCCESSFUL` | 只記錄失敗的動作 |
| `DBMS_AUDIT_MGMT` | 設定保留與清理稽核資料 |

## 8. 執行結果判讀

- **6-2**：前三次是 ORA-01017，之後變成 ORA-28000。`ACCOUNT_STATUS` 為 `LOCKED(TIMED)`，表示會自動解鎖；人工鎖定則顯示 `LOCKED`。
- **6-3**：第三個連線得到 ORA-02391。
- **6-5**：即使交易被 `ROLLBACK`，**稽核紀錄仍然存在**，因為稽核寫入獨立於使用者交易。`RETURN_CODE=0` 表示成功，其他值是 ORA 錯誤代碼。

## 9. 實務應用

- 應用程式帳號密碼到期會造成服務中斷。先規劃更換流程，再決定政策。19c 起可用 `PASSWORD_ROLLOVER_TIME` 讓新舊密碼短時間並存。
- 稽核重點：權限異動、登入失敗、敏感表存取、DBA 對業務資料的存取。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| 帳號一直被鎖就調高失敗次數 | 先查是哪台主機使用舊密碼重試，查 `UNIFIED_AUDIT_TRAIL` 的 `USERHOST` |
| 建立 policy 就開始稽核 | 還要 `AUDIT POLICY` 啟用 |
| 稽核越多越好 | 會占用 SYSAUX 並影響效能，也難以分析 |
| Oracle Profile 就是 Linux profile | 完全不同的東西 |

## 11. 風險與注意事項

- 修改 `DEFAULT` profile 會影響所有未指定的使用者，包含系統帳號。應建立專用 profile。
- 稽核資料預設在 SYSAUX，需規劃清理或移到獨立 tablespace。清除稽核資料屬高風險操作，須符合組織保存規定。
- `SYS` 等帳號鎖定或到期策略要特別謹慎，避免 DBA 無法登入。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「account status 是 expired」 | 密碼過期 |
| 「unified audit trail」 | 統一稽核紀錄的查詢 view |
| 「policy 要 enable」 | 執行 `AUDIT POLICY` |

## 13. 重點摘要

- Profile 負責密碼與單一 session 限制。
- 稽核兩步驟：建立政策、啟用政策。
- 23ai 起只支援 unified auditing。

## 14. 實作練習

1. 建立政策，只記錄登入失敗：`CREATE AUDIT POLICY p ACTIONS LOGON;`，再以 `WHENEVER NOT SUCCESSFUL` 啟用並驗證。
2. 找出 30 天內密碼到期的帳號。

<details><summary>參考答案</summary>

2. `SELECT username, expiry_date FROM dba_users WHERE account_status='OPEN' AND expiry_date < SYSDATE + 30;`

</details>

## 15. 自我測驗

1. （觀念）`LOCKED` 與 `LOCKED(TIMED)` 的差別？
2. （觀念）使用者 `UPDATE` 後 `ROLLBACK`，稽核紀錄會消失嗎？
3. （情境）從 19c 升級到 26ai，原本使用 `AUDIT_TRAIL=DB`，需要做什麼？

<details><summary>答案與解析</summary>

1. 前者為人工鎖定，必須手動解除；後者因登入失敗，到期後自動解除。
2. 不會。
3. 傳統稽核已停止支援，要把稽核需求改寫成 unified audit policy，並調整保留與清理流程，升級前先完成。

</details>

## 16. 延伸閱讀

- [Security Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/dbseg/index.html)：Configuring Auditing、Configuring Authentication
- [Database Upgrade Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/upgrd/index.html)：停止支援項目清單

---

上一章：[使用者、權限與角色](01-Users-Privileges-Roles.md) ｜ [回首頁](../README.md) ｜ 下一章：[資料庫物件](../09-Database-Objects/01-Schema-Objects.md)

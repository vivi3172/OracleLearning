# 交易、鎖定與讀取一致性

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P0** | 90 分鐘 | 17 | 需要 |

**先備章節**：[Oracle SQL 基礎](01-SQL-Fundamentals.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 說明 Oracle 交易何時開始、何時結束，以及 implicit commit 的時機。
- 解釋 Oracle 為什麼「讀不擋寫、寫不擋讀」。
- 分辨 lock、blocking、deadlock，並能找出誰擋住誰。
- 理解 ORA-01555 的成因，銜接課程的「管理還原資料」單元。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| Transaction | 交易 | 一組必須全部成功或全部取消的異動 |
| ACID | 原子性、一致性、隔離性、持久性 | 交易的四個特性 |
| `COMMIT` / `ROLLBACK` | 提交／回復 | 確認異動／取消異動 |
| `SAVEPOINT` | 儲存點 | 交易中的標記，可以只回復到這裡 |
| Implicit commit | 隱含提交 | 你沒有下 `COMMIT`，系統替你提交 |
| Read consistency | 讀取一致性 | 查詢看到的資料，都屬於同一個時間點 |
| MVCC | Multiversion Concurrency Control | 同一筆資料保留多個版本，供不同時間點的查詢使用 |
| SCN | System Change Number | 資料庫內部的邏輯時鐘 |
| TX lock | 交易鎖 | 一個交易一個，用來保護它修改的列 |
| TM lock | 表層 DML 鎖 | 防止別人在你異動時改變表結構 |
| ITL | Interested Transaction List | Data block 標頭裡的交易登記欄位 |
| Blocking / Deadlock | 阻擋／死結 | 單向等待／互相等待 |

## 3. 基本觀念

### 交易的起訖

Oracle **沒有 `BEGIN TRAN`**。第一句 DML 自動開始交易，直到 `COMMIT`、`ROLLBACK`、DDL 或斷線才結束。

| 情境 | Oracle | MSSQL 預設 |
|---|---|---|
| 執行一句 `UPDATE` | 尚未提交，別人看不到 | 自動提交 |
| 執行 DDL | 前後各提交一次 | DDL 可以放在交易內 rollback |
| 查詢被修改中的資料 | 看到舊版本，不等待 | 等待（未啟用 RCSI 時） |

SQL*Plus 正常 `EXIT` 時預設會 COMMIT（`SET EXITCOMMIT ON`），異常斷線則由系統 rollback。其他工具行為不一，Toad 有自動提交選項，操作前要確認。

### 為什麼 Oracle 讀寫互不阻擋

修改資料前，Oracle 把舊值寫入 **undo**。別的 session 查到「比自己開始時間更新」的資料時，就用 undo 還原出當時的版本。代價是必須保留足夠的 undo，不夠就會出現 ORA-01555。

## 4. 運作原理

### 一致性讀取

1. 查詢開始時記下目前 SCN，假設是 1000。
2. 讀到某個 block，發現它在 SCN 1005 被改過，或有未提交的交易。
3. 依 block 標頭 ITL 找到對應的 undo，在 Buffer Cache 裡建立一份 **CR（Consistent Read）複本**，套用 undo 直到回到 SCN 1000 的樣子。
4. 若所需 undo 已被覆寫，回報 ORA-01555 snapshot too old。

預設隔離層級 `READ COMMITTED` 提供**敘述層級**一致性；`SERIALIZABLE` 與 `READ ONLY` 提供**交易層級**一致性。Oracle 沒有 `READ UNCOMMITTED`，不會髒讀。

### 鎖存在哪裡

Oracle 的列鎖資訊**寫在 data block 裡**，沒有集中管理的列鎖清單。所以鎖一百萬列也不會耗盡鎖資源，**沒有 lock escalation**。MSSQL 則可能把大量列鎖升級成表鎖。

### Deadlock

A 等 B、B 又等 A。Oracle 自動偵測，讓其中一個 session 收到 ORA-00060，並且**只回復那一句敘述**，不是整個交易。應用程式應自行 ROLLBACK 後重試。MSSQL 則會回復犧牲者的整個交易。

## 5. 流程圖

```mermaid
sequenceDiagram
    participant A as Session A
    participant DB as Data block 與 Undo
    participant B as Session B
    A->>DB: UPDATE balance 1000 改成 900
    Note over DB: 舊值 1000 寫入 undo，列被鎖定
    B->>DB: SELECT balance
    DB-->>B: 1000（由 undo 還原，不等待）
    B->>DB: UPDATE 同一列
    Note over B: 等待 TX lock（blocking）
    A->>DB: COMMIT
    DB-->>B: 取得鎖，繼續執行
```

## 6. 實際操作

### 6-1 SAVEPOINT 與部分回復

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
SELECT balance FROM accounts WHERE acct_id = 1;
UPDATE accounts SET balance = balance - 100 WHERE acct_id = 1;
SAVEPOINT after_debit;
UPDATE accounts SET balance = 0 WHERE acct_id = 1;
ROLLBACK TO after_debit;
SELECT balance FROM accounts WHERE acct_id = 1;
ROLLBACK;
```

執行結果（實測）：

```text
   BALANCE
----------
      1000

1 row selected.

1 row updated.

Savepoint created.

1 row updated.

Rollback complete.

   BALANCE
----------
       900

1 row selected.

Rollback complete.
```

### 6-2 DDL 造成的 implicit commit

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
UPDATE accounts SET owner = 'CHANGED' WHERE acct_id = 2;
CREATE TABLE tmp_ddl (x NUMBER);
ROLLBACK;
SELECT owner FROM accounts WHERE acct_id = 2;
```

執行結果（實測）：

```text
1 row updated.

Table created.

Rollback complete.

OWNER
--------------------
CHANGED

1 row selected.
```


### 6-3 兩個 session：讀不等待，寫會等待

下面用一個 shell 腳本模擬兩個 session。Session A 修改後停留 8 秒不提交，期間由 Session B 查詢，再由 DBA 查出阻擋關係。

> **[環境異動]** 執行身分：`OS 使用者 oracle`

```bash
CONN='lab/Lab_Only_1234@//localhost/FREEPDB1'
# Session A：更新後不提交，停 8 秒再 rollback
( echo "UPDATE accounts SET balance = 1 WHERE acct_id = 1;"; sleep 8; echo "ROLLBACK;" ) \
  | sqlplus -s $CONN > /tmp/lab/a.log &
sleep 2
echo "--- Session B 查詢（不等待，看到舊值）"
echo "SELECT balance FROM accounts WHERE acct_id = 1;" | sqlplus -s $CONN
# Session B：更新同一列，會被擋住
( echo "UPDATE accounts SET balance = 2 WHERE acct_id = 1;"; echo "ROLLBACK;" ) \
  | sqlplus -s $CONN > /tmp/lab/b.log &
sleep 2
echo "--- DBA 查詢阻擋關係"
sqlplus -s / as sysdba <<'EOF'
SET LINES 120
COL event FORMAT a32
COL username FORMAT a8
SELECT sid, serial#, username, status, event, blocking_session, seconds_in_wait AS sec
FROM   v$session
WHERE  username = 'LAB';
EOF
wait
```

執行結果（實測）：

```text
--- Session B 查詢（不等待，看到舊值）

   BALANCE
----------
      1000

--- DBA 查詢阻擋關係

       SID    SERIAL# USERNAME STATUS        EVENT                                 BLOCKING_SESSION         SEC
---------- ---------- -------- -------- -------------------------------- ---------------- ----------
       162        13767 LAB      INACTIVE SQL*Net message from client                                   4
       228        52592 LAB      ACTIVE        enq: TX - row lock contention                      162           2
```

### 6-4 NOWAIT：不想等就立刻放棄

> **[環境異動]** 執行身分：`OS 使用者 oracle`

```bash
CONN='lab/Lab_Only_1234@//localhost/FREEPDB1'
( echo "SELECT * FROM accounts WHERE acct_id = 1 FOR UPDATE;"; sleep 4; echo "ROLLBACK;" ) \
  | sqlplus -s $CONN > /dev/null &
sleep 2
echo "SELECT * FROM accounts WHERE acct_id = 1 FOR UPDATE NOWAIT;" | sqlplus -s $CONN
wait
```

執行結果（實測）：

```text
SELECT * FROM accounts WHERE acct_id = 1 FOR UPDATE NOWAIT
              *
ERROR at line 1:
ORA-00054: Failed to acquire a lock (Type: "TX", Name: "Transaction",
Description: "Lock held by a transaction to allow other transactions to wait
for it") because it is currently held by another session. The resource being
locked can be identified by 393245 ("usn<<16 | slot") and 539 ("sequence")
ORA-40097: Failure to acquire row lock, currently held by transaction ID
6.29.539
Help: https://docs.oracle.com/error-help/db/ora-00054/
```

### 6-5 製造一次 deadlock

> **[環境異動]** 執行身分：`OS 使用者 oracle`

```bash
CONN='lab/Lab_Only_1234@//localhost/FREEPDB1'
( echo "UPDATE accounts SET owner='A' WHERE acct_id=1;"; sleep 2
  echo "UPDATE accounts SET owner='A' WHERE acct_id=2;"; echo "ROLLBACK;" ) | sqlplus -s $CONN > /tmp/lab/d1.log &
( sleep 1; echo "UPDATE accounts SET owner='B' WHERE acct_id=2;"; sleep 2
  echo "UPDATE accounts SET owner='B' WHERE acct_id=1;"; echo "ROLLBACK;" ) | sqlplus -s $CONN > /tmp/lab/d2.log &
wait
grep -h -A1 'ERROR' /tmp/lab/d1.log /tmp/lab/d2.log
```

執行結果（實測）：

```text
ERROR at line 1:
ORA-00060: deadlock detected while waiting for resource
```

### 6-6 中止阻擋者

> **[高風險操作]** 未在實驗環境執行，請依你的環境調整

```sql
-- 執行前：確認是哪個使用者、在做什麼、已異動多久，並通知對方
ALTER SYSTEM KILL SESSION '123,45678' IMMEDIATE;
```

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `ROLLBACK TO 名稱` | 只回復到儲存點，交易仍在進行，更早取得的鎖不會釋放 |
| `FOR UPDATE` | 查詢時就鎖住列，直到交易結束 |
| `NOWAIT` / `WAIT n` / `SKIP LOCKED` | 立刻失敗／最多等 n 秒／跳過被鎖的列 |
| `v$session.blocking_session` | 直接指出擋住你的 SID |
| `KILL SESSION 'sid,serial#'` | 兩個值都要給。SID 會重複使用，`serial#` 避免殺錯人 |

## 8. 執行結果判讀

- **6-2**：`ROLLBACK` 之後仍是 `CHANGED`，因為 `CREATE TABLE` 已經把 UPDATE 提交了。
- **6-3**：Session B 的 `SELECT` 立刻得到 1000。接著 DBA 查詢看到其中一個 session 等待 `enq: TX - row lock contention`，`BLOCKING_SESSION` 就是另一個 session 的 SID。
- 阻擋者的 `STATUS` 往往是 **`INACTIVE`**：它執行完 UPDATE 後在等使用者操作。所以「INACTIVE 就是沒事」是錯的。
- **6-4**：ORA-00054 表示資源忙碌，並未造成任何異動。
- **6-5**：只有其中一個 session 得到 ORA-00060。

## 9. 實務應用

- 應用程式「卡住」時，先查 `blocking_session`，找出源頭 session，再聯絡使用者決定提交或中止。
- 批次更新大量資料時分批提交，但**不要每筆都 COMMIT**，否則 `log file sync` 等待會大增。
- 外鍵欄位若沒有索引，刪除或更新父表主鍵時可能鎖住整個子表，是常見的隱性阻擋原因。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| 要加 `WITH (NOLOCK)` 才不會被擋 | Oracle 查詢本來就不會被 DML 擋，也沒有這個語法 |
| 殺掉 session 就立即恢復 | 要先 rollback。大型交易回復時間可能比原本執行還久 |
| ORA-01555 是因為鎖 | 與鎖無關，是 undo 被覆寫 |
| 關閉視窗等於取消異動 | 不一定，取決於工具。SQL*Plus 的 `EXIT` 預設會提交 |

## 11. 風險與注意事項

- `KILL SESSION` 屬於高風險操作：會中斷使用者工作並觸發 rollback。
- 測試完記得 `COMMIT` 或 `ROLLBACK`，留著未完成的交易會擋住別人，也會占住 undo。
- 正式環境執行 DDL 前要先確認沒有未提交的異動，也要注意 DDL 可能因 TM lock 得到 ORA-00054。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「Readers don't block writers」 | 讀不擋寫，靠 undo 達成 |
| 「enq: TX」 | Enqueue，等待交易鎖 |
| 「snapshot too old」 | ORA-01555，查詢需要的 undo 已不存在 |
| 「把 blocker 找出來」 | 找出造成阻擋的源頭 session |

## 13. 重點摘要

- Oracle 不會自動提交 DML，但 DDL 會。
- 讀取一致性靠 undo 與 SCN 完成。
- 列鎖記在 block 裡，沒有 lock escalation。
- 阻擋者常常是 `INACTIVE` 狀態。

## 14. 實作練習

1. 開兩個 SQL*Plus 視窗，重現 6-3 的阻擋，並在第三個視窗找出阻擋者。
2. 在 Session A 執行 `SET TRANSACTION READ ONLY;` 後查詢餘額，由 Session B 修改並提交，再於 A 查詢一次。結果會變嗎？為什麼？

<details><summary>參考答案</summary>

1. 使用 6-3 的 `v$session` 查詢，`blocking_session` 有值的是被擋者，該值就是阻擋者 SID。
2. 不會變。`READ ONLY` 交易提供交易層級一致性，整個交易看到的都是開始時的 SCN。A 執行 `COMMIT` 後再查才會看到新值。

</details>

## 15. 自我測驗

1. （觀念）Oracle 為什麼不需要 lock escalation？
2. （觀念）Deadlock 發生時，得到 ORA-00060 的 session 整個交易都被回復了嗎？
3. （情境）開發人員說「我沒有 COMMIT，但別人已經看到資料」，可能原因？
4. （情境）報表跑兩小時後出現 ORA-01555，可以往哪些方向改善？

<details><summary>答案與解析</summary>

1. 列鎖資訊存在 data block 內，不占用集中式的鎖記憶體，鎖多少列都不增加管理負擔。
2. 沒有，只回復引發死結的那一句。先前的異動仍在交易中，鎖也還在，應用程式要自行 ROLLBACK。
3. 中途執行了 DDL、工具開啟自動提交，或正常離開 SQL*Plus。
4. 加快查詢速度、避開大量異動時段、增加 undo tablespace 與 `UNDO_RETENTION`，必要時評估 `RETENTION GUARANTEE`。詳見[空間與 Undo 管理](../06-Storage/02-Space-and-Undo-Management.md)。

</details>

## 16. 延伸閱讀

- [Database Concepts (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/cncpt/index.html)：Data Concurrency and Consistency、Transactions
- [Database Concepts (19c)](https://docs.oracle.com/en/database/oracle/oracle-database/19/cncpt/index.html)
- [ORA-00060 說明](https://docs.oracle.com/error-help/db/ora-00060/)、[ORA-01555 說明](https://docs.oracle.com/error-help/db/ora-01555/)

---

上一章：[Oracle SQL 基礎](01-SQL-Fundamentals.md) ｜ [回首頁](../README.md) ｜ 下一章：[Constraint、Index 與 Execution Plan](03-Constraints-Indexes-Execution-Plans.md)

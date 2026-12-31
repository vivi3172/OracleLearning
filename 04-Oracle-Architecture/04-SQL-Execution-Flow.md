# 一句 SQL 的完整旅程

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P1** | 60 分鐘 | 1、30 | 需要 |

**先備章節**：[實體檔案、Redo、Undo、SCN 與 Checkpoint](02-Files-Redo-Undo-SCN.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 完整描述一句 `UPDATE` 從用戶端送出到 COMMIT 完成的過程。
- 分辨 hard parse、soft parse，理解 bind variable 的重要性。
- 把前三章的元件串成一個故事。這章是架構觀念的總複習。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| Parse | 解析 | 檢查語法、權限並取得執行計畫 |
| Hard parse | 硬解析 | 找不到可重用計畫，必須重新最佳化，耗 CPU |
| Soft parse | 軟解析 | 在 Library Cache 找到可重用的 cursor |
| Execute / Fetch | 執行／擷取 | 執行敘述／取回資料列 |
| `SQL_ID` | SQL 識別碼 | 由 SQL 文字計算出來的 13 字元編號 |
| Bind variable | 繫結變數 | SQL 文字中以 `:x` 代替實際值 |
| Shared cursor | 共享游標 | Library Cache 中可重用的 SQL 與計畫 |
| Latch / Mutex | 閂鎖／互斥鎖 | 保護 SGA 內部結構的極短時間鎖 |

## 3. 基本觀念

使用者送出一句 SQL，背後會經過連線、解析、最佳化、執行、寫入紀錄、提交等步驟。大多數效能與故障問題，都可以對應到其中某一步。知道每一步用到哪個元件，就知道該查什麼。

## 4. 運作原理

以 `UPDATE accounts SET balance = 900 WHERE acct_id = 1;` 接著 `COMMIT;` 為例：

**連線**
1. 用戶端依 [TNS 設定](../07-Network/01-Oracle-Net-and-Listener.md)找到 listener，由 listener 交給一個 server process。

**解析**
2. 語法檢查，寫錯得到 ORA-00900 系列錯誤。
3. 語意檢查：到 Dictionary Cache 查表與欄位是否存在、有沒有權限。失敗得到 ORA-00942 或 ORA-01031。
4. 計算 `SQL_ID`，到 Library Cache 找是否有可用 cursor。找到就是 soft parse，否則由 optimizer 產生計畫，即 hard parse。

**執行**
5. 到 Buffer Cache 找目標 block，沒有就由 server process 從 datafile 讀入。
6. 鎖定該列，把 redo（包含 undo 的異動）寫入 Redo Log Buffer。
7. 舊值 1000 寫入 undo block，新值 900 寫入 data block，兩者都成為 dirty buffer。

**提交**
8. 產生 commit SCN，寫入 redo buffer。
9. LGWR 把 buffer 寫入 online redo log。**寫入完成後才回覆「Commit complete」**，這段等待就是 `log file sync`。
10. 鎖釋放。之後由 DBWn 在適當時機把 dirty buffer 寫入 datafile。

`SELECT` 沒有第 6 到 9 步，但多了 fetch：每次取回 `arraysize` 筆，而不是一次全部傳回。

## 5. 流程圖

```mermaid
sequenceDiagram
    autonumber
    participant C as Client
    participant S as Server Process
    participant SP as Shared Pool
    participant BC as Buffer Cache
    participant LB as Redo Log Buffer
    participant L as LGWR
    participant D as DBWn
    C->>S: UPDATE
    S->>SP: 找 SQL_ID
    alt 找到可用 cursor
        SP-->>S: Soft parse
    else 找不到
        S->>SP: Hard parse，產生執行計畫
    end
    S->>BC: 取得 data block（必要時讀 datafile）
    S->>LB: 寫入 redo
    S->>BC: 修改 data block 與 undo block
    S-->>C: 1 row updated
    C->>S: COMMIT
    S->>L: 要求寫入
    L->>L: 寫入 online redo log
    L-->>S: 完成
    S-->>C: Commit complete
    Note over BC,D: 稍後由 DBWn 寫入 datafile
```

## 6. 實際操作

### 6-1 沒有 bind variable：每句都是新的 SQL

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
SELECT /* demo_literal */ emp_name FROM employees WHERE emp_id = 101;
SELECT /* demo_literal */ emp_name FROM employees WHERE emp_id = 102;
SELECT /* demo_literal */ emp_name FROM employees WHERE emp_id = 103;
COL sql_text FORMAT a78
SELECT sql_id, executions, sql_text FROM v$sql
WHERE  sql_text LIKE 'SELECT /* demo_literal */%';
```

執行結果（實測）：

```text
EMP_NAME
------------------------------
Alice

1 row selected.

EMP_NAME
------------------------------
Bob

1 row selected.

EMP_NAME
------------------------------
Carol

1 row selected.

SQL_ID        EXECUTIONS SQL_TEXT
------------- ---------- ------------------------------------------------------------------------------
bfv1s55avakc6          1 SELECT /* demo_literal */ emp_name FROM employees WHERE emp_id = 103
6dtuhm1zbvbb3          1 SELECT /* demo_literal */ emp_name FROM employees WHERE emp_id = 102
6r297gtf9rmjv          1 SELECT /* demo_literal */ emp_name FROM employees WHERE emp_id = 101

3 rows selected.
```

### 6-2 使用 bind variable：共用同一個 cursor

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
VARIABLE id NUMBER
EXEC :id := 101
SELECT /* demo_bind */ emp_name FROM employees WHERE emp_id = :id;
EXEC :id := 102
SELECT /* demo_bind */ emp_name FROM employees WHERE emp_id = :id;
COL sql_text FORMAT a78
SELECT sql_id, executions, sql_text FROM v$sql
WHERE  sql_text LIKE 'SELECT /* demo_bind */%';
```

執行結果（實測）：

```text
PL/SQL procedure successfully completed.

EMP_NAME
------------------------------
Alice

1 row selected.

PL/SQL procedure successfully completed.

EMP_NAME
------------------------------
Bob

1 row selected.

SQL_ID        EXECUTIONS SQL_TEXT
------------- ---------- ------------------------------------------------------------------------------
5phctw6fwssm8          2 SELECT /* demo_bind */ emp_name FROM employees WHERE emp_id = :id

1 row selected.
```

### 6-3 系統的解析統計

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
COL name FORMAT a26
SELECT name, value FROM v$sysstat
WHERE  name IN ('parse count (total)', 'parse count (hard)', 'execute count', 'user commits', 'physical reads', 'session logical reads');
```

執行結果（實測）：

```text
NAME                            VALUE
-------------------------- ----------
user commits                       12
session logical reads          121510
physical reads                  10133
parse count (total)              5755
parse count (hard)               2165
execute count                   20366

6 rows selected.
```

### 6-4 COMMIT 等待

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
COL event FORMAT a26
SELECT event, total_waits, ROUND(time_waited_micro/NULLIF(total_waits,0)/1000, 2) AS avg_ms
FROM   v$system_event WHERE event IN ('log file sync', 'log file parallel write', 'db file sequential read');
```

執行結果（實測）：

```text
EVENT                      TOTAL_WAITS     AVG_MS
-------------------------- ----------- ----------
log file parallel write            328        .28
log file sync                        1         .9
db file sequential read           5474        .01

3 rows selected.
```

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `/* demo_literal */` | 註解，方便在 `V$SQL` 找到自己的 SQL |
| `VARIABLE`、`EXEC :id :=` | SQL\*Plus 宣告並指定 bind variable |
| `V$SQL` | Library Cache 中每個 child cursor 一列 |
| `CURSOR_SHARING` | 可強制把常值換成 bind，只適合無法改程式時的暫時措施 |

## 8. 執行結果判讀

- **6-1**：三個不同 `SQL_ID`，各執行 1 次，代表三次 hard parse。
- **6-2**：同一個 `SQL_ID`，`EXECUTIONS` 為 2，計畫被重用。
- **6-4**：`log file sync` 是使用者等待提交的時間，`log file parallel write` 是 LGWR 實際寫檔時間。前者高而後者低，問題多半是 CPU 或提交過於頻繁；兩者都高則查儲存。

## 9. 實務應用

| 症狀 | 對應步驟 | 查什麼 |
|---|---|---|
| CPU 高、`parse count (hard)` 高 | 步驟 4 | 應用程式沒用 bind variable |
| `db file sequential read` 高 | 步驟 5 | 索引讀取過多或磁碟慢 |
| `enq: TX` 等待 | 步驟 6 | 找阻擋者 |
| `log file sync` 高 | 步驟 9 | 提交頻率、redo 磁碟 |

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| 大小寫不同的 SQL 會共用 | 文字必須完全相同，包含空白與大小寫 |
| Bind variable 一定最好 | 資料嚴重傾斜的分析型查詢，常值可能得到更好的計畫 |
| COMMIT 一萬筆比一筆慢很多 | COMMIT 本身成本接近固定，因為 redo 多半早已寫出 |

## 11. 風險與注意事項

- 沒有 bind variable 除了效能差，還會造成 Shared Pool 碎片化與 SQL injection 風險。
- 不要用 `ALTER SYSTEM FLUSH SHARED_POOL` 當成日常解法，它會引發全面 hard parse。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「這是 hard parse storm」 | 大量硬解析同時發生 |
| 「cursor 有 share 到嗎」 | 是否重用同一份計畫 |
| 「single block read」 | `db file sequential read`，通常是索引存取 |

## 13. 重點摘要

- 解析 → 執行 →（SELECT 才有）擷取。
- 先寫 redo，再改 block。
- COMMIT 只等 LGWR。
- Bind variable 讓 SQL 可重用。

## 14. 實作練習

1. 不看圖，寫出 `UPDATE` 加 `COMMIT` 的 10 個步驟。
2. 執行兩句只有大小寫不同的 SQL，確認 `SQL_ID` 是否相同。

<details><summary>參考答案</summary>

2. 不同。`SQL_ID` 由完整文字計算，所以團隊的 SQL 撰寫格式一致也有實際好處。

</details>

## 15. 自我測驗

1. （觀念）「Commit complete」出現時，哪些資料已經在磁碟上？
2. （觀念）誰負責把 data block 從磁碟讀到 Buffer Cache？
3. （情境）系統上線後 CPU 滿載，`V$SQL` 有數萬筆只差在數字的 SQL，怎麼處理？

<details><summary>答案與解析</summary>

1. 該交易的 redo。Data block 可能還在記憶體。
2. Server process。
3. 根本解法是修改程式使用 bind variable；短期可評估 `CURSOR_SHARING=FORCE`，但要先測試對執行計畫的影響。

</details>

## 16. 延伸閱讀

- [Database Concepts (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/cncpt/index.html)：SQL 與 Process Architecture
- [SQL Tuning Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/tgsql/index.html)：SQL Processing

---

上一章：[參數檔、啟動與關閉](03-Parameters-Startup-Shutdown.md) ｜ [回首頁](../README.md) ｜ 下一章：[Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md)

# Oracle SQL 基礎

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P0** | 90 分鐘 | 預備知識（非課程單元） | 需要 |

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 分辨 DDL、DML、DQL、DCL、TCL，並知道哪些會自動 COMMIT。
- 使用 Oracle 常用資料型別與函數，不被 MSSQL 的習慣誤導。
- 正確處理 `NULL` 與空字串，這是 MSSQL 使用者最常踩的坑。
- 看懂 JOIN、subquery、`GROUP BY`、`MERGE` 與分頁查詢。

## 2. 專有名詞

| 縮寫／英文 | 全名 | 白話解釋 |
|---|---|---|
| DDL | Data Definition Language | 定義物件：`CREATE`、`ALTER`、`DROP`、`TRUNCATE` |
| DML | Data Manipulation Language | 改資料：`INSERT`、`UPDATE`、`DELETE`、`MERGE` |
| DQL | Data Query Language | 查資料：`SELECT`。Oracle 官方分類把 `SELECT` 放在 DML，DQL 是業界慣用說法 |
| DCL | Data Control Language | 權限：`GRANT`、`REVOKE`。Oracle 官方把它歸在 DDL |
| TCL | Transaction Control Language | 交易：`COMMIT`、`ROLLBACK`、`SAVEPOINT` |
| Predicate | 述詞 | `WHERE` 裡的條件式 |
| Subquery | 子查詢 | 包在另一個敘述裡的查詢 |
| `DUAL` | — | Oracle 內建的單列單欄表，用來計算運算式 |
| `ROWID` | Row identifier | 資料列的實體位址，最快的存取方式 |
| NLS | National Language Support | 語系設定，影響日期、數字與排序格式 |

## 3. 基本觀念

SQL 是**宣告式**語言：你描述要什麼結果，由 optimizer 決定怎麼取得。這點與 MSSQL 相同，差異在細節行為。

DBA 需要 SQL，因為 Oracle 的管理資訊幾乎都以表格形式呈現。查 tablespace 使用量、session 狀態、備份紀錄，都是在寫 `SELECT`。JOIN 和 `GROUP BY` 不熟，就看不懂老師示範的監控語法。

### 常用資料型別

| Oracle | 用途 | MSSQL 對應 | 注意 |
|---|---|---|---|
| `NUMBER(p,s)` | 精確數值 | `DECIMAL(p,s)` | 不寫精度時可存任意精度 |
| `VARCHAR2(n CHAR)` | 變動長度字串 | `NVARCHAR(n)` | 預設單位通常是 **byte**，中文在 AL32UTF8 多為 3 bytes |
| `CHAR(n)` | 固定長度 | `CHAR(n)` | 會補空白 |
| `DATE` | 日期**加時間到秒** | `DATETIME2(0)` | 不是只有日期 |
| `TIMESTAMP` | 含小數秒 | `DATETIME2` | 可加 `WITH TIME ZONE` |
| `CLOB` / `BLOB` | 大型文字／二進位 | `VARCHAR(MAX)` / `VARBINARY(MAX)` | |
| `RAW(16)` | 二進位 | `UNIQUEIDENTIFIER` | 常存 `SYS_GUID()` |
| `BOOLEAN` | 真假值 | `BIT` | SQL 欄位型別自 23ai 起支援，19c 只能在 PL/SQL 使用 |

SQL 的 `VARCHAR2` 上限預設為 4000 bytes；`MAX_STRING_SIZE=EXTENDED` 時可達 32767 bytes。

## 4. 運作原理

### 邏輯執行順序

撰寫順序和邏輯處理順序不同，這解釋了為什麼 `WHERE` 不能使用 `SELECT` 裡取的別名：

`FROM/JOIN` → `WHERE` → `GROUP BY` → `HAVING` → `SELECT` → `DISTINCT` → `ORDER BY` → `FETCH FIRST`

23ai 起，`GROUP BY` 與 `HAVING` 可以使用欄位別名，`WHERE` 仍然不行。

### NULL 與空字串

Oracle 把**長度為 0 的字串視為 NULL**，MSSQL 則區分兩者。因此在 Oracle：

- `WHERE name = ''` 永遠沒有結果，要用 `IS NULL`。
- `NULL = NULL` 的結果是 UNKNOWN，不是 TRUE。
- `'A' || NULL` 得到 `'A'`，不會變成 NULL。
- `COUNT(欄位)` 略過 NULL，`COUNT(*)` 不會。
- `NOT IN` 的清單只要含有一個 NULL，就查不到任何資料。

## 5. 敘述分類圖

```mermaid
flowchart TD
    S["SQL 敘述"] --> Q["DQL：SELECT"]
    S --> M["DML：INSERT、UPDATE、DELETE、MERGE"]
    S --> D["DDL：CREATE、ALTER、DROP、TRUNCATE"]
    S --> C["DCL：GRANT、REVOKE"]
    S --> T["TCL：COMMIT、ROLLBACK、SAVEPOINT"]
    M --> M1["需要自己 COMMIT<br/>提交前可以 ROLLBACK"]
    D --> D1["執行前後自動 COMMIT<br/>無法 ROLLBACK"]
    C --> D1
```

## 6. 實際操作

以下使用[實驗環境](../15-Labs/Lab-00-Environment-Setup.md)的 `LAB` schema。

### 6-1 基本查詢與篩選

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
SELECT emp_id, emp_name, salary, hire_date
FROM   employees
WHERE  salary >= 60000
AND    hire_date < DATE '2022-01-01'
ORDER  BY salary DESC;
```

執行結果（實測）：

```text
    EMP_ID EMP_NAME                           SALARY HIRE_DATE
---------- ------------------------------ ---------- ------------------
       101 Alice                               90000 01-MAR-20
       105 Emma                                81000 05-MAY-18
       102 Bob                                 72000 15-JUL-21
       103 Carol                               65000 20-NOV-19

4 rows selected.
```

### 6-2 NULL 的行為

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
SELECT emp_name, bonus, NVL(bonus, 0) AS bonus0, salary + bonus AS wrong_total,
       salary + NVL(bonus, 0) AS right_total
FROM   employees
WHERE  bonus IS NULL;

SELECT COUNT(*) AS all_rows, COUNT(bonus) AS has_bonus FROM employees;

SELECT COUNT(*) AS empty_string_match FROM employees WHERE emp_name = '';
```

執行結果（實測）：

```text
EMP_NAME                            BONUS     BONUS0 WRONG_TOTAL RIGHT_TOTAL
------------------------------ ---------- ---------- ----------- -----------
Bob                                                0                   72000
Emma                                               0                   81000
Frank                                              0                   50000

3 rows selected.

  ALL_ROWS  HAS_BONUS
---------- ----------
         6          3

1 row selected.

EMPTY_STRING_MATCH
------------------
                 0

1 row selected.
```

### 6-3 JOIN

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
SELECT e.emp_name, d.dept_name
FROM   employees e
FULL OUTER JOIN departments d ON d.dept_id = e.dept_id
ORDER  BY d.dept_id, e.emp_id;
```

執行結果（實測）：

```text
EMP_NAME                       DEPT_NAME
------------------------------ ------------------------------
Alice                          IT
Bob                            IT
Carol                          SALES
David                          SALES
Emma                           FINANCE
                               LEGAL
Frank

7 rows selected.
```

### 6-4 NOT IN 遇到 NULL 的陷阱

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
-- 想找「沒有員工的部門」，結果應該是 LEGAL
SELECT dept_name FROM departments
WHERE  dept_id NOT IN (SELECT dept_id FROM employees);

SELECT dept_name FROM departments d
WHERE  NOT EXISTS (SELECT 1 FROM employees e WHERE e.dept_id = d.dept_id);
```

執行結果（實測）：

```text
no rows selected

DEPT_NAME
------------------------------
LEGAL

1 row selected.
```

### 6-5 分組彙總

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
SELECT d.dept_name, COUNT(*) AS cnt, ROUND(AVG(e.salary)) AS avg_sal
FROM   employees e JOIN departments d ON d.dept_id = e.dept_id
GROUP  BY d.dept_name
HAVING COUNT(*) >= 2;
```

執行結果（實測）：

```text
DEPT_NAME                             CNT    AVG_SAL
------------------------------ ---------- ----------
IT                                      2      81000
SALES                                   2      61500

2 rows selected.
```

### 6-6 常用函數與日期

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
SELECT TO_CHAR(DATE '2027-01-25', 'YYYY-MM-DD HH24:MI:SS') AS dt,
       ADD_MONTHS(DATE '2027-01-31', 1)                    AS next_month,
       TRUNC(DATE '2027-01-25', 'MM')                      AS month_start,
       DATE '2027-01-25' - DATE '2026-12-31'               AS days_left
FROM   dual;

SELECT SUBSTR('ORACLE', 1, 3) AS s, INSTR('ORACLE', 'C') AS i,
       NVL2(NULL, 'has', 'none') AS n2, COALESCE(NULL, NULL, 'x') AS c,
       DECODE(10, 10, 'IT', 'other') AS d
FROM   dual;
```

執行結果（實測）：

```text
DT                  NEXT_MONTH         MONTH_START         DAYS_LEFT
------------------- ------------------ ------------------ ----------
2027-01-25 00:00:00 28-FEB-27          01-JAN-27                  25

1 row selected.

S            I N2   C D
--- ---------- ---- - --
ORA          4 none x IT

1 row selected.
```

### 6-7 異動資料與 MERGE

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
INSERT INTO departments (dept_id, dept_name) VALUES (50, 'HR');
UPDATE departments SET dept_name = 'HUMAN RES' WHERE dept_id = 50;

MERGE INTO departments t
USING (SELECT 50 AS id, 'HR-NEW' AS nm FROM dual
       UNION ALL SELECT 60, 'MIS' FROM dual) s
ON (t.dept_id = s.id)
WHEN MATCHED THEN UPDATE SET t.dept_name = s.nm
WHEN NOT MATCHED THEN INSERT (dept_id, dept_name) VALUES (s.id, s.nm);

SELECT * FROM departments ORDER BY dept_id;
ROLLBACK;
```

執行結果（實測）：

```text
1 row created.

1 row updated.

2 rows merged.

   DEPT_ID DEPT_NAME
---------- ------------------------------
        10 IT
        20 SALES
        30 FINANCE
        40 LEGAL
        50 HR-NEW
        60 MIS

6 rows selected.

Rollback complete.
```

### 6-8 取前 N 筆與分頁

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
SELECT emp_name, salary FROM employees
ORDER  BY salary DESC
OFFSET 1 ROWS FETCH NEXT 2 ROWS ONLY;
```

執行結果（實測）：

```text
EMP_NAME                           SALARY
------------------------------ ----------
Emma                                81000
Bob                                 72000

2 rows selected.
```

## 7. 指令解析

| 語法 | 說明 |
|---|---|
| `DATE '2027-01-25'` | ANSI 日期常值，不受 NLS 設定影響，建議優先使用 |
| `TO_CHAR(日期, 格式)` | 分鐘是 `MI`，`MM` 是**月份**，寫錯不會報錯但結果錯誤 |
| `NVL(a, b)` | a 為 NULL 時回傳 b，等同 `ISNULL` |
| `NVL2(a, b, c)` | a 非 NULL 回傳 b，否則回傳 c |
| `DECODE` | Oracle 傳統寫法，新程式建議用 `CASE` |
| `\|\|` | 字串連接，MSSQL 是 `+` |
| 日期相減 | 得到**天數**，可以有小數 |
| `OFFSET ... FETCH` | 12c 起支援。舊語法使用 `ROWNUM` |
| `(+)` | Oracle 舊式 outer join，讀舊程式會看到，新程式請用 ANSI JOIN |

## 8. 執行結果判讀

- **6-2**：`salary + bonus` 顯示空白，因為任何數值加 NULL 都是 NULL。SQL*Plus 預設用空白表示 NULL，可執行 `SET NULL '(null)'` 讓它現形。
- **6-3**：`Frank` 沒有部門、`LEGAL` 沒有員工，兩者只有在 `FULL OUTER JOIN` 才會同時出現。
- **6-4**：第一個查詢 `no rows selected`，原因是 Frank 的 `dept_id` 為 NULL。這種錯誤**不會有任何警告**。
- **6-6**：`1 月 31 日加一個月`得到 2 月 28 日，`ADD_MONTHS` 會自動取月底。日期欄位顯示成 `DD-MON-RR`，那是 NLS 顯示格式，不代表資料只存到日。

## 9. 實務應用

- 從 `DBA_DATA_FILES` 和 `DBA_FREE_SPACE` JOIN 加 `GROUP BY` 算出使用率。
- 用 `MERGE` 做資料同步（UPSERT）。
- 用 `FETCH FIRST` 找出最耗資源的前 10 句 SQL。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| `VARCHAR2(10)` 可存 10 個中文字 | 預設多為 byte，只能存約 3 個。要寫 `VARCHAR2(10 CHAR)` |
| `DATE` 只有日期 | 含時間。`WHERE dt = DATE '2027-01-25'` 只會找到午夜那筆 |
| `ROWNUM <= 5 ORDER BY` 會先排序再取 5 筆 | `ROWNUM` 在排序前就編號，要包子查詢或改用 `FETCH FIRST` |
| 雙引號可以包字串 | 字串用單引號；雙引號是識別字，會使名稱變成區分大小寫 |
| 未加引號的名稱區分大小寫 | Oracle 一律轉成大寫存放，查資料字典要用大寫 `'EMPLOYEES'` |

## 11. 風險與注意事項

- `UPDATE`、`DELETE` 忘了 `WHERE` 會影響全表。執行前先用相同條件跑 `SELECT COUNT(*)`。
- `TRUNCATE` 是 DDL，**不能 ROLLBACK**，屬於高風險操作。
- 隱含轉型，例如 `WHERE varchar_col = 123`，可能讓索引失效，也可能因為髒資料產生 ORA-01722。
- 在 SQL*Plus 腳本中，**不要在分號後面寫 `--` 註解**。SQL*Plus 不會把該行視為敘述結束，後續內容可能被併入同一句而執行失敗。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「select 某某 from dual」 | 只是要計算一個值 |
| 「這是 DDL，會 implicit commit」 | 執行後，前面未提交的異動也一起提交 |
| 「predicate 沒寫好」 | `WHERE` 條件寫法讓 optimizer 無法有效使用索引 |

## 13. 重點摘要

- DML 要自己 COMMIT；DDL 自動 COMMIT 且不能回復。
- 空字串等於 NULL；`NOT IN` 遇到 NULL 會查無資料。
- `DATE` 含時間；`VARCHAR2` 預設長度單位通常是 byte。
- 物件名稱以大寫存在資料字典。

## 14. 實作練習

1. 列出每個部門（包含沒有員工的）及其員工數，沒有員工要顯示 0。
2. 找出薪資高於「所屬部門平均」的員工。
3. 用 `ROWNUM` 與 `FETCH FIRST` 兩種方式取得薪資最高的 3 人。

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
-- 練習 1、2 參考解答
SELECT d.dept_name, COUNT(e.emp_id) AS cnt
FROM   departments d LEFT JOIN employees e ON e.dept_id = d.dept_id
GROUP  BY d.dept_name ORDER BY cnt DESC, d.dept_name;

SELECT emp_name, salary
FROM   employees e
WHERE  salary > (SELECT AVG(salary) FROM employees x WHERE x.dept_id = e.dept_id);
```

執行結果（實測）：

```text
DEPT_NAME                             CNT
------------------------------ ----------
IT                                      2
SALES                                   2
FINANCE                                 1
LEGAL                                   0

4 rows selected.

EMP_NAME                           SALARY
------------------------------ ----------
Alice                               90000
Carol                               65000

2 rows selected.
```

練習 1 必須用 `COUNT(e.emp_id)`。改用 `COUNT(*)`，LEGAL 會被算成 1。練習 3：`SELECT * FROM (SELECT ... ORDER BY salary DESC) WHERE ROWNUM <= 3`。

## 15. 自我測驗

1. （觀念）`WHERE col = NULL` 為什麼查不到資料？
2. （觀念）`DELETE FROM t` 與 `TRUNCATE TABLE t` 的主要差異？
3. （情境）從 MSSQL 移轉的程式用 `WHERE remark <> ''` 篩選有備註的資料，在 Oracle 會怎樣？
4. （情境）`WHERE order_date = TRUNC(SYSDATE)` 找不到今天下午建立的訂單，怎麼改？

<details><summary>答案與解析</summary>

1. 與 NULL 比較的結果是 UNKNOWN，`WHERE` 只保留 TRUE。要用 `IS NULL`。
2. `DELETE` 是 DML，逐列刪除、產生 undo、可以 rollback；`TRUNCATE` 是 DDL，直接重設 segment 空間，速度快、會自動提交、不能 rollback。
3. `''` 是 NULL，整個條件為 UNKNOWN，一筆都查不到。要改成 `remark IS NOT NULL`。
4. 改成範圍條件：`order_date >= TRUNC(SYSDATE) AND order_date < TRUNC(SYSDATE) + 1`。這種寫法也能使用 `order_date` 的索引。

</details>

## 16. 延伸閱讀

- [SQL Language Reference (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/sqlrf/index.html)
- [SQL Language Reference (19c)](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/index.html)
- [Oracle Live SQL](https://livesql.oracle.com/)：免安裝的練習環境

---

上一章：[程序、資源、網路與 Log 排查](../01-Linux/03-Process-Resource-Network-Logs.md) ｜ [回首頁](../README.md) ｜ 下一章：[交易、鎖定與讀取一致性](02-Transactions-Locks-Read-Consistency.md)

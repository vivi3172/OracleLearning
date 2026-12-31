# Constraint、Index 與 Execution Plan

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P1** | 75 分鐘 | 30 | 需要 |

**先備章節**：[Oracle SQL 基礎](01-SQL-Fundamentals.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 說明五種 constraint 的用途，以及 primary key 與 index 的關係。
- 解釋 B-tree index 為什麼快、什麼時候反而慢。
- 看懂基本的 execution plan，銜接課程「分析 SQL 與最佳化存取路徑」單元。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| Constraint | 約束條件 | 由資料庫強制執行的資料規則 |
| Primary Key（PK） | 主鍵 | 唯一且不可為 NULL，一張表只有一個 |
| Foreign Key（FK） | 外來鍵 | 子表的值必須存在於父表 |
| Index | 索引 | 額外維護、已排序的查找結構 |
| B-tree | 平衡樹 | Oracle 預設的索引結構 |
| Execution plan | 執行計畫 | Optimizer 決定的執行步驟 |
| Optimizer（CBO） | 最佳化程式（Cost-Based Optimizer） | 依統計資訊估算成本，選擇計畫 |
| Cardinality | 基數 | 估計某步驟會回傳幾列 |
| Selectivity | 選擇性 | 條件篩掉多少資料，比例越小越適合用索引 |
| Full Table Scan（FTS） | 全表掃描 | 讀取高水位線以下的所有 block |
| Clustering factor | 叢集因子 | 索引順序與資料實際存放順序的吻合程度 |

## 3. 基本觀念

### 為什麼需要 constraint

應用程式的檢查可能被繞過，例如批次匯入或手動改資料。Constraint 放在資料庫裡，任何途徑都必須遵守。

| 類型 | 規則 | NULL |
|---|---|---|
| `PRIMARY KEY` | 唯一 | 不允許 |
| `UNIQUE` | 唯一 | 允許多筆全為 NULL 的列（MSSQL 只允許一筆） |
| `NOT NULL` | 必填 | 不允許 |
| `CHECK` | 條件不可為 FALSE | NULL 視為通過 |
| `FOREIGN KEY` | 值必須存在於父表 | 允許，視為不檢查 |

### Index 的本質

索引像書末的關鍵字索引：先查關鍵字得到頁碼，再翻到那一頁。Oracle 的「頁碼」是 `ROWID`。代價是每次 DML 都要一併維護索引，並占用空間。

MSSQL 的 PK 預設建立 clustered index，資料本身按 PK 排序。Oracle 的一般表是 **heap table**，資料不排序，PK 只建立一個普通的 unique B-tree index。最接近 clustered index 的是 IOT（Index-Organized Table），平常很少使用。

## 4. 運作原理

### 透過索引讀取一筆資料

Root block → Branch block → Leaf block（取得 ROWID）→ Data block。通常只需 3 到 4 次 block 讀取，與表的大小幾乎無關。

### 為什麼 optimizer 不用我的索引

索引每找到一筆，就可能要多讀一個 data block，而且是**單一 block 讀取**；全表掃描則一次讀多個 block。當條件會回傳表中相當比例的資料時，全表掃描更便宜。Optimizer 依**統計資訊**判斷，統計資訊過期就可能選錯。

常見讓索引無法使用的寫法：

| 寫法 | 問題 | 改法 |
|---|---|---|
| `WHERE UPPER(name) = 'A'` | 對欄位套函數 | 建立 function-based index |
| `WHERE varchar_col = 123` | 隱含轉型套在欄位上 | 用 `'123'` |
| `WHERE name LIKE '%abc'` | 開頭未知 | 考慮 Oracle Text |
| `WHERE TRUNC(dt) = ...` | 對欄位套函數 | 改成範圍條件 |

## 5. 架構圖

```mermaid
flowchart TD
    R["Root block<br/>1–50000 ｜ 50001–100000"] --> B1["Branch<br/>1–25000 ｜ 25001–50000"]
    R --> B2["Branch<br/>50001–75000 ｜ 75001–100000"]
    B1 --> L1["Leaf<br/>key ＋ ROWID"]
    B1 --> L2["Leaf<br/>key ＋ ROWID"]
    B2 --> L3["Leaf<br/>key ＋ ROWID"]
    L1 <--> L2
    L2 <--> L3
    L2 -- "ROWID" --> D["Table data block"]
```

## 6. 實際操作

### 6-1 Constraint 如何擋下錯誤資料

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
INSERT INTO employees (emp_id, emp_name, dept_id, salary) VALUES (101, 'Dup', 10, 100);
INSERT INTO employees (emp_id, emp_name, dept_id, salary) VALUES (999, 'NoDept', 99, 100);
INSERT INTO employees (emp_id, emp_name, dept_id, salary) VALUES (999, 'NegSal', 10, -5);
DELETE FROM departments WHERE dept_id = 10;
ROLLBACK;
```

執行結果（實測）：

```text
INSERT INTO employees (emp_id, emp_name, dept_id, salary) VALUES (101, 'Dup', 10, 100)
*
ERROR at line 1:
ORA-00001: unique constraint (LAB.PK_EMPLOYEES) violated on table LAB.EMPLOYEES columns (EMP_ID)
ORA-03301: (ORA-00001 details) row with column values (EMP_ID:101) already exists
Help: https://docs.oracle.com/error-help/db/ora-00001/

INSERT INTO employees (emp_id, emp_name, dept_id, salary) VALUES (999, 'NoDept', 99, 100)
*
ERROR at line 1:
ORA-02291: integrity constraint (LAB.FK_EMP_DEPT) violated - parent key not found
Help: https://docs.oracle.com/error-help/db/ora-02291/

INSERT INTO employees (emp_id, emp_name, dept_id, salary) VALUES (999, 'NegSal', 10, -5)
*
ERROR at line 1:
ORA-02290: check constraint (LAB.CK_EMP_SALARY) violated
Help: https://docs.oracle.com/error-help/db/ora-02290/

DELETE FROM departments WHERE dept_id = 10
*
ERROR at line 1:
ORA-02292: integrity constraint (LAB.FK_EMP_DEPT) violated - child record found
Help: https://docs.oracle.com/error-help/db/ora-02292/

Rollback complete.
```

### 6-2 沒有索引時的執行計畫

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
EXPLAIN PLAN FOR SELECT * FROM orders WHERE customer_id = 1234;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(format => 'BASIC +ROWS +COST +PREDICATE'));
```

執行結果（實測）：

```text
Explained.

PLAN_TABLE_OUTPUT
----------------------------------------------------------------------------------------------------------------------------------
Plan hash value: 1275100350

---------------------------------------------------------
| Id  | Operation         | Name   | Rows  | Cost (%CPU)|
---------------------------------------------------------
|   0 | SELECT STATEMENT  |        |    20 |   126   (1)|
|*  1 |  TABLE ACCESS FULL| ORDERS |    20 |   126   (1)|
---------------------------------------------------------

Predicate Information (identified by operation id):
---------------------------------------------------

   1 - filter("CUSTOMER_ID"=1234)

13 rows selected.
```

### 6-3 建立索引後再看一次

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
CREATE INDEX ix_orders_cust ON orders (customer_id);
EXPLAIN PLAN FOR SELECT * FROM orders WHERE customer_id = 1234;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(format => 'BASIC +ROWS +COST +PREDICATE'));
```

執行結果（實測）：

```text
Index created.

Explained.

PLAN_TABLE_OUTPUT
----------------------------------------------------------------------------------------------------------------------------------
Plan hash value: 2290909533

-----------------------------------------------------------------------------------
| Id  | Operation                           | Name           | Rows  | Cost (%CPU)|
-----------------------------------------------------------------------------------
|   0 | SELECT STATEMENT                    |                |    20 |    21   (0)|
|   1 |  TABLE ACCESS BY INDEX ROWID BATCHED| ORDERS         |    20 |    21   (0)|
|*  2 |   INDEX RANGE SCAN                  | IX_ORDERS_CUST |    20 |     1   (0)|
-----------------------------------------------------------------------------------

Predicate Information (identified by operation id):
---------------------------------------------------

   2 - access("CUSTOMER_ID"=1234)

14 rows selected.
```

### 6-4 對欄位套函數，索引就用不到

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
EXPLAIN PLAN FOR SELECT * FROM orders WHERE TO_CHAR(customer_id) = '1234';
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(format => 'BASIC +ROWS +COST +PREDICATE'));
```

執行結果（實測）：

```text
Explained.

PLAN_TABLE_OUTPUT
----------------------------------------------------------------------------------------------------------------------------------
Plan hash value: 1275100350

---------------------------------------------------------
| Id  | Operation         | Name   | Rows  | Cost (%CPU)|
---------------------------------------------------------
|   0 | SELECT STATEMENT  |        |    20 |   126   (1)|
|*  1 |  TABLE ACCESS FULL| ORDERS |    20 |   126   (1)|
---------------------------------------------------------

Predicate Information (identified by operation id):
---------------------------------------------------

   1 - filter(TO_CHAR("CUSTOMER_ID")='1234')

13 rows selected.
```

### 6-5 查詢表上的索引與約束

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
COL index_name FORMAT a18
COL column_name FORMAT a14
COL constraint_name FORMAT a18
COL r_constraint_name FORMAT a18
SELECT i.index_name, i.uniqueness, i.status, i.blevel, c.column_name
FROM   user_indexes i JOIN user_ind_columns c ON c.index_name = i.index_name
WHERE  i.table_name IN ('ORDERS', 'EMPLOYEES');

SELECT constraint_name, constraint_type, status, r_constraint_name
FROM   user_constraints WHERE table_name = 'EMPLOYEES' ORDER BY 2, 1;
```

執行結果（實測）：

```text
INDEX_NAME         UNIQUENES STATUS       BLEVEL COLUMN_NAME
------------------ --------- -------- ---------- --------------
PK_EMPLOYEES       UNIQUE    VALID             0 EMP_ID
IX_ORDERS_CUST     NONUNIQUE VALID             1 CUSTOMER_ID

2 rows selected.

CONSTRAINT_NAME    C STATUS   R_CONSTRAINT_NAME
------------------ - -------- ------------------
CK_EMP_SALARY      C ENABLED
SYS_C008839        C ENABLED
SYS_C008840        C ENABLED
PK_EMPLOYEES       P ENABLED
FK_EMP_DEPT        R ENABLED  PK_DEPARTMENTS

5 rows selected.
```


## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `EXPLAIN PLAN FOR` | 只估算計畫，**不執行** SQL，結果寫進 `PLAN_TABLE` |
| `DBMS_XPLAN.DISPLAY` | 格式化顯示 `PLAN_TABLE` |
| `DBMS_XPLAN.DISPLAY_CURSOR` | 顯示**實際執行過**的計畫，問題排查時更可靠 |
| `CREATE INDEX ... ONLINE` | 建立期間允許 DML，需 Enterprise Edition |
| `INVISIBLE` | 索引持續維護但 optimizer 不使用，適合測試刪除影響 |
| `constraint_type` | `P` 主鍵、`U` 唯一、`R` 外鍵、`C` CHECK 或 NOT NULL |

## 8. 執行結果判讀

- **6-1**：依序得到 ORA-00001（重複）、ORA-02291（找不到父鍵）、ORA-02290（違反 CHECK）、ORA-02292（仍有子資料）。訊息內含 constraint 名稱，所以**自己命名很重要**，否則只會看到 `SYS_C008123`。
- **執行計畫的讀法**：縮排越深越先執行，同層由上往下。`Rows` 是**估計值**。
- **6-2 對照 6-3**：從 `TABLE ACCESS FULL` 變成 `INDEX RANGE SCAN` 加 `TABLE ACCESS BY INDEX ROWID BATCHED`，`Cost` 明顯降低。
- **6-4**：述詞顯示 `TO_CHAR("CUSTOMER_ID")`，函數套在欄位上，因此回到全表掃描。
- `access` 表示用來定位資料的條件，`filter` 表示讀出後才過濾的條件。

## 9. 實務應用

- 慢查詢先看是否全表掃描、估計列數與實際是否差很多。
- FK 欄位通常要建索引，避免刪除父資料時鎖表。
- 刪除可疑索引前先改成 `INVISIBLE` 觀察一段時間。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| 全表掃描就是壞事 | 小表或取回大量資料時，全表掃描更快 |
| 索引越多越好 | 每個索引都會拖慢 DML |
| Cost 低就一定比較快 | Cost 是估算值，要用實際執行統計驗證 |
| Oracle 會自動替 FK 建索引 | 不會，只有 PK 與 UNIQUE 會自動建立 |
| B-tree 會索引 NULL | 所有索引欄位都是 NULL 的列不會進入 B-tree，所以 `IS NULL` 通常用不到單欄索引 |

## 11. 風險與注意事項

- 對大表 `CREATE INDEX` 未加 `ONLINE` 時會阻擋 DML。
- 關閉 constraint 後重新啟用要驗證全部資料，大表很耗時。
- 搬移表格（`ALTER TABLE ... MOVE`，未加 `ONLINE`）會改變 ROWID，使索引變成 `UNUSABLE`，必須 rebuild。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「access path」 | 取得資料的方式，例如 full scan、index range scan |
| 「統計資訊 stale」 | 資料變動多，統計已過期 |
| 「cardinality 估錯」 | 估計列數與實際差很多，是計畫變差的常見原因 |

## 13. 重點摘要

- Constraint 保證資料正確，index 提升查找速度。
- Oracle 一般表是 heap，PK 不會讓資料排序。
- Optimizer 依統計資訊選擇計畫，不是看到索引就用。
- 不要對索引欄位套函數。

## 14. 實作練習

1. 對 `orders(status)` 建立索引，分別查 `status='ERROR'` 與 `status='DONE'`，比較計畫。
2. 收集 histogram 後再比較一次：`EXEC DBMS_STATS.GATHER_TABLE_STATS(USER,'ORDERS',METHOD_OPT=>'FOR COLUMNS status SIZE 254')`。

<details><summary>參考答案</summary>

`ERROR` 只占 0.1%，`DONE` 占 99.9%。沒有 histogram 時，optimizer 假設兩種值各占一半，兩個查詢都可能選全表掃描。有 histogram 後，`ERROR` 會走索引，`DONE` 仍走全表掃描。這就是資料傾斜（data skew）的典型例子。完成後記得 `DROP INDEX`。

</details>

## 15. 自我測驗

1. （觀念）Oracle 建立 PK 後，資料會依 PK 順序存放嗎？
2. （觀念）`EXPLAIN PLAN` 與 `DISPLAY_CURSOR` 的差別？
3. （情境）欄位有索引，`WHERE TRUNC(order_date)=DATE '2025-05-01'` 還是全表掃描，怎麼改？
4. （情境）刪除一筆部門資料，結果所有人都不能修改 employees，可能原因？

<details><summary>答案與解析</summary>

1. 不會，heap table 不排序，只是多一個 unique index。
2. 前者是估算，不執行 SQL，bind 變數與環境可能不同；後者是實際執行過的計畫。
3. 改成 `order_date >= DATE '2025-05-01' AND order_date < DATE '2025-05-02'`，或建立 function-based index。
4. FK 欄位沒有索引，刪除父資料時需要子表層級的鎖。為 `employees(dept_id)` 建索引。

</details>

## 16. 延伸閱讀

- [SQL Tuning Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/tgsql/index.html)
- [Database Concepts (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/cncpt/index.html)：Indexes、Data Integrity
- 下一步：[SQL Tuning 與存取路徑](../10-Administration/06-SQL-Tuning-Basics.md)

---

上一章：[交易、鎖定與讀取一致性](02-Transactions-Locks-Read-Consistency.md) ｜ [回首頁](../README.md) ｜ 下一章：[Oracle 與 MSSQL 差異比較](04-Oracle-vs-MSSQL.md)

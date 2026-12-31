# SQL Tuning 與存取路徑

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P1** | 60 分鐘 | 30 | 需要 |

**先備章節**：[Constraint、Index 與 Execution Plan](../02-SQL/03-Constraints-Indexes-Execution-Plans.md)、[一句 SQL 的完整旅程](../04-Oracle-Architecture/04-SQL-Execution-Flow.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 依固定流程分析一支慢 SQL，而不是直接加索引。
- 看出 `E-Rows` 與 `A-Rows` 的差距代表什麼。
- 認識 SQL Plan Management 與常用建議工具。
- 對應課程單元「分析 SQL 與最佳化存取路徑」。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| Access path | 存取路徑 | 取得資料的方法，如全表掃描、索引掃描 |
| Cardinality | 基數 | 某步驟預估或實際產生的列數 |
| Selectivity | 選擇性 | 條件篩出的比例，越小越適合索引 |
| Histogram | 直方圖 | 記錄欄位值分布，處理資料傾斜 |
| Buffer gets | 邏輯讀 | 從 Buffer Cache 讀取 block 的次數 |
| SQL_ID | — | SQL 文字的識別碼 |
| Hint | 提示 | 寫在 SQL 註解中、要求 optimizer 使用某方法 |
| SPM | SQL Plan Management | 控制執行計畫，避免退化 |
| SQL plan baseline | SQL 計畫基準 | 被接受的執行計畫清單 |

## 3. 基本觀念

調校 SQL 就是**減少不必要的工作**。最好的指標是邏輯讀（buffer gets），它比執行時間穩定，不受快取與系統負載影響。

四步流程：

1. **找到**：哪支 SQL 耗用最多時間，或使用者抱怨的是哪支。
2. **取得實際計畫**：不是 `EXPLAIN PLAN` 的預估。
3. **比較 E-Rows 與 A-Rows**：找出第一個落差很大的步驟。
4. **處理根因**：統計、SQL 寫法、索引或資料模型。

## 4. 運作原理

### 為什麼 E-Rows 會錯

Optimizer 依統計資訊估算列數，再決定存取路徑與 join 順序。估錯的常見原因：

| 原因 | 處理 |
|---|---|
| 統計過期 | 重新收集 |
| 資料傾斜 | 建立 histogram |
| 欄位相關（如城市與國家） | Extended statistics |
| 對欄位使用函數、隱含轉型 | 改寫 SQL 或 function-based index |
| Bind variable 值差異大 | Adaptive cursor sharing、SPM |

### 存取路徑

| 路徑 | 特性 | 適合 |
|---|---|---|
| TABLE ACCESS FULL | 多 block 讀取 | 取大量資料 |
| INDEX UNIQUE SCAN | 最多一列 | 主鍵等值 |
| INDEX RANGE SCAN | 依序讀取索引範圍 | 選擇性高的條件 |
| INDEX FAST FULL SCAN | 把索引當小表全掃 | 所需欄位都在索引內 |
| INDEX SKIP SCAN | 跳過前導欄 | 前導欄值種類少 |

### Join 方法

| 方法 | 適合 |
|---|---|
| Nested Loops | 外層列數少、內層有索引 |
| Hash Join | 兩邊資料量大、等值條件 |
| Sort Merge Join | 已排序或非等值條件 |

## 5. 流程圖

```mermaid
flowchart TD
    A["慢 SQL"] --> B["取得 SQL_ID 與實際計畫"]
    B --> C{"E-Rows 與 A-Rows<br/>落差大？"}
    C -- 是 --> D["檢查統計、傾斜、<br/>函數與轉型"]
    C -- 否 --> E{"讀取量遠大於<br/>回傳列數？"}
    E -- 是 --> F["索引或改寫條件"]
    E -- 否 --> G["SQL 本身就要處理這麼多資料<br/>考慮彙總、分割或排程"]
    D --> H["驗證：buffer gets 是否下降"]
    F --> H
```

## 6. 實際操作

### 6-1 問題 SQL 的實際計畫

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
SET LINESIZE 130
SELECT /*+ GATHER_PLAN_STATISTICS */ COUNT(*), SUM(amount) FROM orders WHERE TO_CHAR(customer_id) = '77';
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(format => 'ALLSTATS LAST'));
```

執行結果（實測）：

```text
  COUNT(*) SUM(AMOUNT)
---------- -----------
        20      9868.8

1 row selected.

PLAN_TABLE_OUTPUT
----------------------------------------------------------------------------------------------------------------------------------
SQL_ID  1baanx8hzjkjd, child number 0
-------------------------------------
SELECT /*+ GATHER_PLAN_STATISTICS */ COUNT(*), SUM(amount) FROM orders
WHERE TO_CHAR(customer_id) = '77'

Plan hash value: 630573765

---------------------------------------------------------------------------------------
| Id  | Operation          | Name   | Starts | E-Rows | A-Rows |   A-Time   | Buffers |
---------------------------------------------------------------------------------------
|   0 | SELECT STATEMENT   |        |      1 |        |      1 |00:00:00.01 |     443 |
|   1 |  SORT AGGREGATE    |        |      1 |      1 |      1 |00:00:00.01 |     443 |
|*  2 |   TABLE ACCESS FULL| ORDERS |      1 |     20 |     20 |00:00:00.01 |     443 |
---------------------------------------------------------------------------------------

Predicate Information (identified by operation id):
---------------------------------------------------

   2 - filter(TO_CHAR("CUSTOMER_ID")='77')

20 rows selected.
```

### 6-2 只改寫條件，沒有索引

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
SELECT /*+ GATHER_PLAN_STATISTICS */ COUNT(*), SUM(amount) FROM orders WHERE customer_id = 77;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(format => 'ALLSTATS LAST'));
```

執行結果（實測）：

```text
  COUNT(*) SUM(AMOUNT)
---------- -----------
        20      9868.8

1 row selected.

PLAN_TABLE_OUTPUT
----------------------------------------------------------------------------------------------------------------------------------
SQL_ID  1wh2kgxjbu7rw, child number 0
-------------------------------------
SELECT /*+ GATHER_PLAN_STATISTICS */ COUNT(*), SUM(amount) FROM orders
WHERE customer_id = 77

Plan hash value: 630573765

---------------------------------------------------------------------------------------
| Id  | Operation          | Name   | Starts | E-Rows | A-Rows |   A-Time   | Buffers |
---------------------------------------------------------------------------------------
|   0 | SELECT STATEMENT   |        |      1 |        |      1 |00:00:00.01 |     443 |
|   1 |  SORT AGGREGATE    |        |      1 |      1 |      1 |00:00:00.01 |     443 |
|*  2 |   TABLE ACCESS FULL| ORDERS |      1 |     20 |     20 |00:00:00.01 |     443 |
---------------------------------------------------------------------------------------

Predicate Information (identified by operation id):
---------------------------------------------------

   2 - filter("CUSTOMER_ID"=77)

20 rows selected.
```

### 6-3 加上索引

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
CREATE INDEX ix_tune_cust ON orders (customer_id, amount);
SELECT /*+ GATHER_PLAN_STATISTICS */ COUNT(*), SUM(amount) FROM orders WHERE customer_id = 77;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(format => 'ALLSTATS LAST'));
```

執行結果（實測）：

```text
Index created.

  COUNT(*) SUM(AMOUNT)
---------- -----------
        20      9868.8

1 row selected.

PLAN_TABLE_OUTPUT
----------------------------------------------------------------------------------------------------------------------------------
SQL_ID  1wh2kgxjbu7rw, child number 0
-------------------------------------
SELECT /*+ GATHER_PLAN_STATISTICS */ COUNT(*), SUM(amount) FROM orders
WHERE customer_id = 77

Plan hash value: 2686906162

-----------------------------------------------------------------------------------------------------
| Id  | Operation         | Name         | Starts | E-Rows | A-Rows |   A-Time   | Buffers | Reads  |
-----------------------------------------------------------------------------------------------------
|   0 | SELECT STATEMENT  |              |      1 |        |      1 |00:00:00.01 |       2 |      8 |
|   1 |  SORT AGGREGATE   |              |      1 |      1 |      1 |00:00:00.01 |       2 |      8 |
|*  2 |   INDEX RANGE SCAN| IX_TUNE_CUST |      1 |     20 |     20 |00:00:00.01 |       2 |      8 |
-----------------------------------------------------------------------------------------------------

Predicate Information (identified by operation id):
---------------------------------------------------

   2 - access("CUSTOMER_ID"=77)

20 rows selected.
```

### 6-4 資料傾斜與 histogram

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
EXEC DBMS_STATS.GATHER_TABLE_STATS(USER, 'ORDERS', method_opt => 'FOR ALL COLUMNS SIZE 1')
SELECT /*+ GATHER_PLAN_STATISTICS */ COUNT(*) FROM orders WHERE status = 'ERROR';
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(format => 'ALLSTATS LAST'));
EXEC DBMS_STATS.GATHER_TABLE_STATS(USER, 'ORDERS', method_opt => 'FOR COLUMNS SIZE 254 status')
SELECT /*+ GATHER_PLAN_STATISTICS */ COUNT(*) FROM orders WHERE status = 'ERROR' AND 1 = 1;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(format => 'ALLSTATS LAST'));
```

執行結果（實測）：

```text
PL/SQL procedure successfully completed.

  COUNT(*)
----------
       100

1 row selected.

PLAN_TABLE_OUTPUT
----------------------------------------------------------------------------------------------------------------------------------
SQL_ID  d6a4uzm2mjnpd, child number 0
-------------------------------------
SELECT /*+ GATHER_PLAN_STATISTICS */ COUNT(*) FROM orders WHERE status
= 'ERROR'

Plan hash value: 630573765

---------------------------------------------------------------------------------------
| Id  | Operation          | Name   | Starts | E-Rows | A-Rows |   A-Time   | Buffers |
---------------------------------------------------------------------------------------
|   0 | SELECT STATEMENT   |        |      1 |        |      1 |00:00:00.01 |     443 |
|   1 |  SORT AGGREGATE    |        |      1 |      1 |      1 |00:00:00.01 |     443 |
|*  2 |   TABLE ACCESS FULL| ORDERS |      1 |  50000 |    100 |00:00:00.01 |     443 |
---------------------------------------------------------------------------------------

Predicate Information (identified by operation id):
---------------------------------------------------

   2 - filter("STATUS"='ERROR')

20 rows selected.

PL/SQL procedure successfully completed.

  COUNT(*)
----------
       100

1 row selected.

PLAN_TABLE_OUTPUT
----------------------------------------------------------------------------------------------------------------------------------
SQL_ID  686vrshmsjm56, child number 0
-------------------------------------
SELECT /*+ GATHER_PLAN_STATISTICS */ COUNT(*) FROM orders WHERE status
...（以下省略）
```


### 6-5 用 SPM 固定已知良好的計畫

> **[環境異動]** 未在實驗環境執行，請依你的環境調整

```sql
-- 從 shared pool 載入某支 SQL 目前的計畫，成為 baseline
VARIABLE n NUMBER
EXEC :n := DBMS_SPM.LOAD_PLANS_FROM_CURSOR_CACHE(sql_id => '&sql_id')
SELECT sql_handle, plan_name, enabled, accepted, fixed FROM dba_sql_plan_baselines;
```

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `GATHER_PLAN_STATISTICS` | 記錄每步實際列數與時間，供診斷使用 |
| `ALLSTATS LAST` | 顯示最近一次執行的實際統計 |
| `method_opt ... SIZE 1` | 不建立 histogram |
| `SIZE 254` | 最多 254 個 bucket。實務通常用 `SIZE AUTO` 讓 Oracle 判斷 |

## 8. 執行結果判讀

- **6-1**：回傳 20 筆卻讀了 443 個 block，讀取量遠大於結果。`Predicate Information` 顯示 `TO_CHAR("CUSTOMER_ID")`，欄位被函數包住，**即使有一般索引也用不到**。本例 `E-Rows` 剛好準確；較複雜的函數或條件組合則常會失準。
- **6-2**：`Buffers` 仍是 443，因為還沒有索引，必須讀完整張表。**改寫讓索引有機會被使用，真正降低讀取量的是索引**。
- **6-3**：`Buffers` 大幅下降，而且計畫沒有 `TABLE ACCESS`，因為 `amount` 也在索引裡（covering index）。
- **6-4**：這裡才是典型的估算落差。沒有 histogram 時，optimizer 假設兩種狀態平均分布，估約一半；建立後估算接近實際的 100 筆。

## 9. 實務應用

向開發人員要慢 SQL 時，請對方提供：SQL 文字、bind 值、何時變慢、以前多快。有 `SQL_ID` 最好。

| 工具 | 授權 |
|---|---|
| `DBMS_XPLAN`、SQL Trace、`tkprof` | 不需額外授權 |
| SPM | SE2 有功能限制，EE 完整 |
| SQL Tuning Advisor、SQL Access Advisor、Real-Time SQL Monitoring | Tuning Pack |

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| Cost 低的 SQL 一定比較快 | Cost 是估計值，不同 SQL 之間不宜直接比較 |
| 先加 hint 再說 | Hint 是最後手段，資料改變後可能變成障礙 |
| 索引建好就會被使用 | 取決於選擇性與估算 |

## 11. 風險與注意事項

- 在正式環境建立索引會增加 DML 成本，可先建為 `INVISIBLE` 測試。
- 重新收集統計可能影響其他 SQL。先保存舊統計或使用 SPM。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「看 A-Rows 跟 E-Rows」 | 估算與實際的落差 |
| 「plan flip 了」 | 執行計畫改變 |
| 「這個走 fast full」 | INDEX FAST FULL SCAN |

## 13. 重點摘要

- 以邏輯讀評估改善效果。
- 看實際計畫，從估算落差最大處著手。
- 順序：統計、寫法、索引，最後才是 hint。

## 14. 實作練習

1. 對 `orders` 查詢 `customer_id < 5000`，比較有無索引時 optimizer 的選擇並解釋。
2. 對 6-1 的 SQL 建立 function-based index，與改寫方案比較，說明你選哪個。

<details><summary>參考答案</summary>

2. 改寫較好：不需額外索引，統計也直接可用。只有無法修改程式時才用 function-based index。

</details>

## 15. 自我測驗

1. （觀念）為什麼以 buffer gets 而不是秒數比較？
2. （情境）E-Rows=1、A-Rows=50000，且使用 Nested Loops，會有什麼問題？

<details><summary>答案與解析</summary>

1. 秒數受快取、鎖與負載影響，邏輯讀較能反映工作量。
2. Optimizer 以為外層只有一列才選 Nested Loops，實際要重複查內層五萬次。應先修正估算，再看是否改為 Hash Join。

</details>

## 16. 延伸閱讀

- [SQL Tuning Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/tgsql/index.html)
- [SQL Tuning Guide (19c)](https://docs.oracle.com/en/database/oracle/oracle-database/19/tgsql/index.html)

---

上一章：[監控、診斷與健康檢查](05-Monitoring-and-Diagnostics.md) ｜ [回首頁](../README.md) ｜ 下一章：[RMAN 備份基礎](../11-Backup-Recovery-HA/01-RMAN-Backup.md)

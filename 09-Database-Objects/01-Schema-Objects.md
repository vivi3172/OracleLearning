# 資料庫物件

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P1** | 60 分鐘 | 預備知識（非課程單元） | 需要 |

**先備章節**：[Constraint、Index 與 Execution Plan](../02-SQL/03-Constraints-Indexes-Execution-Plans.md)、[使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 說明各種 schema 物件的用途、存放位置與是否占用空間。
- 分辨 view 與 materialized view、sequence 與 identity、synonym 與 database link。
- 知道刪除表格後能不能救回來。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| View | 視圖 | 儲存起來的查詢，不存資料 |
| Materialized View（MV） | 實體化視圖 | 把查詢結果真的存下來，需要更新 |
| Sequence | 序列 | 產生不重複數字的物件 |
| Identity column | 識別欄 | 自動編號欄位，內部使用 sequence |
| Synonym | 同義詞 | 物件的別名 |
| Database Link（DB link） | 資料庫連結 | 從這個資料庫存取另一個資料庫的通道 |
| Partition | 分割 | 把大表拆成多個 segment，邏輯上仍是一張表 |
| Temporary table | 暫存表 | 資料只存在 session 或交易期間 |
| Recycle Bin | 資源回收筒 | `DROP TABLE` 後暫存的地方 |

## 3. 基本觀念

| 物件 | 是否占空間（segment） | 沒有它怎麼辦 |
|---|---|---|
| Table | 是 | — |
| Index | 是 | 查詢只能全表掃描 |
| View | 否，只有定義 | 每次重寫查詢 |
| Materialized view | 是 | 每次重算彙總 |
| Sequence | 否，定義在字典 | 自己鎖表取最大值加一，效能差 |
| Synonym | 否 | 要寫 `schema.物件` |
| Procedure、package | 否，原始碼在字典 | — |
| Database link | 否 | 用檔案或應用程式搬資料 |

## 4. 運作原理

### View 與 materialized view

查 view 時，optimizer 通常把定義與你的查詢**合併**後一起最佳化，所以 view 本身不會讓查詢變快。MV 直接讀已算好的結果，但資料可能不是最新，更新方式有 `COMPLETE`（重算）、`FAST`（只套用變更，需要 MV log）。

### Sequence 為什麼會跳號

Sequence 預設一次快取 20 個號碼在 SGA。Instance 異常關閉時，未使用的號碼就遺失；`ROLLBACK` 也不會歸還號碼。**Sequence 保證唯一，不保證連續**。需要連續編號（例如發票）時，不能直接依賴它。

### DROP TABLE 之後

表格被改名成 `BIN$...` 放進 recycle bin，空間仍被占用，可用 `FLASHBACK TABLE ... TO BEFORE DROP` 救回。空間不足時會自動清除。`PURGE` 則直接刪除。SYSTEM tablespace 中的表不進 recycle bin。

## 5. 關係圖

```mermaid
flowchart LR
    SY["Synonym emp"] --> V["View v_emp"]
    V --> T["Table employees"]
    MV["Materialized View"] -- "refresh" --> T
    IX["Index"] --- T
    SQ["Sequence"] -- "NEXTVAL" --> T
    TR["Trigger"] --- T
    DL["Database Link"] -- "table@link" --> R[("遠端資料庫")]
```

## 6. 實際操作

### 6-1 View 與 synonym

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
CREATE OR REPLACE VIEW v_emp_public AS
SELECT emp_id, emp_name, dept_id FROM employees;
CREATE OR REPLACE SYNONYM staff FOR v_emp_public;
SELECT * FROM staff WHERE dept_id = 10;
```

執行結果（實測）：

```text
View created.

Synonym created.

    EMP_ID EMP_NAME                          DEPT_ID
---------- ------------------------------ ----------
       101 Alice                                  10
       102 Bob                                    10

2 rows selected.
```

### 6-2 Sequence 與 identity

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
CREATE SEQUENCE seq_demo START WITH 100 CACHE 20;
SELECT seq_demo.NEXTVAL FROM dual;
SELECT seq_demo.NEXTVAL FROM dual;
SELECT sequence_name, cache_size, last_number FROM user_sequences WHERE sequence_name = 'SEQ_DEMO';
CREATE TABLE t_ident (id NUMBER GENERATED ALWAYS AS IDENTITY, v VARCHAR2(5));
INSERT INTO t_ident (v) VALUES ('a');
INSERT INTO t_ident (v) VALUES ('b');
SELECT * FROM t_ident;
```

執行結果（實測）：

```text
Sequence created.

   NEXTVAL
----------
       100

1 row selected.

   NEXTVAL
----------
       101

1 row selected.

SEQUENCE_NAME
--------------------------------------------------------------------------------------------------------------------------------
CACHE_SIZE LAST_NUMBER
---------- -----------
SEQ_DEMO
        20         120

1 row selected.

Table created.

1 row created.

1 row created.

        ID V
---------- -----
         1 a
         2 b

2 rows selected.
```

### 6-3 Materialized view

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
CREATE MATERIALIZED VIEW mv_order_sum
REFRESH COMPLETE ON DEMAND AS
SELECT status, COUNT(*) cnt, SUM(amount) amt FROM orders GROUP BY status;
SELECT * FROM mv_order_sum;
DELETE FROM orders WHERE order_id = 1;
COMMIT;
SELECT status, cnt FROM mv_order_sum ORDER BY 1;
EXEC DBMS_MVIEW.REFRESH('MV_ORDER_SUM', 'C')
SELECT status, cnt FROM mv_order_sum ORDER BY 1;
```

執行結果（實測）：

```text
Materialized view created.

STATU        CNT        AMT
----- ---------- ----------
DONE       99900   49950000
ERROR        100      49500

2 rows selected.

1 row deleted.

Commit complete.

STATU        CNT
----- ----------
DONE       99900
ERROR        100

2 rows selected.

PL/SQL procedure successfully completed.

STATU        CNT
----- ----------
DONE       99899
ERROR        100

2 rows selected.
```

### 6-4 誤刪表格與救回

> **[依情境判斷]** 執行身分：`LAB @ FREEPDB1`

```sql
DROP TABLE t_ident;
COL original_name FORMAT a14
SELECT object_name, original_name, type, can_undrop FROM user_recyclebin;
FLASHBACK TABLE t_ident TO BEFORE DROP;
SELECT COUNT(*) FROM t_ident;
```

執行結果（實測）：

```text
Table dropped.

OBJECT_NAME            ORIGINAL_NAME  TYPE                      CAN
---------------------- -------------- ------------------------- ---
BIN$Y+ZpqjFyH7TgYwIAEq T_IDENT        TABLE                     YES
zUIQ==$0

1 row selected.

Flashback complete.

  COUNT(*)
----------
         2

1 row selected.
```

### 6-5 取得物件的建立語法

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
SELECT DBMS_METADATA.GET_DDL('SEQUENCE', 'SEQ_DEMO') AS ddl FROM dual;
```

執行結果（實測）：

```text
DDL
--------------------------------------------------------------------------------

   CREATE SEQUENCE  "LAB"."SEQ_DEMO"  MINVALUE 1 MAXVALUE 9
999999999999999999999999999 INCREMENT BY
 1 START WITH 120 CACHE 20 NOORDER  NOCY
CLE  NOKEEP  NOSCALE  GLOBAL

1 row selected.
```


### 6-6 Database link

> **[環境異動]** 未在實驗環境執行，請依你的環境調整

```sql
CREATE DATABASE LINK sales_link CONNECT TO report_ro IDENTIFIED BY "密碼" USING 'SALES_ALIAS';
SELECT COUNT(*) FROM orders@sales_link;
```

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `CREATE OR REPLACE` | 取代並保留授權 |
| `NEXTVAL` / `CURRVAL` | 下一個值／本 session 最近取得的值 |
| `CACHE n` | 預先配置數量，越大效能越好，異常時跳號越多 |
| `USING 'ALIAS'` | 由**伺服器端**的 `tnsnames.ora` 解析 |
| `DBMS_METADATA.GET_DDL` | 名稱要大寫 |

## 8. 執行結果判讀

- **6-2**：`LAST_NUMBER` 是 120，不是 101，因為快取已預留到 119。
- **6-3**：刪除資料後 MV 仍是舊值，refresh 之後才更新。
- **6-4**：`CAN_UNDROP=YES` 表示可救回。索引救回後可能保留 `BIN$` 名稱，需要手動改名。

## 9. 實務應用

- 用 view 隱藏薪資等敏感欄位，只授權 view。
- 用 synonym 讓程式不必寫死 schema 名稱。
- 變更前用 `GET_DDL` 備份物件定義。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| View 可以加快查詢 | 一般 view 只是語法重用 |
| Synonym 會附帶權限 | 仍要另外授權底層物件 |
| Sequence 號碼一定連續 | 會跳號 |
| Recycle bin 可代替備份 | 空間不足會自動清除，且只救得了 DROP |

## 11. 風險與注意事項

- `DROP TABLE ... PURGE` 與 `TRUNCATE` 不進 recycle bin。
- Public database link 等於開放給所有人，要避免；連結使用的帳號只給必要權限。
- 刪除父表時使用 `CASCADE CONSTRAINTS` 會移除子表的外鍵，影響資料完整性。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「flashback 到 before drop」 | 從 recycle bin 救回 |
| 「MV 還沒 refresh」 | 內容不是最新 |

## 13. 重點摘要

- 只有 table、index、MV 等會占用 segment。
- View 是定義，MV 是資料。
- Sequence 唯一但不連續。

## 14. 實作練習

1. 建立只顯示 IT 部門的 view，加上 `WITH CHECK OPTION`，嘗試把員工改到其他部門。
2. 刪除同名的表兩次，觀察 recycle bin 救回哪一個。

<details><summary>參考答案</summary>

1. 得到 ORA-01402，因為修改後的列不符合 view 條件。
2. 預設救回最近刪除的那個。要指定較舊的，使用 `BIN$...` 名稱。

</details>

## 15. 自我測驗

1. （觀念）`ROLLBACK` 會把 sequence 號碼還回去嗎？
2. （情境）使用者有 synonym，查詢時卻得到 ORA-00942，為什麼？

<details><summary>答案與解析</summary>

1. 不會，取號獨立於交易。
2. Synonym 只是別名，使用者沒有底層物件的權限，或目標物件不存在。

</details>

## 16. 延伸閱讀

- [Database Concepts (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/cncpt/index.html)：Partitions, Views, and Other Schema Objects
- [Database Administrator's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/admin/index.html)：Managing Views, Sequences, and Synonyms

---

上一章：[Profile、資源限制與稽核](../08-Security/02-Profiles-and-Auditing.md) ｜ [回首頁](../README.md) ｜ 下一章：[資料字典與動態效能視圖](02-Data-Dictionary.md)

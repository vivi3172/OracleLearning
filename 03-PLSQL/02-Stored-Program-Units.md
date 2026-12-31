# Procedure、Function、Package 與 Trigger

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P1** | 75 分鐘 | 預備知識（非課程單元） | 需要 |

**先備章節**：[PL/SQL 基礎](01-PLSQL-Fundamentals.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 區分 procedure、function、package、trigger 的用途。
- 看懂 package specification 與 body，理解為什麼要拆成兩部分。
- 處理編譯錯誤與 INVALID 物件，這是 patch 或升級後的例行工作。
- 正確使用 dynamic SQL。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| Stored program unit | 儲存程式單元 | 編譯後存在資料庫內的 PL/SQL |
| Procedure | 程序 | 執行一項工作，用 `OUT` 參數回傳 |
| Function | 函數 | 必須 `RETURN` 一個值，可在 SQL 中使用 |
| Package | 套件 | 把相關程式與變數組合在一起 |
| Specification / Body | 規格／主體 | 對外介面／實作內容 |
| Trigger | 觸發程序 | 事件發生時自動執行 |
| Dynamic SQL | 動態 SQL | 執行時才組合出來的 SQL |
| VALID / INVALID | 有效／失效 | 物件是否編譯成功且相依關係仍成立 |
| Definer's / Invoker's rights | 定義者／呼叫者權限 | 執行時使用擁有者或呼叫者的權限 |

## 3. 基本觀念

| 類型 | 有回傳值 | 可用在 SELECT | 如何執行 |
|---|---|---|---|
| Procedure | 用 `OUT` 參數 | 不行 | `EXEC p` 或在 block 中呼叫 |
| Function | 必須 | 可以（有限制） | 運算式或 SQL |
| Package | 視成員而定 | 視成員而定 | `pkg.成員` |
| Trigger | 無 | 不適用 | 事件自動觸發 |

Package 類似 C# 的靜態類別：specification 是 public 介面，body 是實作，只寫在 body 的成員相當於 private。Oracle 內建功能大多以 package 提供，名稱多以 `DBMS_` 或 `UTL_` 開頭。

## 4. 運作原理

### 為什麼 spec 與 body 要分開

其他程式只依賴 **specification**。修改 body 時介面沒變，依賴者維持 VALID；修改 specification 才會讓依賴者失效。這就是大型系統偏好 package 而非獨立 procedure 的原因。

### INVALID 是怎麼來的

Oracle 記錄物件間的相依關係。底層物件改變，例如刪除欄位、重建 view，依賴它的物件會被標記為 `INVALID`。**INVALID 不等於壞掉**：下次被呼叫時 Oracle 會自動嘗試重新編譯，成功就變回 VALID。真正的問題是「重新編譯後仍然 INVALID」。

### 角色權限在 stored program 中不生效

Definer's rights 的程式單元在編譯與執行時，**不承認透過 role 取得的權限**。所以會出現「SQL\*Plus 查得到，寫進 procedure 卻 ORA-00942」。解法是直接 `GRANT` 給擁有者。

## 5. 相依關係圖

```mermaid
flowchart LR
    T["TABLE employees"] --> S["PACKAGE spec hr_pkg"]
    T --> B["PACKAGE BODY hr_pkg"]
    S --> B
    S --> P["PROCEDURE monthly_job"]
    B -. "修改 body 不影響" .-> P
    T -- "DML 事件" --> G["TRIGGER trg_emp_audit"]
    G --> A["TABLE emp_audit"]
```

## 6. 實際操作

### 6-1 Procedure 與 Function

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
SET SERVEROUTPUT ON
CREATE OR REPLACE FUNCTION annual_pay (p_emp_id IN NUMBER) RETURN NUMBER IS
  v_total NUMBER;
BEGIN
  SELECT salary * 12 + NVL(bonus, 0) INTO v_total
  FROM   employees WHERE emp_id = p_emp_id;
  RETURN v_total;
END annual_pay;
/
CREATE OR REPLACE PROCEDURE raise_salary (
  p_emp_id IN  NUMBER,
  p_pct    IN  NUMBER DEFAULT 5,
  p_new    OUT NUMBER
) IS
BEGIN
  UPDATE employees SET salary = salary * (1 + p_pct / 100)
  WHERE  emp_id = p_emp_id
  RETURNING salary INTO p_new;
  IF SQL%ROWCOUNT = 0 THEN
    RAISE_APPLICATION_ERROR(-20001, '找不到員工 ' || p_emp_id);
  END IF;
END raise_salary;
/
SELECT emp_name, annual_pay(emp_id) AS annual FROM employees WHERE dept_id = 10;

DECLARE
  v_new NUMBER;
BEGIN
  raise_salary(p_emp_id => 102, p_new => v_new);
  DBMS_OUTPUT.PUT_LINE('新薪資：' || v_new);
  ROLLBACK;
END;
/
```

執行結果（實測）：

```text
Function created.

Procedure created.

EMP_NAME                           ANNUAL
------------------------------ ----------
Alice                             1085000
Bob                                864000

2 rows selected.

新薪資：75600

PL/SQL procedure successfully completed.
```

### 6-2 Package

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
CREATE OR REPLACE PACKAGE hr_pkg AS
  FUNCTION headcount (p_dept_id NUMBER) RETURN NUMBER;
  PROCEDURE report;
END hr_pkg;
/
CREATE OR REPLACE PACKAGE BODY hr_pkg AS
  g_calls NUMBER := 0;   -- 只在 body 宣告，外部看不到

  FUNCTION headcount (p_dept_id NUMBER) RETURN NUMBER IS
    n NUMBER;
  BEGIN
    g_calls := g_calls + 1;
    SELECT COUNT(*) INTO n FROM employees WHERE dept_id = p_dept_id;
    RETURN n;
  END;

  PROCEDURE report IS
  BEGIN
    FOR d IN (SELECT * FROM departments ORDER BY dept_id) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(d.dept_name, 10) || headcount(d.dept_id));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('呼叫次數 ' || g_calls);
  END;
END hr_pkg;
/
SET SERVEROUTPUT ON
EXEC hr_pkg.report
```

執行結果（實測）：

```text
Package created.

Package body created.

IT        2
SALES     2
FINANCE   1
LEGAL     0
呼叫次數 4

PL/SQL procedure successfully completed.
```

### 6-3 Trigger

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
CREATE TABLE emp_audit (emp_id NUMBER, old_sal NUMBER, new_sal NUMBER, who VARCHAR2(30), at DATE);

CREATE OR REPLACE TRIGGER trg_emp_audit
AFTER UPDATE OF salary ON employees
FOR EACH ROW
WHEN (NEW.salary <> OLD.salary)
BEGIN
  INSERT INTO emp_audit VALUES (:OLD.emp_id, :OLD.salary, :NEW.salary, USER, SYSDATE);
END;
/
UPDATE employees SET salary = salary + 1000 WHERE dept_id = 20;
SELECT * FROM emp_audit;
ROLLBACK;
```

執行結果（實測）：

```text
Table created.

Trigger created.

2 rows updated.

    EMP_ID    OLD_SAL    NEW_SAL WHO                            AT
---------- ---------- ---------- ------------------------------ ------------------
       103      65000      66000 LAB                            31-DEC-26
       104      58000      59000 LAB                            31-DEC-26

2 rows selected.

Rollback complete.
```

### 6-4 編譯錯誤

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
CREATE OR REPLACE PROCEDURE bad_proc IS
BEGIN
  SELECT no_such_col FROM employees;
END;
/
SHOW ERRORS
```

執行結果（實測）：

```text
Warning: Procedure created with compilation errors.

Errors for PROCEDURE BAD_PROC:

LINE/COL ERROR
-------- -----------------------------------------------------------------
3/3      PL/SQL: SQL Statement ignored
3/10     PL/SQL: ORA-00904: "NO_SUCH_COL": invalid identifier
```

### 6-5 INVALID 物件的產生與重新編譯

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
CREATE TABLE t_dep (a NUMBER, b NUMBER);
CREATE OR REPLACE PROCEDURE p_dep IS n NUMBER; BEGIN SELECT MAX(b) INTO n FROM t_dep; END;
/
ALTER TABLE t_dep DROP COLUMN b;
COL object_name FORMAT a15
SELECT object_name, object_type, status FROM user_objects WHERE status = 'INVALID';
ALTER TABLE t_dep ADD (b NUMBER);
ALTER PROCEDURE p_dep COMPILE;
SELECT object_name, status FROM user_objects WHERE object_name = 'P_DEP';
```

執行結果（實測）：

```text
Table created.

Procedure created.

Table altered.

OBJECT_NAME     OBJECT_TYPE             STATUS
--------------- ----------------------- -------
BAD_PROC        PROCEDURE               INVALID
P_DEP           PROCEDURE               INVALID

2 rows selected.

Table altered.

Procedure altered.

OBJECT_NAME     STATUS
--------------- -------
P_DEP           VALID

1 row selected.
```

### 6-6 Dynamic SQL

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
SET SERVEROUTPUT ON
DECLARE
  v_cnt NUMBER;
BEGIN
  FOR t IN (SELECT table_name FROM user_tables
            WHERE table_name IN ('EMPLOYEES', 'DEPARTMENTS') ORDER BY 1) LOOP
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ' || DBMS_ASSERT.SIMPLE_SQL_NAME(t.table_name) INTO v_cnt;
    DBMS_OUTPUT.PUT_LINE(t.table_name || '=' || v_cnt);
  END LOOP;
  EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM employees WHERE salary > :1' INTO v_cnt USING 60000;
  DBMS_OUTPUT.PUT_LINE('高於 60000：' || v_cnt);
END;
/
```

執行結果（實測）：

```text
DEPARTMENTS=4
EMPLOYEES=6
高於 60000：4

PL/SQL procedure successfully completed.
```


### 6-7 DBA 批次重新編譯

> **[依情境判斷]** 未在實驗環境執行，請依你的環境調整

```sql
-- 通常在 patch、升級或大量變更後執行；會占用 CPU，應選離峰時段
@?/rdbms/admin/utlrp.sql
```

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `CREATE OR REPLACE` | 直接取代並**保留既有授權**，優於先 DROP 再 CREATE |
| `IN` / `OUT` / `IN OUT` | 傳入（唯讀）／傳出／雙向 |
| `p_emp_id => 102` | 具名參數，可略過有預設值的參數 |
| `:OLD`、`:NEW` | Trigger 內的異動前後值。`WHEN` 條件中**不加冒號** |
| `USING` | 帶入 bind variable。表名、欄名不能用 bind，只能串接，因此要用 `DBMS_ASSERT` 驗證 |
| `?` | SQL\*Plus 中代表 `$ORACLE_HOME` |
| `utlrp.sql` | 重新編譯所有 INVALID 物件 |

## 8. 執行結果判讀

- **6-2**：`g_calls` 在同一個 session 內會保留數值，這是 package 狀態。Body 重新編譯後，舊 session 再呼叫可能得到 ORA-04068。
- **6-4**：`created with compilation errors` 表示物件**已經建立但 INVALID**，並非沒有建立。`SHOW ERRORS` 列出行號與原因。這裡會看到 ORA-00904 欄位不存在，也可能提醒缺少 `INTO`。
- **6-5**：欄位補回並編譯後，狀態恢復為 `VALID`。

## 9. 實務應用

- Patch 前先記錄 INVALID 物件清單，patch 後比對，只處理**新增**的失效物件。
- 用 trigger 實作簡單異動紀錄；若目的是資安稽核，應改用 [unified auditing](../08-Security/02-Profiles-and-Auditing.md)。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| INVALID 物件一定要立刻處理 | 多數在下次使用時自動編譯，重點是編譯後仍失效的物件 |
| 有 `SELECT` 權限的 role 就能寫 procedure | Definer's rights 程式不認 role，需直接授權 |
| Trigger 適合放所有商業邏輯 | 執行過程隱藏，難除錯，也影響 DML 效能 |
| Function 可以在 SELECT 中修改資料 | 會得到 ORA-14551 |

## 11. 風險與注意事項

- 尖峰時段重新編譯被大量使用的 package，可能造成 library cache lock 等待。
- Dynamic SQL 串接外部輸入會有 SQL injection 風險。值用 bind，名稱用 `DBMS_ASSERT`。
- LOGON trigger 寫錯可能導致一般使用者無法登入。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「跑一下 utlrp」 | 重新編譯 INVALID 物件 |
| 「這個 package body invalid」 | 實作部分編譯失敗，spec 可能仍有效 |
| 「definer's rights」 | 用擁有者的權限執行 |

## 13. 重點摘要

- Spec 是介面，body 是實作；改 body 不影響依賴者。
- INVALID 多半可自動恢復，要找的是編譯後仍失敗者。
- Role 權限在 definer's rights 程式中無效。
- 動態 SQL 的值用 bind，名稱要驗證。

## 14. 實作練習

1. 在 `hr_pkg` 加入 procedure `transfer(p_emp_id, p_dept_id)`，部門不存在時丟出自訂錯誤。
2. 只修改 body，確認呼叫 `hr_pkg` 的其他程序仍為 VALID。

<details><summary>參考答案</summary>

1. 在 `UPDATE` 外包一層例外處理。ORA-02291 沒有預設名稱，需要宣告：`e_no_parent EXCEPTION; PRAGMA EXCEPTION_INIT(e_no_parent, -2291);`，再於 `WHEN e_no_parent` 呼叫 `RAISE_APPLICATION_ERROR`。
2. 用 `SELECT object_name, object_type, status FROM user_objects` 前後比較。

</details>

## 15. 自我測驗

1. （觀念）為什麼 package 比獨立 procedure 不容易造成連鎖失效？
2. （觀念）`:NEW` 在 DELETE trigger 中的值是什麼？
3. （情境）使用者透過 role 有表的 SELECT 權限，在 SQL\*Plus 正常，但建立 procedure 出現 ORA-00942，怎麼處理？
4. （情境）套用 RU 後發現 12 個 INVALID 物件，第一步做什麼？

<details><summary>答案與解析</summary>

1. 依賴者只依賴 spec，修改 body 不影響它們。
2. NULL，因為刪除後沒有新值。
3. 把物件權限直接授予 procedure 擁有者：`GRANT SELECT ON ... TO 使用者`。
4. 與 patch 前清單比對，再執行 `utlrp.sql`，最後用 `DBA_ERRORS` 檢查仍失效者的原因。

</details>

## 16. 延伸閱讀

- [PL/SQL Language Reference (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/lnpls/index.html)
- [Get Started with Database Development (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/tdddg/index.html)

---

上一章：[PL/SQL 基礎](01-PLSQL-Fundamentals.md) ｜ [回首頁](../README.md) ｜ 下一章：[Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md)

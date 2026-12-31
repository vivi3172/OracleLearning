# Oracle SQL 與 PL/SQL 速查表

完整說明見 [Oracle SQL 基礎](../02-SQL/01-SQL-Fundamentals.md)、[PL/SQL 基礎](../03-PLSQL/01-PLSQL-Fundamentals.md)。DML 與 DDL 皆屬環境異動，`TRUNCATE`、`DROP` 屬高風險操作。

## 敘述分類

| 類別 | 指令 | 提交行為 |
|---|---|---|
| DQL | `SELECT` | 不影響交易 |
| DML | `INSERT`、`UPDATE`、`DELETE`、`MERGE` | 需要自己 `COMMIT` |
| DDL | `CREATE`、`ALTER`、`DROP`、`TRUNCATE` | **前後自動 COMMIT** |
| DCL | `GRANT`、`REVOKE` | 自動 COMMIT |
| TCL | `COMMIT`、`ROLLBACK`、`SAVEPOINT` | — |

## 查詢

```sql
SELECT d.dept_name, COUNT(*) AS cnt, AVG(e.salary) AS avg_sal
FROM   employees e
LEFT   JOIN departments d ON d.dept_id = e.dept_id
WHERE  e.hire_date >= DATE '2024-01-01'
GROUP  BY d.dept_name
HAVING COUNT(*) > 1
ORDER  BY avg_sal DESC NULLS LAST
FETCH  FIRST 10 ROWS ONLY;
```

## 常用函數與 MSSQL 對照

| 用途 | Oracle | MSSQL |
|---|---|---|
| NULL 取代 | `NVL(a,b)`、`COALESCE` | `ISNULL`、`COALESCE` |
| 現在時間 | `SYSDATE`、`SYSTIMESTAMP` | `GETDATE()` |
| 加一天、加一月 | `d + 1`、`ADD_MONTHS(d,1)` | `DATEADD` |
| 去掉時間 | `TRUNC(d)` | `CAST(d AS date)` |
| 日期轉字串 | `TO_CHAR(d,'YYYY-MM-DD HH24:MI:SS')` | `FORMAT`、`CONVERT` |
| 字串轉日期 | `TO_DATE('2026-01-31','YYYY-MM-DD')` | `CAST` |
| 字串相接 | `a \|\| b` | `a + b` |
| 子字串、長度 | `SUBSTR`、`LENGTH` | `SUBSTRING`、`LEN` |
| 尋找位置 | `INSTR(s,'x')` | `CHARINDEX('x',s)` |
| 列轉字串 | `LISTAGG(a,',') WITHIN GROUP (ORDER BY a)` | `STRING_AGG` |
| 前 N 筆 | `FETCH FIRST n ROWS ONLY` | `TOP (n)` |

`TO_CHAR` 的分鐘是 `MI`，`MM` 是月份。

## 資料型別

| Oracle | 說明 | MSSQL |
|---|---|---|
| `VARCHAR2(n)` | 預設依 byte 計，建議寫 `VARCHAR2(n CHAR)` | `varchar` |
| `NVARCHAR2(n)` | 國家字元集 | `nvarchar` |
| `NUMBER(p,s)` | 精確數值 | `decimal`、`int` |
| `DATE` | **含時分秒** | `datetime2(0)` |
| `TIMESTAMP` | 含小數秒 | `datetime2` |
| `CLOB`、`BLOB` | 大型文字、二進位 | `varchar(max)`、`varbinary(max)` |
| `BOOLEAN` | 欄位型別自 23ai 起 | `bit` |

空字串 `''` 在 Oracle 等於 `NULL`。

## MERGE

```sql
MERGE INTO target t
USING source s ON (t.id = s.id)
WHEN MATCHED THEN UPDATE SET t.val = s.val
WHEN NOT MATCHED THEN INSERT (id, val) VALUES (s.id, s.val);
```

## 交易

```sql
SAVEPOINT before_fix;
UPDATE accounts SET balance = balance - 100 WHERE acc_id = 1;
ROLLBACK TO before_fix;
COMMIT;
```

## 執行計畫

```sql
SELECT /*+ GATHER_PLAN_STATISTICS */ COUNT(*) FROM orders WHERE customer_id = 77;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(format => 'ALLSTATS LAST'));
```

SQL\*Plus 若設定了 `SERVEROUTPUT ON`，要先關閉，否則會看到別的 SQL 的計畫。

## PL/SQL 骨架

```sql
SET SERVEROUTPUT ON
DECLARE
  v_name employees.emp_name%TYPE;
BEGIN
  SELECT emp_name INTO v_name FROM employees WHERE emp_id = 101;
  DBMS_OUTPUT.PUT_LINE(v_name);
  FOR r IN (SELECT dept_id, dept_name FROM departments) LOOP
    DBMS_OUTPUT.PUT_LINE(r.dept_id || ' ' || r.dept_name);
  END LOOP;
EXCEPTION
  WHEN NO_DATA_FOUND THEN DBMS_OUTPUT.PUT_LINE('查無資料');
END;
/
```

| 情況 | 指令 |
|---|---|
| 看編譯錯誤 | `SHOW ERRORS` 或查 `USER_ERRORS` |
| 重新編譯 | `ALTER PROCEDURE p COMPILE;` |
| 執行 procedure | `EXEC p(1)` |

最後的 `/` 代表送出執行，漏掉時 SQL\*Plus 會一直等待輸入。

## SQL\*Plus 顯示設定

```text
SET LINESIZE 150 PAGESIZE 100
COL file_name FORMAT a50
SET TIMING ON
SPOOL /tmp/out.log
SPOOL OFF
```

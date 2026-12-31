# PL/SQL 基礎

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P0** | 90 分鐘 | 預備知識（非課程單元） | 需要 |

**先備章節**：[Oracle SQL 基礎](../02-SQL/01-SQL-Fundamentals.md)、[交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 說明 SQL 與 PL/SQL 的分工，看懂一段 anonymous block。
- 使用變數、條件、迴圈、`SELECT INTO`、cursor 與例外處理。
- 用 C# 與 T-SQL 的經驗快速對照語法。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| PL/SQL | Procedural Language/SQL | Oracle 的程序化語言，相當於 T-SQL 的程式化部分 |
| Block | 區塊 | 程式的基本單位：`DECLARE`、`BEGIN`、`EXCEPTION`、`END` |
| Anonymous block | 匿名區塊 | 沒有名稱、不儲存、立即執行的 block |
| `%TYPE` / `%ROWTYPE` | 型別錨定 | 變數型別跟著欄位或整列走 |
| Cursor | 游標 | 指向一個查詢執行狀態的控制結構 |
| Implicit / Explicit cursor | 隱含／明確游標 | Oracle 自動管理／自己宣告並控制 |
| Exception | 例外 | 執行期錯誤，類似 C# 的 Exception |
| Bind variable | 繫結變數 | SQL 中的參數位置，值在執行時帶入 |
| `DBMS_OUTPUT` | 輸出套件 | 把文字放進緩衝區，由用戶端顯示 |

## 3. 基本觀念

SQL 描述「要什麼資料」，沒有變數、迴圈與錯誤處理；PL/SQL 補上這些能力。它在**資料庫伺服器內**執行，處理大量資料時不必來回傳輸。

DBA 會用到的場合很多：自動化維護腳本、`DBMS_SCHEDULER` 工作、`DBMS_STATS` 等管理套件都以 PL/SQL 呼叫。課程把它列為預備知識，不是要你寫系統，而是要看得懂 `BEGIN DBMS_xxx...; END; /`。

### 與 C#、T-SQL 對照

| 觀念 | C# | T-SQL | PL/SQL |
|---|---|---|---|
| 指派 | `x = 1` | `SET @x = 1` | `x := 1` |
| 相等比較 | `==` | `=` | `=` |
| 常數 | `const` | 無 | `CONSTANT` |
| 例外 | `try/catch` | `TRY/CATCH` | `EXCEPTION WHEN` |
| 空值判斷 | `== null` | `IS NULL` | `IS NULL` |
| 輸出參數 | `out` | `OUTPUT` | `OUT` |
| 類別／命名空間 | `class` | 無 | 最接近的是 package |

## 4. 運作原理

PL/SQL engine 執行程序邏輯，遇到 SQL 敘述就交給 SQL engine，這叫 **context switch**。在迴圈內逐列執行 SQL，會產生大量切換，所以有兩個原則：

1. 能用一句 SQL 完成，就不要寫迴圈。
2. 必須逐筆時，用 `BULK COLLECT` 與 `FORALL` 批次處理。

靜態 SQL 中的 PL/SQL 變數會自動成為 bind variable，因此天生有利於共用執行計畫，也能防止 SQL injection。

### 例外的傳播

錯誤發生後，**立即跳離** `BEGIN` 區段，不會回到出錯的下一行。目前 block 沒有處理時，就往外層傳播，最後傳給呼叫端。

## 5. 流程圖

```mermaid
flowchart TD
    A["DECLARE<br/>宣告變數（選用）"] --> B["BEGIN<br/>執行邏輯"]
    B --> C{"發生例外？"}
    C -- 否 --> E["END"]
    C -- 是 --> D{"EXCEPTION 有<br/>符合的 WHEN？"}
    D -- 有 --> F["執行處理程式"] --> E
    D -- 沒有 --> G["往外層傳播"]
```

## 6. 實際操作

### 6-1 第一個 block

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
SET SERVEROUTPUT ON
DECLARE
  c_rate   CONSTANT NUMBER := 1.1;
  v_name   employees.emp_name%TYPE;
  v_salary employees.salary%TYPE;
BEGIN
  SELECT emp_name, salary INTO v_name, v_salary
  FROM   employees
  WHERE  emp_id = 101;
  DBMS_OUTPUT.PUT_LINE(v_name || ' 調薪後：' || v_salary * c_rate);
END;
/
```

執行結果（實測）：

```text
Alice 調薪後：99000

PL/SQL procedure successfully completed.
```

### 6-2 IF、CASE、LOOP

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
SET SERVEROUTPUT ON
DECLARE
  v_grade VARCHAR2(10);
BEGIN
  FOR r IN (SELECT emp_name, salary, bonus FROM employees ORDER BY salary DESC) LOOP
    v_grade := CASE WHEN r.salary >= 80000 THEN 'A'
                    WHEN r.salary >= 60000 THEN 'B'
                    ELSE 'C' END;
    IF r.bonus IS NULL THEN
      v_grade := v_grade || '*';
    ELSIF r.bonus > 6000 THEN
      v_grade := v_grade || '+';
    END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(r.emp_name, 8) || v_grade);
  END LOOP;
END;
/
```

執行結果（實測）：

```text
Alice   A
Emma    A*
Bob     B*
Carol   B+
David   C
Frank   C*

PL/SQL procedure successfully completed.
```

### 6-3 SELECT INTO 的兩個典型例外

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
SET SERVEROUTPUT ON
DECLARE
  v_name employees.emp_name%TYPE;
BEGIN
  SELECT emp_name INTO v_name FROM employees WHERE emp_id = 9999;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('查無此員工');
END;
/

DECLARE
  v_name employees.emp_name%TYPE;
BEGIN
  SELECT emp_name INTO v_name FROM employees WHERE dept_id = 10;
END;
/
```

執行結果（實測）：

```text
查無此員工

PL/SQL procedure successfully completed.

DECLARE
*
ERROR at line 1:
ORA-01422: exact fetch returned more than the requested number of rows (1)
Help: https://docs.oracle.com/error-help/db/ora-01422/
```

### 6-4 明確 cursor

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
SET SERVEROUTPUT ON
DECLARE
  CURSOR c_emp (p_dept NUMBER) IS
    SELECT emp_name FROM employees WHERE dept_id = p_dept ORDER BY emp_id;
  v_name employees.emp_name%TYPE;
BEGIN
  OPEN c_emp(20);
  LOOP
    FETCH c_emp INTO v_name;
    EXIT WHEN c_emp%NOTFOUND;
    DBMS_OUTPUT.PUT_LINE(c_emp%ROWCOUNT || '. ' || v_name);
  END LOOP;
  CLOSE c_emp;
END;
/
```

執行結果（實測）：

```text
1. Carol
2. David

PL/SQL procedure successfully completed.
```

### 6-5 交易與完整的錯誤處理

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
SET SERVEROUTPUT ON
DECLARE
  e_not_enough EXCEPTION;
  v_balance    accounts.balance%TYPE;
  v_amount     NUMBER := 9999;
BEGIN
  SELECT balance INTO v_balance FROM accounts WHERE acct_id = 1 FOR UPDATE;
  IF v_balance < v_amount THEN
    RAISE e_not_enough;
  END IF;
  UPDATE accounts SET balance = balance - v_amount WHERE acct_id = 1;
  UPDATE accounts SET balance = balance + v_amount WHERE acct_id = 2;
  COMMIT;
EXCEPTION
  WHEN e_not_enough THEN
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('餘額不足，目前餘額 ' || v_balance);
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END;
/
```

執行結果（實測）：

```text
餘額不足，目前餘額 1000

PL/SQL procedure successfully completed.
```

## 7. 指令解析

| 語法 | 說明 |
|---|---|
| `:=` | 指派。`=` 是比較 |
| `/` | SQL\*Plus 指令，表示執行剛輸入的 block。必須獨立一行 |
| `SET SERVEROUTPUT ON` | 要求用戶端顯示 `DBMS_OUTPUT`，沒設定就看不到內容 |
| `FOR r IN (SELECT ...) LOOP` | 自動開啟、讀取、關閉 cursor，最推薦的寫法 |
| `%NOTFOUND`、`%ROWCOUNT` | Cursor 屬性。隱含 cursor 用 `SQL%ROWCOUNT` |
| `RAISE` | 單獨使用時把目前例外原樣往外丟 |
| `RAISE_APPLICATION_ERROR(-20001, '訊息')` | 自訂錯誤，編號範圍 -20000 到 -20999 |
| `SQLERRM`、`SQLCODE` | 目前錯誤的訊息與代碼 |

## 8. 執行結果判讀

- `PL/SQL procedure successfully completed.` 只表示 block 沒有未處理的例外，**不代表業務邏輯正確**。6-3 第一段與 6-5 都處理了錯誤，仍會顯示成功。
- 6-3 第二段得到 ORA-01422，因為部門 10 有兩人，`SELECT INTO` 只能接受剛好一列。很多版本與情境會再附上 `ORA-06512: at line N` 指出行號，由 `DECLARE` 那行開始計算；本次 26ai 實測輸出沒有這一行。

## 9. 實務應用

- 批次重建 INVALID 物件、清理歷史資料、逐一檢查 PDB 狀態。
- 呼叫管理套件：`BEGIN DBMS_STATS.GATHER_SCHEMA_STATS('LAB'); END;`。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| `WHEN OTHERS THEN NULL` 讓程式更穩定 | 這會吞掉所有錯誤，問題完全查不到。至少要記錄再 `RAISE` |
| PL/SQL 會自動 COMMIT | 不會。結束 block 後交易仍未提交 |
| `DBMS_OUTPUT` 會即時顯示 | 整個 block 結束後才由用戶端取回 |
| Block 裡可以直接寫 DDL | 不行，要用 [dynamic SQL](02-Stored-Program-Units.md) |
| `SELECT` 可直接輸出結果 | 與 T-SQL 不同，必須 `INTO` 或用 cursor |

## 11. 風險與注意事項

- 在迴圈中 `COMMIT` 可能造成 ORA-01555，失敗後也難以判斷做到哪裡。
- 變數名稱若與欄位同名，SQL 內優先解釋為**欄位**：`WHERE emp_id = emp_id` 會符合全部資料。請用 `v_`、`p_` 前綴。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「跑一個 anonymous block」 | 執行 `BEGIN ... END; /` |
| 「unhandled exception」 | 沒有對應的 `WHEN` 處理 |
| 「記得打斜線」 | SQL\*Plus 要用 `/` 才會執行 block |

## 13. 重點摘要

- Block 結構是 DECLARE、BEGIN、EXCEPTION、END。
- `SELECT INTO` 必須剛好一列。
- 例外發生後直接跳離，不會返回原處。
- 優先用單句 SQL，必要時才寫迴圈。

## 14. 實作練習

1. 寫一個 block，輸出每個部門名稱與人數。
2. 修改 6-3 第二段，處理 `TOO_MANY_ROWS`。

> **[唯讀查詢]** 執行身分：`LAB @ FREEPDB1`

```sql
-- 練習 1 參考解答
SET SERVEROUTPUT ON
BEGIN
  FOR r IN (SELECT d.dept_name, COUNT(e.emp_id) cnt
            FROM departments d LEFT JOIN employees e ON e.dept_id = d.dept_id
            GROUP BY d.dept_name ORDER BY 1) LOOP
    DBMS_OUTPUT.PUT_LINE(r.dept_name || ': ' || r.cnt);
  END LOOP;
END;
/
```

執行結果（實測）：

```text
FINANCE: 1
IT: 2
LEGAL: 0
SALES: 2

PL/SQL procedure successfully completed.
```

練習 2：加上 `EXCEPTION WHEN TOO_MANY_ROWS THEN DBMS_OUTPUT.PUT_LINE('超過一筆');`。

## 15. 自我測驗

1. （觀念）`%TYPE` 的好處是什麼？
2. （觀念）`WHEN OTHERS THEN NULL` 為什麼危險？
3. （情境）執行 block 後顯示成功，但看不到任何輸出，先檢查什麼？
4. （情境）迴圈逐筆更新 100 萬列非常慢，怎麼改善？

<details><summary>答案與解析</summary>

1. 欄位型別改變時，變數自動跟著變，不必修改程式。
2. 所有錯誤都被忽略，包括空間不足、權限不足，資料可能只處理一半卻顯示成功。
3. `SET SERVEROUTPUT ON` 是否執行；接著檢查邏輯是否真的走到輸出那行。
4. 優先改寫成單句 `UPDATE` 或 `MERGE`；做不到再用 `BULK COLLECT` 加 `FORALL`，減少 context switch。

</details>

## 16. 延伸閱讀

- [PL/SQL Language Reference (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/lnpls/index.html)
- [PL/SQL Packages and Types Reference (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/arpls/index.html)

---

上一章：[Oracle 與 MSSQL 差異比較](../02-SQL/04-Oracle-vs-MSSQL.md) ｜ [回首頁](../README.md) ｜ 下一章：[Procedure、Function、Package 與 Trigger](02-Stored-Program-Units.md)

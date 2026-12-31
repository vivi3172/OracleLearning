# Lab 03：PDB 的一生

**目標**：完成建立、設定自動開啟、複製、拔出、插入、刪除。
**時間**：60 分鐘｜**層級**：P0｜**先備**：[PDB 管理](../05-Multitenant/02-PDB-Management.md)

## 情境

開發團隊需要一個新 PDB，兩週後要複製一份給測試，最後把開發 PDB 移到另一套 CDB。

## 任務與參考做法

### 1. 從 seed 建立

> **[環境異動]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
CREATE PLUGGABLE DATABASE devpdb ADMIN USER dev_adm IDENTIFIED BY "Lab_Only_1234"
  FILE_NAME_CONVERT = ('/opt/oracle/oradata/FREE/pdbseed/', '/opt/oracle/oradata/FREE/devpdb/');
ALTER PLUGGABLE DATABASE devpdb OPEN;
ALTER PLUGGABLE DATABASE devpdb SAVE STATE;
SHOW PDBS
```

執行結果（實測）：

```text
Pluggable database created.

Pluggable database altered.

Pluggable database altered.

    CON_ID CON_NAME                       OPEN MODE  RESTRICTED
---------- ------------------------------ ---------- ----------
         2 PDB$SEED                       READ ONLY  NO
         3 FREEPDB1                       READ WRITE NO
         7 DEVPDB                         READ WRITE NO
```

### 2. 複製給測試團隊

> **[環境異動]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
CREATE PLUGGABLE DATABASE testpdb FROM devpdb
  FILE_NAME_CONVERT = ('/devpdb/', '/testpdb/');
ALTER PLUGGABLE DATABASE testpdb OPEN;
COL name FORMAT a10
SELECT con_id, name, open_mode, guid FROM v$pdbs ORDER BY con_id;
```

執行結果（實測）：

```text
Pluggable database created.

Pluggable database altered.

    CON_ID NAME       OPEN_MODE  GUID
---------- ---------- ---------- --------------------------------
         2 PDB$SEED   READ ONLY  5E13D23F519B9F8BE063E89B5E6492A1
         3 FREEPDB1   READ WRITE 5E1706E2311507E3E0630B00580ADA81
         7 DEVPDB     READ WRITE 63E69C8A2F853B93E063020012ACFF39
         8 TESTPDB    READ WRITE 63E69CDEB0FD3BB6E063020012AC20B8

4 rows selected.
```

### 3. 拔出與插入

> **[高風險操作]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
ALTER PLUGGABLE DATABASE devpdb CLOSE IMMEDIATE;
ALTER PLUGGABLE DATABASE devpdb UNPLUG INTO '/tmp/lab/devpdb.xml';
DROP PLUGGABLE DATABASE devpdb KEEP DATAFILES;
SET SERVEROUTPUT ON
BEGIN
  DBMS_OUTPUT.PUT_LINE(CASE WHEN DBMS_PDB.CHECK_PLUG_COMPATIBILITY('/tmp/lab/devpdb.xml') THEN 'YES' ELSE 'NO' END);
END;
/
CREATE PLUGGABLE DATABASE devpdb USING '/tmp/lab/devpdb.xml' NOCOPY TEMPFILE REUSE;
ALTER PLUGGABLE DATABASE devpdb OPEN;
SHOW PDBS
```

執行結果（實測）：

```text
Pluggable database altered.

Pluggable database altered.

Pluggable database dropped.

YES

PL/SQL procedure successfully completed.

Pluggable database created.

Pluggable database altered.

    CON_ID CON_NAME                       OPEN MODE  RESTRICTED
---------- ------------------------------ ---------- ----------
         2 PDB$SEED                       READ ONLY  NO
         3 FREEPDB1                       READ WRITE NO
         8 TESTPDB                        READ WRITE NO
         9 DEVPDB                         READ WRITE NO
```

### 4. 清理

> **[高風險操作]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
ALTER PLUGGABLE DATABASE devpdb CLOSE IMMEDIATE;
ALTER PLUGGABLE DATABASE testpdb CLOSE IMMEDIATE;
DROP PLUGGABLE DATABASE devpdb INCLUDING DATAFILES;
DROP PLUGGABLE DATABASE testpdb INCLUDING DATAFILES;
SHOW PDBS
```

執行結果（實測）：

```text
Pluggable database altered.

Pluggable database altered.

Pluggable database dropped.

Pluggable database dropped.

    CON_ID CON_NAME                       OPEN MODE  RESTRICTED
---------- ------------------------------ ---------- ----------
         2 PDB$SEED                       READ ONLY  NO
         3 FREEPDB1                       READ WRITE NO
```


## 驗收

- [ ] 能解釋 `KEEP DATAFILES` 與 `INCLUDING DATAFILES` 用錯的後果。
- [ ] 能說明為什麼插入前要檢查相容性。
- [ ] 解釋 `NOCOPY`、`COPY`、`MOVE` 的差異。
- [ ] 沒有 `SAVE STATE` 的 PDB 在重啟後是什麼狀態？實際重啟驗證。

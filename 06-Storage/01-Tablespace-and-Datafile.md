# Tablespace、Datafile 與邏輯儲存結構

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P0** | 90 分鐘 | 14、15 | 需要 |

**先備章節**：[Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 從大到小說出 tablespace → segment → extent → data block 的層級。
- 建立、擴充、搬移與刪除 tablespace。
- 理解 autoextend、maxsize、quota 三道不同的空間限制。
- 計算使用率時不被 autoextend 誤導。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| Tablespace | 表格空間 | 邏輯容器，由一或多個 datafile 組成 |
| Datafile / Tempfile | 資料檔／暫存檔 | 磁碟上的實體檔案 |
| Segment | 區段 | 占用空間的物件，例如一張表、一個索引 |
| Extent | 範圍 | 一次配置的一段連續 block |
| Data block | 資料區塊 | 最小的 I/O 單位，預設 8 KB |
| Bigfile / Smallfile | 大檔案／小檔案 | 一個 tablespace 只有一個超大檔，或可有多個較小的檔 |
| Autoextend / Maxsize | 自動延伸／上限 | 檔案滿時自動長大，以及長大的極限 |
| Quota | 配額 | 使用者在某個 tablespace 可用的空間 |
| LMT | Locally Managed Tablespace | 用檔頭 bitmap 管理 extent，現行標準 |
| ASSM | Automatic Segment Space Management | 自動管理 block 內的可用空間 |

## 3. 基本觀念

Tablespace 隔開「邏輯」與「實體」。開發人員只說「把表建在 `USERS`」，DBA 決定 `USERS` 由哪些檔案組成、放在哪個磁碟。搬移檔案時，SQL 完全不用改。它的角色接近 MSSQL 的 filegroup。

| | Tablespace | Datafile |
|---|---|---|
| 性質 | 邏輯 | 實體 |
| 誰看得到 | 資料庫使用者 | 作業系統 |
| 關係 | 一個 tablespace 有一或多個 datafile | 一個 datafile 只屬於一個 tablespace |
| 表格 | 屬於一個 tablespace | 其 extent 可分散在多個 datafile |

### 內建 tablespace

| 名稱 | 內容 | 滿了會怎樣 |
|---|---|---|
| `SYSTEM` | 資料字典 | 嚴重影響整個 container |
| `SYSAUX` | AWR、統計資訊、稽核等輔助資料 | 監控與部分功能失效，持續成長時要查是誰占用 |
| `USERS` | 預設使用者資料 | 該處的寫入失敗 |
| `UNDOTBS1` | Undo | DML 失敗 ORA-30036 或查詢 ORA-01555 |
| `TEMP` | 排序、hash 暫存 | 大型查詢失敗 ORA-01652 |

## 4. 運作原理

### 空間配置過程

1. `CREATE TABLE`：預設啟用 deferred segment creation，**尚未配置空間**。
2. 第一筆 `INSERT`：建立 segment，配置第一個 extent。
3. Extent 用完：從 tablespace 再配置一個。採用 `AUTOALLOCATE` 時，extent 大小隨物件成長而變大。
4. Tablespace 沒有足夠的可用空間：若 datafile 可 autoextend，就擴大檔案。
5. 達到 `MAXSIZE` 或磁碟已滿：得到 ORA-01653、ORA-01654 等錯誤。

### 檔案大小上限

8 KB block 時，smallfile 的單一 datafile 上限約 32 GB（4,194,303 個 block）；bigfile 約 32 TB。`MAXSIZE UNLIMITED` 並不是真的無限，就是指到這個上限。

> **版本差異（實測）**：本次 26ai Free 未指定類型建立的 tablespace 是 **bigfile**，見 6-1。19c 的預設是 smallfile。Bigfile 只有一個檔案，不能 `ADD DATAFILE`，要用 `ALTER TABLESPACE ... RESIZE`。

## 5. 架構圖

```mermaid
flowchart TB
    subgraph L["邏輯結構"]
        TS["Tablespace"] --> SEG["Segment<br/>表、索引、undo、temp"]
        SEG --> EXT["Extent<br/>連續的 block"]
        EXT --> BLK["Oracle data block<br/>預設 8 KB"]
    end
    subgraph P["實體結構"]
        DF["Datafile"] --> OSB["OS block<br/>常見 4 KB"]
    end
    TS --- DF
    EXT -. "一個 extent 只在一個 datafile 內" .- DF
    BLK -. "由多個 OS block 組成" .- OSB
```

## 6. 實際操作

### 6-1 建立 tablespace

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
CREATE TABLESPACE app_data
  DATAFILE '/opt/oracle/oradata/FREE/FREEPDB1/app_data01.dbf' SIZE 20M
  AUTOEXTEND ON NEXT 10M MAXSIZE 100M;
CREATE SMALLFILE TABLESPACE app_small
  DATAFILE '/opt/oracle/oradata/FREE/FREEPDB1/app_small01.dbf' SIZE 10M;
SELECT tablespace_name, bigfile, block_size, extent_management, allocation_type,
       segment_space_management AS ssm, status
FROM   dba_tablespaces ORDER BY 1;
```

執行結果（實測）：

```text
Tablespace created.

Tablespace created.

TABLESPACE_NAME                BIG BLOCK_SIZE EXTENT_MAN ALLOCATIO SSM    STATUS
------------------------------ --- ---------- ---------- --------- ------ ---------
APP_DATA                       YES       8192 LOCAL      SYSTEM    AUTO   ONLINE
APP_SMALL                      NO        8192 LOCAL      SYSTEM    AUTO   ONLINE
SYSAUX                         YES       8192 LOCAL      SYSTEM    AUTO   ONLINE
SYSTEM                         YES       8192 LOCAL      SYSTEM    MANUAL ONLINE
TEMP                           NO        8192 LOCAL      UNIFORM   MANUAL ONLINE
UNDOTBS1                       YES       8192 LOCAL      SYSTEM    MANUAL ONLINE
USERS                          YES       8192 LOCAL      SYSTEM    AUTO   ONLINE

7 rows selected.
```

### 6-2 增加空間的四種方法

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
-- 方法 1：加大 bigfile tablespace
ALTER TABLESPACE app_data RESIZE 40M;
-- 方法 2：smallfile 增加一個 datafile
ALTER TABLESPACE app_small ADD DATAFILE '/opt/oracle/oradata/FREE/FREEPDB1/app_small02.dbf' SIZE 10M;
-- 方法 3：加大既有 datafile
ALTER DATABASE DATAFILE '/opt/oracle/oradata/FREE/FREEPDB1/app_small01.dbf' RESIZE 15M;
-- 方法 4：開啟自動延伸
ALTER DATABASE DATAFILE '/opt/oracle/oradata/FREE/FREEPDB1/app_small01.dbf' AUTOEXTEND ON NEXT 5M MAXSIZE 50M;
-- bigfile 不能再加檔案
ALTER TABLESPACE app_data ADD DATAFILE '/opt/oracle/oradata/FREE/FREEPDB1/x.dbf' SIZE 10M;
SELECT tablespace_name, file_name, bytes/1024/1024 mb, autoextensible, maxbytes/1024/1024 max_mb
FROM   dba_data_files WHERE tablespace_name LIKE 'APP%';
```

執行結果（實測）：

```text
Tablespace altered.

Tablespace altered.

Database altered.

Database altered.

ALTER TABLESPACE app_data ADD DATAFILE '/opt/oracle/oradata/FREE/FREEPDB1/x.dbf' SIZE 10M
*
ERROR at line 1:
ORA-32771: cannot add file to bigfile tablespace
Help: https://docs.oracle.com/error-help/db/ora-32771/

TABLESPACE_NAME                FILE_NAME                                                          MB AUT     MAX_MB
------------------------------ ---------------------------------------------------------- ---------- --- ----------
APP_DATA                       /opt/oracle/oradata/FREE/FREEPDB1/app_data01.dbf                   40 YES        100
APP_SMALL                      /opt/oracle/oradata/FREE/FREEPDB1/app_small01.dbf                  15 YES         50
APP_SMALL                      /opt/oracle/oradata/FREE/FREEPDB1/app_small02.dbf                  10 NO           0

3 rows selected.
```

### 6-3 使用率：要同時看目前大小與最大可成長大小

> **[唯讀查詢]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
SELECT d.tablespace_name,
       ROUND(d.cur_mb) AS cur_mb, ROUND(d.max_mb) AS max_mb,
       ROUND(d.cur_mb - NVL(f.free_mb, 0)) AS used_mb,
       ROUND((d.cur_mb - NVL(f.free_mb, 0)) / d.cur_mb * 100, 1) AS pct_of_cur,
       ROUND((d.cur_mb - NVL(f.free_mb, 0)) / d.max_mb * 100, 1) AS pct_of_max
FROM  (SELECT tablespace_name, SUM(bytes)/1048576 cur_mb,
              SUM(CASE autoextensible WHEN 'YES' THEN GREATEST(maxbytes, bytes) ELSE bytes END)/1048576 max_mb
       FROM dba_data_files GROUP BY tablespace_name) d
LEFT JOIN
      (SELECT tablespace_name, SUM(bytes)/1048576 free_mb FROM dba_free_space GROUP BY tablespace_name) f
ON    f.tablespace_name = d.tablespace_name
ORDER BY pct_of_max DESC;
```

執行結果（實測）：

```text
TABLESPACE_NAME                    CUR_MB     MAX_MB    USED_MB PCT_OF_CUR PCT_OF_MAX
------------------------------ ---------- ---------- ---------- ---------- ----------
APP_DATA                               40        100          6       15.2        6.1
APP_SMALL                              25         60          2          8        3.3
USERS                                  72   33554432         10       14.5          0
SYSAUX                                410   33554432        380       92.8          0
SYSTEM                                300   33554432        291       96.9          0
UNDOTBS1                              100   33554432         18       17.5          0

6 rows selected.
```

### 6-4 Segment 與 extent

> **[唯讀查詢]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
COL segment_name FORMAT a14
SELECT segment_name, segment_type, extents, blocks, bytes/1024/1024 mb
FROM   dba_segments WHERE owner = 'LAB' ORDER BY bytes DESC;
SELECT extent_id, file_id, block_id, blocks FROM dba_extents
WHERE  owner = 'LAB' AND segment_name = 'ORDERS' ORDER BY extent_id FETCH FIRST 3 ROWS ONLY;
```

執行結果（實測）：

```text
SEGMENT_NAME   SEGMENT_TYPE          EXTENTS     BLOCKS         MB
-------------- ------------------ ---------- ---------- ----------
ORDERS         TABLE                      19        512          4
EMPLOYEES      TABLE                       1          8      .0625
ACCOUNTS       TABLE                       1          8      .0625
SYS_C008845    INDEX                       1          8      .0625
PK_DEPARTMENTS INDEX                       1          8      .0625
PK_EMPLOYEES   INDEX                       1          8      .0625
DEPARTMENTS    TABLE                       1          8      .0625

7 rows selected.

 EXTENT_ID    FILE_ID   BLOCK_ID     BLOCKS
---------- ---------- ---------- ----------
         0         15        824          8
         1         15        832          8
         2         15        840          8

3 rows selected.
```

### 6-5 空間真的用完時

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
CREATE TABLE lab.big_t TABLESPACE app_data AS SELECT * FROM lab.orders WHERE 1 = 0;
ALTER USER lab QUOTA UNLIMITED ON app_data;
BEGIN
  FOR i IN 1..60 LOOP
    INSERT INTO lab.big_t SELECT * FROM lab.orders;
  END LOOP;
END;
/
ROLLBACK;
```

執行結果（實測）：

```text
Table created.

User altered.

BEGIN
*
ERROR at line 1:
ORA-01653: unable to increase tablespace APP_DATA by 8MB during insert or update on table LAB.BIG_T
ORA-06512: at line 3
Help: https://docs.oracle.com/error-help/db/ora-01653/

Rollback complete.
```

### 6-6 線上搬移 datafile（需要 Enterprise Edition）

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
ALTER DATABASE MOVE DATAFILE '/opt/oracle/oradata/FREE/FREEPDB1/app_small01.dbf'
  TO '/opt/oracle/oradata/FREE/FREEPDB1/app_small01_new.dbf';
```

執行結果（實測）：

```text
ALTER DATABASE MOVE DATAFILE '/opt/oracle/oradata/FREE/FREEPDB1/app_small01.dbf'
*
ERROR at line 1:
ORA-00439: feature not enabled: online move datafile
Help: https://docs.oracle.com/error-help/db/ora-00439/
```

### 6-7 刪除 tablespace

> **[高風險操作]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
DROP TABLESPACE app_data INCLUDING CONTENTS AND DATAFILES;
DROP TABLESPACE app_small INCLUDING CONTENTS AND DATAFILES;
```

執行結果（實測）：

```text
Tablespace dropped.

Tablespace dropped.
```

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `SIZE` | 初始大小，建立時就占用磁碟 |
| `AUTOEXTEND ON NEXT 10M` | 每次增加 10 MB。設太小會頻繁擴展 |
| `MAXSIZE` | 上限。**務必設定**，避免單一檔案塞滿整個檔案系統 |
| `QUOTA` | 使用者層級限制，與 datafile 是否還有空間無關 |
| `INCLUDING CONTENTS AND DATAFILES` | 連同物件與 OS 檔案一起刪除。沒寫 `AND DATAFILES` 時，非 OMF 檔案會留在磁碟 |
| `MOVE DATAFILE` | 12c 起可線上搬移。此功能需要 Enterprise Edition |

## 8. 執行結果判讀

- **6-1**：`EXTENT_MANAGEMENT=LOCAL` 且 `SSM=AUTO` 是現代標準設定。
- **6-2**：最後一句失敗得到 ORA-32771，因為 bigfile 只能有一個檔案。
- **6-3**：`pct_of_cur` 高但 `pct_of_max` 低，代表還會自動成長，不必緊急處理。但 **max 是理論值，還要確認磁碟真的有空間**。
- **6-5**：達到 100 MB 上限後得到 ORA-01653，訊息直接指出 tablespace、大小與表名。整句 INSERT 失敗並回復，之前迴圈寫入的資料仍在交易中，直到 `ROLLBACK`。
- **6-6**：Free 版得到 ORA-00439，因為 online datafile move 是 Enterprise Edition 功能。看到這個錯誤代表**版本或授權不支援**，不是語法錯誤。

## 9. 實務應用

- 每日收集使用量，計算成長趨勢，預估幾天後會滿。
- 大型應用把資料、索引、LOB 分到不同 tablespace，目的是**管理與備份彈性**，不是單純為了效能。
- 告警要監控兩個層次：tablespace 對 max 的比例，以及檔案系統使用率。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| `DELETE` 後 datafile 會變小 | 空間留在 segment 內重複使用，檔案不會縮小 |
| 開了 autoextend 就不用監控 | 仍受 `MAXSIZE` 與磁碟限制 |
| 沒給 quota，有 `CREATE TABLE` 權限就能寫入 | 會得到 ORA-01950 |
| 使用者資料放 SYSTEM 沒關係 | 會影響資料字典，也增加管理困難 |

## 11. 風險與注意事項

- `DROP TABLESPACE ... INCLUDING CONTENTS` 無法用 rollback 復原，也不進回收桶。執行前先查 `DBA_SEGMENTS` 確認內容。
- 加檔案前確認路徑：打錯路徑，檔案可能落在系統磁碟。
- 不可在資料庫運作中用 `mv` 搬移 datafile。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「加一顆 datafile」 | `ADD DATAFILE` |
| 「high water mark」 | HWM，segment 曾經使用到的最高位置，全表掃描會讀到這裡 |
| 「extent 是 locally managed」 | 用檔頭 bitmap 管理 |

## 13. 重點摘要

- Tablespace 是邏輯，datafile 是實體。
- Segment 由 extent 組成，extent 由連續 block 組成。
- 空間限制有三層：quota、maxsize、磁碟。
- 26ai 預設 bigfile，擴充方式不同。

## 14. 實作練習

1. 建立 `lab_ts`（10 MB，不自動延伸），把一張表填到滿，觀察錯誤，再用 `RESIZE` 解決。
2. 不給 quota，讓使用者在該 tablespace 建表並新增資料，觀察在哪一步失敗。

<details><summary>參考答案</summary>

1. 填滿時得到「無法延伸」錯誤；`ALTER TABLESPACE lab_ts RESIZE 30M;` 後重新執行。
2. 因 deferred segment creation，`CREATE TABLE` 通常成功，第一筆 `INSERT` 才得到 ORA-01950。

</details>

## 15. 自我測驗

1. （觀念）一張表可以跨多個 datafile 嗎？一個 extent 可以嗎？
2. （觀念）`MAXSIZE UNLIMITED` 真的沒有上限嗎？
3. （情境）Tablespace 使用率 98%，autoextend 開啟，max 使用率 40%，要立刻加檔案嗎？
4. （情境）使用者回報 ORA-01950，datafile 還有 10 GB 可用，怎麼處理？

<details><summary>答案與解析</summary>

1. 表可以，extent 不行。
2. 不是，受 block 數量限制，8 KB block 的 smallfile 約 32 GB。
3. 不急，先確認磁碟空間足夠，並觀察成長速度。
4. 是 quota 問題：`ALTER USER 使用者 QUOTA 大小 ON tablespace名稱;`。

</details>

## 16. 延伸閱讀

- [Database Administrator's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/admin/index.html)：Managing Tablespaces、Managing Data Files
- [Database Concepts (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/cncpt/index.html)：Logical Storage Structures

---

上一章：[PDB 的建立、複製、插拔與管理](../05-Multitenant/02-PDB-Management.md) ｜ [回首頁](../README.md) ｜ 下一章：[空間使用、回收與 Undo 管理](02-Space-and-Undo-Management.md)

# AI Vector Search、JSON Duality 與 Property Graph

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P2** | 60 分鐘 | 不在大綱內 | 選做 |

**先備章節**：[19c／23ai／26ai 版本差異](01-Version-Comparison.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 用自己的話解釋 embedding、vector、vector index、RAG。
- 實際執行一次向量相似度搜尋。
- 說明 JSON Relational Duality 與 Property Graph 各解決什麼問題。

> 本章主題**不在課程大綱**，屬 P2。上課前看懂第 2、3 節即可。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| Embedding | 嵌入 | 把文字、圖片轉成一串代表語意的數字 |
| `VECTOR` | 向量型別 | 儲存 embedding 的欄位型別 |
| Dimension | 維度 | 數字的個數，由模型決定，如 384、1024 |
| Distance | 距離 | 兩個向量的相似程度，越小越相似 |
| Vector index | 向量索引 | 加速相似度搜尋的索引 |
| HNSW | Hierarchical Navigable Small World | 在記憶體中的圖形索引 |
| IVF | Inverted File Flat | 存在磁碟的分群索引 |
| Vector Pool | 向量池 | SGA 中存放 HNSW 的區域 |
| Approximate search | 近似搜尋 | 用少量準確度換取速度 |
| RAG | Retrieval-Augmented Generation | 先搜尋相關資料，再交給語言模型回答 |
| JSON Relational Duality View | JSON 關聯雙重視圖 | 同一份關聯資料，以 JSON 文件讀寫 |
| Property Graph | 屬性圖 | 用點與邊描述關係 |

## 3. 基本觀念

傳統查詢找**完全符合**的值，例如 `LIKE '%登入失敗%'` 找不到「無法簽入系統」。向量搜尋比較**語意**：兩句話的 embedding 距離很近，就會被找到。

| 功能 | 解決的問題 |
|---|---|
| Vector Search | 語意搜尋、推薦、RAG，不必把資料搬到另一個向量資料庫 |
| Duality View | 應用程式想用 JSON，DBA 想保留正規化表格 |
| Property Graph | 多層關係查詢，如朋友的朋友、資金流向 |

## 4. 運作原理

### 向量搜尋流程

1. 用 embedding 模型把文件轉成向量，存入 `VECTOR` 欄位。模型可在資料庫外執行，也可匯入 ONNX 格式模型在庫內執行。
2. 查詢文字用**同一個模型**轉成向量。
3. 計算距離並取最近的幾筆。

### 兩種索引

| | HNSW | IVF |
|---|---|---|
| 位置 | SGA 的 Vector Pool | 磁碟，經 Buffer Cache |
| 速度 | 較快 | 較慢，但可處理更大資料 |
| DBA 關注 | `VECTOR_MEMORY_SIZE` 是否足夠 | 磁碟空間、資料變動後的準確度 |

Vector Pool 會占用 SGA，這是 DBA 最直接的管理責任。

### Duality View

Duality view 不存資料，只定義表格與 JSON 的對應。更新 JSON 會拆成對表格的更新，並用文件的 `etag` 做樂觀並行控制。

## 5. 架構圖

```mermaid
flowchart LR
    D["文件"] --> M["Embedding 模型"] --> V[("VECTOR 欄位")]
    Q["使用者問題"] --> M2["同一個模型"] --> S["VECTOR_DISTANCE 排序"]
    V --> S
    S --> R["最相關的文件"]
    R --> L["語言模型產生回答（RAG）"]
```

## 6. 實際操作

以下用三維向量示範原理，數字為人工指定，並非真實模型產生。

### 6-1 建立與查詢向量

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
CREATE TABLE kb_article (
  id    NUMBER PRIMARY KEY,
  title VARCHAR2(40),
  emb   VECTOR(3, FLOAT32)
);
INSERT INTO kb_article VALUES
  (1, '無法登入系統',     '[0.90, 0.10, 0.05]'),
  (2, '密碼過期處理',     '[0.80, 0.30, 0.10]'),
  (3, '表格空間不足',     '[0.05, 0.90, 0.20]'),
  (4, '備份失敗',         '[0.10, 0.70, 0.60]');
COMMIT;
-- 假設「帳號簽入失敗」轉成的向量為 [0.88, 0.15, 0.05]
SELECT id, title, ROUND(VECTOR_DISTANCE(emb, TO_VECTOR('[0.88,0.15,0.05]'), COSINE), 4) AS distance
FROM   kb_article ORDER BY distance FETCH FIRST 2 ROWS ONLY;
```

執行結果（實測）：

```text
Table created.

4 rows created.

Commit complete.

        ID TITLE                                      DISTANCE
---------- ---------------------------------------- ----------
         1 無法登入系統                                  .0017
         2 密碼過期處理                                  .0197

2 rows selected.
```

### 6-2 向量記憶體參數

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
SHOW PARAMETER vector_memory_size
```

執行結果（實測）：

```text
NAME                                 TYPE        VALUE
------------------------------------ ----------- ------------------------------
vector_memory_size                   big integer 0
```

### 6-3 JSON Relational Duality View

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
CREATE TABLE d_dept (dept_id NUMBER PRIMARY KEY, dept_name VARCHAR2(20));
CREATE TABLE d_emp  (emp_id NUMBER PRIMARY KEY, name VARCHAR2(20), dept_id NUMBER REFERENCES d_dept);
INSERT INTO d_dept VALUES (1, 'IT');
INSERT INTO d_emp VALUES (11, 'Amy', 1), (12, 'Ben', 1);
COMMIT;
CREATE JSON RELATIONAL DUALITY VIEW dept_dv AS
SELECT JSON {'_id' : d.dept_id, 'name' : d.dept_name,
             'staff' : [SELECT JSON {'empId' : e.emp_id, 'name' : e.name}
                        FROM d_emp e WITH INSERT UPDATE DELETE WHERE e.dept_id = d.dept_id]}
FROM d_dept d WITH INSERT UPDATE DELETE;
SET LONG 2000
SELECT JSON_SERIALIZE(data PRETTY) AS doc FROM dept_dv;
UPDATE dept_dv v SET v.data = JSON_TRANSFORM(v.data, SET '$.name' = 'IT-DBA') WHERE v.data."_id" = 1;
SELECT * FROM d_dept;
```

執行結果（實測）：

```text
Table created.

Table created.

1 row created.

2 rows created.

Commit complete.

View created.

DOC
----------------------------------------------------------------------------------------------------------------------------------
{
  "_id" : 1,
  "_metadata" :
  {
    "etag" : "341F327686EF87B1C6BE007179C8270B",
    "asof" : "000000000030582C"
  },
  "name" : "IT",
  "staff" :
  [
    {
      "empId" : 11,
      "name" : "Amy"
    },
    {
      "empId" : 12,
      "name" : "Ben"
    }
  ]
}

1 row selected.

1 row updated.

   DEPT_ID DEPT_NAME
---------- --------------------
         1 IT-DBA

1 row selected.
```

### 6-4 Property Graph

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
GRANT CREATE PROPERTY GRAPH TO lab;
```

執行結果（實測）：

```text
Grant succeeded.
```

> **[環境異動]** 執行身分：`LAB @ FREEPDB1`

```sql
CREATE TABLE g_transfer (id NUMBER PRIMARY KEY, src NUMBER REFERENCES d_emp, dst NUMBER REFERENCES d_emp, amt NUMBER);
INSERT INTO d_emp VALUES (13, 'Cat', 1);
INSERT INTO g_transfer VALUES (1, 11, 12, 500), (2, 12, 13, 450);
COMMIT;
CREATE PROPERTY GRAPH pay_graph
  VERTEX TABLES (d_emp KEY (emp_id) PROPERTIES (name))
  EDGE TABLES (g_transfer KEY (id)
    SOURCE KEY (src) REFERENCES d_emp (emp_id)
    DESTINATION KEY (dst) REFERENCES d_emp (emp_id)
    PROPERTIES (amt));
COL a FORMAT a6
COL b FORMAT a6
COL c FORMAT a6
SELECT * FROM GRAPH_TABLE (pay_graph
  MATCH (x) -[t1]-> (y) -[t2]-> (z)
  COLUMNS (x.name AS a, y.name AS b, z.name AS c, t1.amt AS amt1, t2.amt AS amt2));
```

執行結果（實測）：

```text
Table created.

1 row created.

2 rows created.

Commit complete.

Property graph created.

A      B      C            AMT1       AMT2
------ ------ ------ ---------- ----------
Amy    Ben    Cat           500        450

1 row selected.
```


## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `VECTOR(3, FLOAT32)` | 3 維、每維 32 位元浮點數 |
| `VECTOR_DISTANCE(a, b, COSINE)` | 餘弦距離，要與模型建議的距離函數一致 |
| `FETCH APPROX FIRST n` | 允許使用近似向量索引 |
| `WITH INSERT UPDATE DELETE` | 宣告 duality view 可修改哪些表 |
| `MATCH (x) -[t1]-> (y)` | 圖形樣式：從 x 經 t1 到 y |

## 8. 執行結果判讀

- **6-1**：文字完全不同，但「無法登入系統」距離最小，排在第一。
- **6-3**：修改 JSON 文件後，關聯表 `D_DEPT` 直接改變，證明沒有第二份資料。
- **6-4**：找到 Amy → Ben → Cat 的兩層轉帳，不需自己寫多次 JOIN。

## 9. 實務應用

DBA 面對 AI 專案時要問：向量維度與筆數（估算空間）、使用 HNSW 或 IVF（估算記憶體）、模型在哪裡執行、更換模型時如何**全部重新計算**向量。

空間估算：1,000,000 筆 × 1,024 維 × 4 bytes ≈ 4 GB，尚未包含索引。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| 資料庫會自動理解文字 | 要由模型產生 embedding |
| 不同模型的向量可以互相比較 | 必須使用同一模型 |
| 向量搜尋取代 `WHERE` | 通常一起使用，先篩選再排序 |
| Duality View 會複製資料 | 沒有第二份資料 |

## 11. 風險與注意事項

- `VECTOR` 需要 23ai，新的向量功能另有 RU 與 `COMPATIBLE` 要求，例如 23.6。
- 部分加速能力限定 Exadata，請查授權文件。
- 把資料送到外部模型前，先評估個資與機密風險。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「做 embedding」 | 轉換成向量 |
| 「top K」 | 取最相似的 K 筆 |

## 13. 重點摘要

- Embedding 把語意變成數字，距離代表相似度。
- HNSW 用記憶體，IVF 用磁碟。
- Duality 是同一份資料的兩種面貌。

## 14. 實作練習

1. 把 6-1 的查詢向量改成接近「備份失敗」，觀察排序變化。
2. 估算 500 萬筆、768 維 FLOAT32 向量所需空間。

<details><summary>參考答案</summary>

2. 5,000,000 × 768 × 4 ≈ 15.4 GB。

</details>

## 15. 自我測驗

1. （觀念）為什麼更換 embedding 模型要重新計算全部資料？
2. （情境）建立 HNSW 索引時出現記憶體不足，先檢查什麼？

<details><summary>答案與解析</summary>

1. 不同模型的向量空間不同，距離沒有意義。
2. `VECTOR_MEMORY_SIZE`，並用資料量估算需要的大小；記憶體無法增加時考慮 IVF。

</details>

## 16. 延伸閱讀

- [AI Vector Search User's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/vecse/index.html)
- [JSON-Relational Duality Developer's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/jsnvu/index.html)
- [SQL Language Reference (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/sqlrf/index.html)：CREATE PROPERTY GRAPH

---

上一章：[DBA 必知的新功能](02-DBA-New-Features.md) ｜ [回首頁](../README.md)

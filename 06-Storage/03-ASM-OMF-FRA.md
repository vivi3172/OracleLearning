# ASM、OMF 與 FRA

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P1** | 45 分鐘 | 14、15 | 選做 |

**先備章節**：[Tablespace、Datafile 與邏輯儲存結構](01-Tablespace-and-Datafile.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 說明 ASM、OMF、FRA 分別解決什麼問題，不再把三者混在一起。
- 監控 FRA 使用率，處理 FRA 滿載導致資料庫停住的狀況。

## 2. 專有名詞

| 縮寫 | 全名 | 白話解釋 |
|---|---|---|
| ASM | Automatic Storage Management | Oracle 專用的檔案系統加磁碟管理程式 |
| Disk group | 磁碟群組 | ASM 管理的一組磁碟，以 `+DATA` 表示 |
| Failure group | 故障群組 | 可能同時故障的一組磁碟，鏡像會避開同組 |
| Rebalance | 重新平衡 | 增減磁碟後自動重新分布資料 |
| Grid Infrastructure（GI） | 網格基礎架構 | 內含 ASM 與 Clusterware 的軟體 |
| OMF | Oracle Managed Files | 由 Oracle 自動命名與刪除檔案 |
| FRA | Fast Recovery Area | 集中存放復原相關檔案的區域 |

## 3. 基本觀念

| | 解決的問題 | 沒有它怎麼辦 |
|---|---|---|
| **ASM** | 磁碟如何分散、鏡像 | 使用一般檔案系統加 RAID、LVM |
| **OMF** | 檔案叫什麼名字、放哪裡 | 每次手動指定路徑 |
| **FRA** | 備份與 archive log 放哪、何時刪 | 自己規劃目錄與清理腳本 |

三者可以獨立使用。例如本教材環境使用一般檔案系統，仍可啟用 OMF 與 FRA。

## 4. 運作原理

### ASM

ASM 有自己的輕量 instance（`+ASM`），管理 disk group 並保存檔案位置資訊。資料庫 instance 取得位置後，**直接讀寫磁碟**，資料不經過 ASM instance。鏡像等級：

| 等級 | 鏡像數 |
|---|---|
| EXTERNAL | 不鏡像，依賴儲存設備 |
| NORMAL | 2 份 |
| HIGH | 3 份 |

### OMF

設定 `DB_CREATE_FILE_DEST` 後，`CREATE TABLESPACE t1;` 就會自動產生唯一檔名；`DROP TABLESPACE` 時自動刪除檔案。

### FRA

由 `DB_RECOVERY_FILE_DEST_SIZE`（先設定）與 `DB_RECOVERY_FILE_DEST` 控制。空間不足時，Oracle 自動刪除**符合保留政策、已不需要**的檔案。若沒有可刪的檔案而達到上限，archive log 就寫不進去，資料庫的 DML 會停住。

FRA 的上限是參數設定值，**與磁碟實際剩餘空間是兩回事**。

## 5. 架構圖

```mermaid
flowchart LR
    DB["Database Instance"] -- "詢問檔案位置" --> ASM["ASM Instance"]
    DB -- "直接 I/O" --> D1
    subgraph DATA["+DATA"]
        D1["Disk 1"]
        D2["Disk 2"]
    end
    subgraph RECO["+RECO（FRA）"]
        R1["Archive log"]
        R2["RMAN 備份"]
        R3["Flashback log"]
        R4["Control file 自動備份"]
    end
    DB -- "ARCn、RMAN" --> RECO
```

## 6. 實際操作

### 6-1 啟用 FRA

> **[環境異動]** 執行身分：`OS 使用者 oracle`

```bash
mkdir -p /opt/oracle/fra
```

> **[環境異動]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
ALTER SYSTEM SET db_recovery_file_dest_size = 5G SCOPE = BOTH;
ALTER SYSTEM SET db_recovery_file_dest = '/opt/oracle/fra' SCOPE = BOTH;
SHOW PARAMETER db_recovery
ALTER SYSTEM SWITCH LOGFILE;
ALTER SYSTEM ARCHIVE LOG CURRENT;
```

執行結果（實測）：

```text
System altered.

System altered.

NAME                                 TYPE        VALUE
------------------------------------ ----------- ------------------------------
db_recovery_auto_rekey               string      ON
db_recovery_file_dest                string      /opt/oracle/fra
db_recovery_file_dest_size           big integer 5G

System altered.

System altered.
```

### 6-2 監控 FRA

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
COL name FORMAT a18
SELECT name, space_limit/1048576 limit_mb, ROUND(space_used/1048576) used_mb,
       ROUND(space_reclaimable/1048576) reclaimable_mb, number_of_files FROM v$recovery_file_dest;
SELECT file_type, percent_space_used, percent_space_reclaimable, number_of_files
FROM   v$recovery_area_usage WHERE number_of_files > 0;
```

執行結果（實測）：

```text
NAME                 LIMIT_MB    USED_MB RECLAIMABLE_MB NUMBER_OF_FILES
------------------ ---------- ---------- -------------- ---------------
/opt/oracle/fra          5120        154              0               2

1 row selected.

FILE_TYPE               PERCENT_SPACE_USED PERCENT_SPACE_RECLAIMABLE NUMBER_OF_FILES
----------------------- ------------------ ------------------------- ---------------
ARCHIVED LOG                          3.02                         0               2

1 row selected.
```

### 6-3 使用 OMF 建立 tablespace

> **[環境異動]** 執行身分：`SYSDBA @ FREEPDB1`

```sql
ALTER SESSION SET db_create_file_dest = '/opt/oracle/oradata/FREE/FREEPDB1';
CREATE TABLESPACE omf_demo DATAFILE SIZE 10M;
COL file_name FORMAT a110
SELECT file_name FROM dba_data_files WHERE tablespace_name = 'OMF_DEMO';
DROP TABLESPACE omf_demo;
```

執行結果（實測）：

```text
Session altered.

Tablespace created.

FILE_NAME
--------------------------------------------------------------------------------------------------------------
/opt/oracle/oradata/FREE/FREEPDB1/FREE/5E1706E2311507E3E0630B00580ADA81/datafile/o1_mf_omf_demo_omcksym1_.dbf

1 row selected.

Tablespace dropped.
```

### 6-4 ASM 常用查詢

> **[唯讀查詢]** 未在實驗環境執行，請依你的環境調整

```sql
-- 在使用 ASM 的環境執行
SELECT name, state, type, total_mb, free_mb, usable_file_mb FROM v$asm_diskgroup;
```

> **[唯讀查詢]** 未在實驗環境執行，請依你的環境調整

```bash
# 以 Grid 軟體擁有者執行
asmcmd lsdg
asmcmd ls -l +DATA
```

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `db_recovery_file_dest_size` | FRA 上限，必須先於位置設定 |
| `space_reclaimable` | 需要時可自動刪除的空間 |
| `usable_file_mb` | 考慮鏡像與磁碟故障後，可安全使用的空間。**負值代表故障後無法完全恢復鏡像** |

## 8. 執行結果判讀

- **6-2**：真正的壓力是 `used - reclaimable`。使用率 95% 但大多可回收，並不危險。
- **6-3**：檔名形如 `o1_mf_omf_demo_xxxxxxxx_.dbf`，路徑會加上資料庫名稱與 PDB 的 GUID。刪除 tablespace 時沒有寫 `INCLUDING DATAFILES`，OMF 檔案仍自動刪除。

## 9. 實務應用

### FRA 滿載的處理順序

1. 確認：`V$RECOVERY_FILE_DEST` 與 alert log 的 ORA-19809、ORA-19815。
2. 若磁碟仍有空間，先暫時加大上限：`ALTER SYSTEM SET db_recovery_file_dest_size = 更大值;`，資料庫會自動恢復。
3. 用 RMAN 備份並刪除已備份的 archive log。
4. 找出根因：備份失敗、standby 落後、異動量暴增。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| FRA 滿了就用 `rm` 刪檔案 | 資料庫仍認為空間被占用。若已誤刪，要用 RMAN `CROSSCHECK` 與 `DELETE EXPIRED` 更新紀錄 |
| ASM 一定要搭配 RAC | 單機也可以使用 |
| ASM 就是 RAID 卡 | 是軟體層的條帶化與鏡像 |
| FRA 以前叫 Flash Recovery Area，和 SSD 有關 | 只是舊名稱，與快閃儲存無關 |

## 11. 風險與注意事項

- FRA 不應與 datafile 放在同一組實體磁碟，否則一起損壞時備份也沒了。
- `ALTER DISKGROUP ... DROP DISK`、`DROP DISKGROUP` 屬於高風險操作。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「放在 plus DATA」 | ASM 的 `+DATA` disk group |
| 「檔名是 o1_mf 開頭」 | OMF 自動命名 |
| 「FRA 爆了」 | Fast Recovery Area 達到上限 |

## 13. 重點摘要

- ASM 管磁碟，OMF 管檔名，FRA 管復原檔案。
- FRA 滿會讓資料庫停住。
- 看 FRA 壓力要扣掉可回收空間。

## 14. 實作練習

1. 啟用 FRA 後切換 log，確認 archive log 出現在 FRA。
2. 把 FRA 上限設成略大於目前用量，切換數次 log，觀察 alert log（僅限測試環境），再調回來。

## 15. 自我測驗

1. （觀念）ASM instance 停止，正在使用它的資料庫會怎樣？
2. （情境）磁碟有 500 GB 可用，資料庫卻因 archive 失敗停住，為什麼？

<details><summary>答案與解析</summary>

1. 一般架構下，資料庫 instance 會失去儲存存取而終止。（RAC 的 Flex ASM 可改連其他節點的 ASM。）
2. FRA 用量達到 `DB_RECOVERY_FILE_DEST_SIZE` 上限，與磁碟剩餘空間無關。調高參數即可暫時恢復。

</details>

## 16. 延伸閱讀

- [Automatic Storage Management Administrator's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/ostmg/index.html)
- [Database Administrator's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/admin/index.html)：Using Oracle Managed Files
- [Backup and Recovery User's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/bradv/index.html)：Configuring the Fast Recovery Area

---

上一章：[空間使用、回收與 Undo 管理](02-Space-and-Undo-Management.md) ｜ [回首頁](../README.md) ｜ 下一章：[Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md)

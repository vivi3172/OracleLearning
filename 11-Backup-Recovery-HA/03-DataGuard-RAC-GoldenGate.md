# 高可用：Data Guard、RAC 與 GoldenGate

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P2** | 60 分鐘 | 不在大綱內 | 不需要 |

**先備章節**：[Restore、Recover 與 Flashback](02-Recovery-and-Flashback.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 用 RPO、RTO 描述可用性需求。
- 說明 Data Guard、RAC、GoldenGate 各自解決什麼問題，不再混用。
- 理解 redo transport、redo apply、switchover、failover。

> 這些主題**不在本課程大綱**，屬 P2。本章目的是聽到名詞時能理解，操作部分未在實驗環境執行。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| RPO | Recovery Point Objective | 最多能接受遺失多久的資料 |
| RTO | Recovery Time Objective | 最多能接受停機多久 |
| High Availability（HA） | 高可用 | 減少本地故障的停機 |
| Disaster Recovery（DR） | 災難復原 | 整個機房失效時的恢復 |
| Primary / Standby | 主要／備用資料庫 | 對外服務的一方／同步資料的一方 |
| Redo Transport | 重做傳輸 | Primary 把 redo 送到 standby |
| Redo Apply（MRP） | 重做套用 | Standby 把 redo 套到 datafile |
| Standby Redo Log（SRL） | 備用重做日誌 | Standby 接收 redo 的檔案 |
| Switchover | 計畫性切換 | 雙方正常時互換角色，不遺失資料 |
| Failover | 故障切換 | Primary 失效，standby 接手 |
| Broker | — | 管理 Data Guard 的框架，指令 `dgmgrl` |
| FSFO | Fast-Start Failover | 自動故障切換 |
| RAC | Real Application Clusters | 多個 instance 共用一個資料庫 |
| Cache Fusion | 快取融合 | RAC 節點間直接傳送 block |
| SCAN | Single Client Access Name | RAC 單一連線名稱 |
| GoldenGate | — | 邏輯複製產品 |

## 3. 基本觀念

| | Data Guard | RAC | GoldenGate |
|---|---|---|---|
| 解決的問題 | 機房或儲存故障 | 單一主機故障、擴充運算 | 異質或跨版本複製、雙向同步 |
| 資料份數 | 兩份以上 | **一份**（共用儲存） | 兩份以上 |
| 同步單位 | Redo（block 層級） | 不需同步 | 邏輯交易 |
| 目的端可寫入 | 一般不可 | 全部可 | 可 |
| 防儲存毀損 | 可以 | **不可以** | 可以 |
| 接近的 MSSQL 概念 | Always On AG | 沒有直接對應 | Transactional replication |
| 授權 | EE 內含；唯讀開啟同時套用需 Active Data Guard | EE 的選項；SE2 不提供 | 獨立產品 |

**三者都不能取代備份**：誤刪資料會同步到 standby 與複製端，RAC 更是同一份資料。

## 4. 運作原理

### Data Guard

1. Primary 的 LGWR 寫入 online redo log。
2. Transport 程序（`TT00` 非同步或 `NSS` 同步）送出 redo。
3. Standby 的 RFS 接收並寫入 SRL。
4. MRP 將 redo 套用到 datafile。

| 保護模式 | 傳輸 | 資料遺失 | Primary 受影響程度 |
|---|---|---|---|
| Maximum Performance（預設） | ASYNC | 可能少量 | 低 |
| Maximum Availability | SYNC | 正常時為零 | Standby 失聯時自動降級繼續 |
| Maximum Protection | SYNC | 零 | 無法寫入 standby 時 **primary 會停止** |

### Switchover 與 Failover

| | Switchover | Failover |
|---|---|---|
| 前提 | 兩端正常 | Primary 無法恢復 |
| 資料遺失 | 無 | 依保護模式與 lag |
| 原 primary | 成為 standby | 需 reinstate（要有 Flashback Database）或重建 |
| 使用時機 | 維護、演練 | 災難 |

### RAC

每個節點有自己的 SGA、redo thread 與 undo tablespace，共用 datafile。節點 1 需要的 block 若在節點 2 的記憶體，透過專用網路傳送，這就是 Cache Fusion。

## 5. 架構圖

```mermaid
flowchart LR
    subgraph Primary["機房 A：RAC Primary"]
        N1["Instance 1"] <-- "Cache Fusion" --> N2["Instance 2"]
        N1 --> DB1[("共用儲存 ASM")]
        N2 --> DB1
    end
    subgraph Standby["機房 B：Physical Standby"]
        RFS["RFS"] --> SRL[("Standby Redo Log")]
        SRL --> MRP["MRP：Redo Apply"] --> DB2[("Standby Datafile")]
    end
    DB1 -- "Redo Transport" --> RFS
    DB1 -- "GoldenGate：擷取交易" --> DW[("其他資料庫")]
```

## 6. 實際操作

### 6-1 確認角色

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
SELECT name, database_role, protection_mode, open_mode, switchover_status FROM v$database;
SHOW PARAMETER cluster_database
SELECT inst_id, instance_name, host_name FROM gv$instance;
```

執行結果（實測）：

```text
NAME      DATABASE_ROLE    PROTECTION_MODE      OPEN_MODE            SWITCHOVER_STATUS
--------- ---------------- -------------------- -------------------- --------------------
FREE      PRIMARY          MAXIMUM PERFORMANCE  READ WRITE           NOT ALLOWED

1 row selected.

NAME                                 TYPE        VALUE
------------------------------------ ----------- ------------------------------
cluster_database                     boolean     FALSE

   INST_ID INSTANCE_NAME    HOST_NAME
---------- ---------------- ----------------------------------------------------------------
         1 FREE             oralab

1 row selected.
```

### 6-2 檢查 Data Guard 延遲（在 standby 執行）

> **[唯讀查詢]** 未在實驗環境執行，請依你的環境調整

```sql
SELECT name, value, time_computed FROM v$dataguard_stats WHERE name IN ('transport lag', 'apply lag');
SELECT process, status, sequence# FROM v$managed_standby;       -- 19c
SELECT name, role, action FROM v$dataguard_process;             -- 12.2 起建議
SELECT * FROM v$archive_gap;
```

### 6-3 Broker 操作

```text
DGMGRL> SHOW CONFIGURATION;              -- 唯讀查詢
DGMGRL> VALIDATE DATABASE stby;          -- 唯讀查詢，切換前必做
DGMGRL> SWITCHOVER TO stby;              -- 高風險操作
DGMGRL> FAILOVER TO stby;                -- 高風險操作
```

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `transport lag` | Redo 還沒送到的時間差，關係到 RPO |
| `apply lag` | Redo 已到但還沒套用的時間差，關係到 RTO |
| `VALIDATE DATABASE` | 檢查 standby 是否可切換 |

`V$MANAGED_STANDBY` 在新版逐步由 `V$DATAGUARD_PROCESS` 取代，請以對應版本的 Reference 為準。

## 8. 執行結果判讀

- **6-1**：單機環境為 `PRIMARY`，`cluster_database=FALSE`，`GV$INSTANCE` 只有一列。
- Broker 顯示 `SUCCESS` 才是正常；`WARNING` 或 `ERROR` 要查 `SHOW DATABASE VERBOSE`。

## 9. 實務應用

| 需求 | 建議方向 |
|---|---|
| RPO 24 小時、RTO 8 小時 | 每日備份與異地保存 |
| RPO 15 分鐘、RTO 4 小時 | 頻繁備份 archived log，備援主機 |
| RPO 接近 0、RTO 數分鐘 | Data Guard |
| 單一主機故障也不中斷 | RAC，再加 Data Guard |
| 接近零停機的跨平台遷移 | GoldenGate |

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| RAC 就是異地備援 | 共用同一份儲存 |
| Standby 可隨意唯讀查詢並同時套用 | 需要 Active Data Guard 授權 |
| Failover 後原 primary 會自動恢復 | 需要 reinstate 或重建 |

## 11. 風險與注意事項

- 絕不可在 primary 仍可能運作時直接 failover，會出現兩個 primary（split brain）。
- Primary 的 `NOLOGGING` 操作不會完整同步，應啟用 `FORCE LOGGING`。
- 26ai 的 Free 與 SE2 授權表皆不含 Data Guard，練習需使用 EE 測試環境。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「apply lag 多少」 | Standby 落後多久 |
| 「做一次 switchover 演練」 | 計畫性角色互換 |
| 「RPO zero」 | 不允許資料遺失 |

## 13. 重點摘要

- RAC 防主機故障，Data Guard 防機房故障，GoldenGate 處理邏輯複製。
- Switchover 是計畫性，failover 是不得已。
- 都要搭配備份。

## 14. 實作練習

1. 為三個你熟悉的系統訂出合理的 RPO 與 RTO，並選出方案與理由。
2. 畫出你之前實作 Data Guard 時的 redo 流程，標示每個程序。

## 15. 自我測驗

1. （觀念）RAC 為什麼不能防止儲存故障？
2. （情境）Standby 的 transport lag 為 0、apply lag 為 2 小時，此時 failover 會遺失資料嗎？
3. （情境）使用者誤刪資料，standby 可以救回嗎？

<details><summary>答案與解析</summary>

1. 所有 instance 共用同一份 datafile。
2. 不會遺失已送達的 redo，但要先套用完兩小時的 redo，RTO 拉長。
3. 一般情況刪除也會同步。除非 standby 設定延遲套用，或使用 flashback。

</details>

## 16. 延伸閱讀

- [Data Guard Concepts and Administration (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/sbydb/index.html)
- [High Availability Overview and Best Practices (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/haovw/index.html)
- [Real Application Clusters Administration and Deployment Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/racad/index.html)

---

上一章：[Restore、Recover 與 Flashback](02-Recovery-and-Flashback.md) ｜ [回首頁](../README.md) ｜ 下一章：[19c／23ai／26ai 版本差異](../12-Oracle-23ai-26ai/01-Version-Comparison.md)

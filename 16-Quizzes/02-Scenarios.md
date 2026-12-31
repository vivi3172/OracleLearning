# 情境題

12 題。每題先寫下：**可能原因、第一個檢查動作、處理方式、風險**，再看解析。

## 情境 1

上午十點，所有交易都停住，但查詢正常。Alert log 有歸檔相關錯誤。

<details><summary>解析</summary>

最可能是 archive 目的地或 FRA 已滿。ARCn 無法歸檔，redo log 不能重複使用，LGWR 停住，因此寫入全部等待。先查 `V$RECOVERY_FILE_DEST`；立即處置是擴大 FRA 上限（磁碟有空間時），或備份後用 RMAN 刪除已備份的 archived log。不要用 `rm`，RMAN 不會知道空間已釋放。

教材：[ASM、OMF 與 FRA](../06-Storage/03-ASM-OMF-FRA.md)

</details>

## 情境 2

應用程式昨晚主機維護後無法連線，得到 ORA-12514。`ps` 看得到資料庫程序，listener 也在。

<details><summary>解析</summary>

Listener 不認得該 service。先執行 `SHOW PDBS`，PDB 很可能是 `MOUNTED`，因為沒有 `SAVE STATE`。開啟 PDB、儲存狀態，再確認 `lsnrctl status`。

教材：[PDB 的建立、複製、插拔與管理](../05-Multitenant/02-PDB-Management.md)

</details>

## 情境 3

使用者說畫面卡住。你發現其 session 的 event 是 `enq: TX - row lock contention`。

<details><summary>解析</summary>

用 `V$SESSION.BLOCKING_SESSION` 找到阻擋者，確認是誰、正在做什麼、閒置多久。優先聯絡對方提交或回復；確認影響並取得同意後才 `KILL SESSION`。被 kill 的交易會 rollback，大型交易可能需要很久。

教材：[交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md)

</details>

## 情境 4

同事在 SQL\*Plus 刪除資料時忘了 `WHERE`，還沒提交。

<details><summary>解析</summary>

立即 `ROLLBACK`，不要執行任何 DDL，也不要輸入 `EXIT`：SQL\*Plus 正常離開時預設會 COMMIT。若已提交，用 Flashback Query 取回舊資料。

教材：[交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md)

</details>

## 情境 5

Procedure 編譯得到 ORA-00942，但用同一帳號直接執行 SELECT 正常。

<details><summary>解析</summary>

該表權限來自 role。Definer's rights 程式不使用 role 權限，要直接 `GRANT SELECT ON ...` 給程式擁有者。

教材：[Procedure、Function、Package 與 Trigger](../03-PLSQL/02-Stored-Program-Units.md)

</details>

## 情境 6

新進人員把 `PROCESSES` 從 300 改成 1000，下指令成功，但 `SHOW PARAMETER` 仍是 300。

<details><summary>解析</summary>

使用了 `SCOPE=SPFILE`，要重啟才生效。同時要評估記憶體與 OS 限制。若直接用 `SCOPE=BOTH`，會得到 ORA-02095。

教材：[參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md)

</details>

## 情境 7

報表 SQL 白天要 2 分鐘，半夜 3 秒，執行計畫相同。

<details><summary>解析</summary>

計畫相同就先看等待：白天的 I/O、CPU 競爭或鎖。比較兩個時段的 wait event 與 buffer gets。若 buffer gets 白天明顯較高，可能是讀取 undo 重建一致性版本。

教材：[監控、診斷與健康檢查](../10-Administration/05-Monitoring-and-Diagnostics.md)

</details>

## 情境 8

Datafile 檔案系統使用率 95%，但 Oracle 內 tablespace 使用率只有 40%。

<details><summary>解析</summary>

Datafile 已擴大到該尺寸，內部空間是空的。Oracle 端暫時不會缺空間，但 OS 端有風險。評估縮小 datafile（受最後一個 extent 的位置限制）或擴充檔案系統，並檢查 autoextend 上限。

教材：[Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md)

</details>

## 情境 9

匯出檔要給測試環境。測試環境是 19c，正式環境是 26ai。

<details><summary>解析</summary>

匯出時加上 `version=19`。含 `VECTOR`、`BOOLEAN` 欄位等新功能的物件無法完整轉到 19c，要先盤點。另外要遮罩個資。

教材：[資料載入與傳輸](../10-Administration/03-Data-Movement.md)

</details>

## 情境 10

用 CSV 匯入 10 萬筆，SQL\*Loader 顯示完成，但表中只有 99,997 筆。

<details><summary>解析</summary>

看 log 與 bad file 的 3 筆錯誤，原因可能是型別、長度或約束。修正後只重新載入 bad file，不要重新載入整份資料，以免重複。

教材：[資料載入與傳輸](../10-Administration/03-Data-Movement.md)

</details>

## 情境 11

主管問：「我們有 Data Guard，是不是可以不用每天備份？」

<details><summary>解析</summary>

不行。誤刪與邏輯錯誤會同步到 standby。Data Guard 處理主機或機房故障；備份提供回到過去的能力與異地保存。兩者目的不同。

教材：[高可用：Data Guard、RAC 與 GoldenGate](../11-Backup-Recovery-HA/03-DataGuard-RAC-GoldenGate.md)

</details>

## 情境 12

廠商建議把所有使用者放進 `DBA` role，「比較不會有權限問題」。

<details><summary>解析</summary>

拒絕。違反最小權限原則，任何帳號外洩都等於整個資料庫外洩。請廠商列出需要的物件與動作，建立專用 role，並以稽核確認使用狀況。

教材：[使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md)

</details>


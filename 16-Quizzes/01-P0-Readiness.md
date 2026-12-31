# P0 總測驗：我準備好上課了嗎？

30 題，限時 40 分鐘。先在紙上作答，再展開答案。

| 答對 | 建議 |
|---|---|
| 27～30 | 可以，剩餘時間讀 P1 |
| 24～26 | 可以，補讀答錯的章節 |
| 18～23 | 答錯的章節重讀第 3、4 節並重做實作 |
| 17 以下 | 先完成 [P0 章節](../00-Learning-Roadmap/Learning-Checklist.md) |

**1.** Linux 檔案權限 `-rw-r-----` 代表什麼？

<details><summary>答案</summary>

擁有者可讀寫，群組可讀，其他人沒有權限，即 640。

教材：[Linux 檔案系統、使用者與權限](../01-Linux/01-Filesystem-and-Permissions.md)

</details>

**2.** `su oracle` 與 `su - oracle` 有何不同？

<details><summary>答案</summary>

後者載入 oracle 的登入環境。漏掉 `-` 常使 `ORACLE_HOME`、`PATH` 不正確。

教材：[Shell、環境變數與 vi](../01-Linux/02-Shell-and-Oracle-Environment.md)

</details>

**3.** `sqlplus / as sysdba` 顯示 `Connected to an idle instance`，但資料庫明明開著，先檢查什麼？

<details><summary>答案</summary>

`ORACLE_SID` 是否正確（含大小寫），以及 `ORACLE_HOME` 是否與執行中的 instance 相同。

教材：[Shell、環境變數與 vi](../01-Linux/02-Shell-and-Oracle-Environment.md)

</details>

**4.** 如何確認主機上的 1521 port 有程式在監聽？

<details><summary>答案</summary>

`ss -lntp`，搭配 `grep 1521`。

教材：[程序、資源、網路與 Log 排查](../01-Linux/03-Process-Resource-Network-Logs.md)

</details>

**5.** `DATE` 型別是否包含時間？查某一天的資料要注意什麼？

<details><summary>答案</summary>

包含時分秒。使用 `>= 當天 AND < 隔天`，不要用等號。

教材：[Oracle SQL 基礎](../02-SQL/01-SQL-Fundamentals.md)

</details>

**6.** 在 Oracle 中，`WHERE col = ''` 會查到資料嗎？

<details><summary>答案</summary>

不會。空字串等於 NULL，要用 `IS NULL`。

教材：[Oracle SQL 基礎](../02-SQL/01-SQL-Fundamentals.md)

</details>

**7.** SQL\*Plus 中 `INSERT` 後執行 `CREATE TABLE`，再 `ROLLBACK`，INSERT 還在嗎？

<details><summary>答案</summary>

還在。DDL 會先自動 COMMIT。

教材：[交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md)

</details>

**8.** 查詢執行中，別人修改並提交資料，查詢會看到新值嗎？

<details><summary>答案</summary>

不會。查詢依開始時的 SCN，從 undo 重建舊版本。

教材：[交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md)

</details>

**9.** Oracle 中讀取會阻擋寫入嗎？

<details><summary>答案</summary>

一般查詢不會，寫入也不會阻擋讀取。兩個寫入同一列才會等待。

教材：[交易、鎖定與讀取一致性](../02-SQL/02-Transactions-Locks-Read-Consistency.md)

</details>

**10.** PL/SQL 的 `SELECT INTO` 查到零筆或多筆各會怎樣？

<details><summary>答案</summary>

分別引發 `NO_DATA_FOUND`、`TOO_MANY_ROWS`。

教材：[PL/SQL 基礎](../03-PLSQL/01-PLSQL-Fundamentals.md)

</details>

**11.** 用一句話說明 instance 與 database。

<details><summary>答案</summary>

Instance 是記憶體加背景程序，database 是磁碟檔案。

教材：[Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md)

</details>

**12.** 哪個背景程序負責把 redo 寫到磁碟？哪個負責寫 datafile？

<details><summary>答案</summary>

LGWR；DBWn。

教材：[Instance、Database、記憶體與背景程序](../04-Oracle-Architecture/01-Instance-and-Database.md)

</details>

**13.** `COMMIT` 完成的條件是什麼？

<details><summary>答案</summary>

該交易的 redo 已寫入 online redo log。資料 block 可以稍後才寫入 datafile。

教材：[實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md)

</details>

**14.** Undo 與 redo 各用來做什麼？

<details><summary>答案</summary>

Undo 用於 rollback 與一致性讀取；redo 用於當機與媒體復原。

教材：[實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md)

</details>

**15.** Log switch 後，ARCHIVELOG 模式會多做什麼？

<details><summary>答案</summary>

ARCn 把寫滿的 redo log 複製成 archived log，完成前該組不能被覆蓋。

教材：[實體檔案、Redo、Undo、SCN 與 Checkpoint](../04-Oracle-Architecture/02-Files-Redo-Undo-SCN.md)

</details>

**16.** NOMOUNT、MOUNT、OPEN 分別開啟什麼？

<details><summary>答案</summary>

參數檔；control file；datafile 與 redo log。

教材：[參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md)

</details>

**17.** `SCOPE=SPFILE` 的修改何時生效？

<details><summary>答案</summary>

下次重啟。

教材：[參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md)

</details>

**18.** 哪一種 shutdown 之後需要 instance recovery？

<details><summary>答案</summary>

`ABORT`。其他方式都是一致性關閉。

教材：[參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md)

</details>

**19.** 忘記資料字典 view 名稱時怎麼辦？

<details><summary>答案</summary>

查 `DICTIONARY`，例如 `WHERE table_name LIKE '%TABLESPACE%'`。

教材：[資料字典與動態效能視圖](../09-Database-Objects/02-Data-Dictionary.md)

</details>

**20.** 在 `CDB$ROOT` 執行 `CREATE USER hr ...` 得到 ORA-65096，為什麼？

<details><summary>答案</summary>

Root 中只能建立 common user，名稱要以 `C##` 開頭。通常是忘記切換到 PDB。

教材：[Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md)

</details>

**21.** CDB 重啟後 PDB 停在 MOUNTED，如何讓它自動開啟？

<details><summary>答案</summary>

開啟後執行 `ALTER PLUGGABLE DATABASE ... SAVE STATE`。

教材：[PDB 的建立、複製、插拔與管理](../05-Multitenant/02-PDB-Management.md)

</details>

**22.** `DROP PLUGGABLE DATABASE` 的 `KEEP DATAFILES` 用在什麼情況？

<details><summary>答案</summary>

Unplug 之後要保留檔案給另一個 CDB 使用。

教材：[PDB 的建立、複製、插拔與管理](../05-Multitenant/02-PDB-Management.md)

</details>

**23.** Tablespace、segment、extent、block 的關係？

<details><summary>答案</summary>

Tablespace 包含 segment，segment 由 extent 組成，extent 是連續的 block。

教材：[Tablespace、Datafile 與邏輯儲存結構](../06-Storage/01-Tablespace-and-Datafile.md)

</details>

**24.** 帳號有 `CREATE TABLE`，INSERT 時得到 ORA-01950，缺什麼？

<details><summary>答案</summary>

該 tablespace 的配額。

教材：[使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md)

</details>

**25.** 撤銷 `WITH GRANT OPTION` 給出的物件權限，對下一層有何影響？

<details><summary>答案</summary>

會一併撤銷。系統權限的 `WITH ADMIN OPTION` 則不會。

教材：[使用者、權限與角色](../08-Security/01-Users-Privileges-Roles.md)

</details>

**26.** Listener 停止後，已連線的使用者會斷線嗎？

<details><summary>答案</summary>

不會，只有新連線受影響。

教材：[Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md)

</details>

**27.** `lsnrctl status` 顯示服務 `UNKNOWN` 是異常嗎？

<details><summary>答案</summary>

不是，代表靜態註冊。

教材：[Oracle Net 與 Listener](../07-Network/01-Oracle-Net-and-Listener.md)

</details>

**28.** `tnsping` 成功但 sqlplus 得到 ORA-12514，為什麼？

<details><summary>答案</summary>

`tnsping` 只確認 listener 有回應，不檢查 service。

教材：[命名方法、Shared Server 與連線排錯](../07-Network/02-Naming-SharedServer-Troubleshooting.md)

</details>

**29.** 什麼情況不適合用 shared server？

<details><summary>答案</summary>

長時間查詢、大量資料處理、管理操作如啟停。

教材：[命名方法、Shared Server 與連線排錯](../07-Network/02-Naming-SharedServer-Troubleshooting.md)

</details>

**30.** Data Pump 匯出檔會出現在哪台主機？

<details><summary>答案</summary>

資料庫伺服器上，directory object 指定的目錄。

教材：[資料載入與傳輸](../10-Administration/03-Data-Movement.md)

</details>


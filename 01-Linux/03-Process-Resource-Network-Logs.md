# 程序、資源、網路與 Log 排查

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P0** | 75 分鐘 | 28、29 | 需要 |

**先備章節**：[Shell、環境變數與 vi](02-Shell-and-Oracle-Environment.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 從 `ps` 輸出辨認 Oracle 的背景程序、連線程序與 listener。
- 判斷主機瓶頸是在 CPU、記憶體、磁碟還是網路。
- 檢查 port 是否有監聽、遠端連不連得到。
- 用 `tail`、`grep` 從大型 log 找出關鍵錯誤。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| Process / PID | 程序／程序編號 | 執行中的程式及其編號 |
| Daemon | 常駐程式 | 在背景持續服務的程式，如 listener |
| Signal | 訊號 | 傳給程序的通知，`kill` 預設送 SIGTERM（15），`-9` 是 SIGKILL |
| Load average | 平均負載 | 1、5、15 分鐘內執行中與等待中的程序數平均 |
| Shared memory | 共享記憶體 | 多個程序共用的記憶體，Oracle 的 SGA 就在這裡 |
| Swap | 置換空間 | 用磁碟充當記憶體，SGA 若被置換會非常慢 |
| HugePages | 大型記憶體分頁 | 用 2MB 分頁取代 4KB，降低管理大型 SGA 的成本 |
| iowait | I/O 等待 | CPU 閒置且有 I/O 尚未完成的時間比例 |
| Port | 連接埠 | 同一個 IP 上區分服務的編號，Oracle listener 慣用 1521 |
| Socket | 通訊端點 | IP 加 port 的連線端點 |

## 3. 基本觀念

SQL Server 是**單一程序、多執行緒**：工作管理員裡只看到 `sqlservr.exe`。Oracle 在 Linux 上預設是**多程序**架構，每個背景工作、每條 dedicated 連線都是獨立的 OS process。

因此 Linux 的程序工具對 Oracle DBA 特別有用：可以直接看到哪一條連線吃掉 CPU，再把 PID 對應回資料庫 session。這也是課程會要求 Linux 基礎的主要原因之一。

## 4. 運作原理

### 程序命名規則

| 樣式 | 意義 |
|---|---|
| `ora_pmon_ORCL`（19c）<br/>`db_pmon_FREE`（26ai 實測） | `前綴_背景程序_SID`，屬於某個 instance |
| `oracleFREE (LOCAL=NO)` | 透過 listener 進來的 server process |
| `oracleFREE (DESCRIPTION=(LOCAL=YES)...)` | 本機直接連線的 server process |
| `tnslsnr LISTENER` | Listener，與 instance 是不同的程式 |

確認 instance 是否存在最快的方法是找 `pmon`。Instance 活著就一定有它。

> **版本差異（實測）**：19c 的程序名稱是 `ora_pmon_SID`；本教材的 26ai Free 23.26.4 在 `ps -ef` 顯示為 `db_pmon_SID`。沿用 `grep ora_pmon` 的舊監控腳本會誤判資料庫未啟動。建議改用兩版都適用的 `grep '[_]pmon_'`。

### 排查方向

效能問題先判斷是「哪一種資源」不足，再決定往資料庫的哪個方向查：

| 現象 | 往哪裡查 |
|---|---|
| `us` CPU 很高 | 找耗 CPU 的 PID，對應到 SQL |
| `wa` 很高、磁碟 `await` 高 | 查全表掃描、checkpoint、備份是否正在執行 |
| Swap 持續進出（`si`、`so` 不為 0） | SGA 與 PGA 總和是否超過實體記憶體 |
| 主機很閒但應用程式很慢 | 多半是 lock 等待或網路，去看資料庫 wait event |

## 5. 排查流程圖

```mermaid
flowchart TD
    A["使用者回報：資料庫連不上"] --> B{"主機 ping 得到？"}
    B -- 否 --> N1["查網路、主機"]
    B -- 是 --> C{"port 1521 通？"}
    C -- 否 --> D["主機上查 ss -lnt<br/>與防火牆"]
    C -- 是 --> E{"有 pmon？"}
    E -- 否 --> F["instance 沒啟動<br/>查 alert log"]
    E -- 是 --> G{"lsnrctl 看得到 service？"}
    G -- 否 --> H["註冊問題，見 Listener 章節"]
    G -- 是 --> I["檢查帳號、service name<br/>與資料庫錯誤"]
```

## 6. 實際操作

### 6-1 觀察 Oracle 程序

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
ps -ef | grep '[p]mon'
ps -ef | grep '[t]nslsnr'
ps -eo pid,ppid,pcpu,rss,etime,args --sort=-rss | grep -E 'PID|(ora|db)_[a-z0-9]+_FREE' | grep -v grep | head -8
```

執行結果（實測）：

```text
oracle       178       1  0 02:53 ?        00:00:00 db_pmon_FREE
oracle       171       1  0 02:53 ?        00:00:00 /opt/oracle/product/26ai/dbhomeFree/bin/tnslsnr LISTENER -inherit
    PID    PPID %CPU   RSS     ELAPSED COMMAND
    253       1  0.3 280580      03:45 db_bg00_FREE
    660       1  0.7 275644      03:41 db_m006_FREE
    546       1  0.5 252384      03:42 db_j001_FREE
    247       1  0.2 250420      03:45 db_mmon_FREE
    544       1  0.2 249320      03:42 db_j000_FREE
    652       1  0.3 247208      03:41 db_m003_FREE
    548       1  0.4 237932      03:42 db_j002_FREE
```

### 6-2 CPU 與負載

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
uptime
nproc
top -b -n 1 | head -12
```

執行結果（實測）：

```text
 02:56:35 up 14 min,  0 users,  load average: 0.04, 0.26, 0.20
4
top - 02:56:36 up 14 min,  0 users,  load average: 0.04, 0.26, 0.20
Tasks:  73 total,   2 running,  71 sleeping,   0 stopped,   0 zombie
%Cpu(s):  0.0 us,  0.0 sy,  0.0 ni,100.0 id,  0.0 wa,  0.0 hi,  0.0 si,  0.0 st
MiB Mem :  16087.1 total,    773.3 free,   2799.2 used,  14395.5 buff/cache
MiB Swap:      0.0 total,      0.0 free,      0.0 used.  13287.9 avail Mem

    PID USER      PR  NI    VIRT    RES    SHR S  %CPU  %MEM     TIME+ COMMAND
    253 oracle    20   0 3611556 280580 231644 S   6.7   1.7   0:00.79 ora_scm+
      1 oracle    20   0    4612   3736   3112 S   0.0   0.0   0:00.05 startPr+
    171 oracle    20   0  252768  30024  24504 S   0.0   0.2   0:00.03 tnslsnr
    178 oracle    20   0 2179408  86084  81868 S   0.0   0.5   0:00.04 ora_pmo+
    185 oracle    20   0 2179408  83076  78880 S   0.0   0.5   0:00.01 ora_clm+
```

### 6-3 記憶體

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
free -h
grep -E 'HugePages_Total|Hugepagesize' /proc/meminfo
df -h /dev/shm
```

執行結果（實測）：

```text
               total        used        free      shared  buff/cache   available
Mem:            15Gi       2.7Gi       775Mi       1.5Gi        14Gi        12Gi
Swap:             0B          0B          0B
HugePages_Total:       0
Hugepagesize:       2048 kB
Filesystem      Size  Used Avail Use% Mounted on
shm             2.0G  1.1M  2.0G   1% /dev/shm
```

### 6-4 磁碟 I/O

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
vmstat 1 3
iostat -dx 1 1 | head -8
```

執行結果（實測）：

```text
procs -----------memory---------- ---swap-- -----io---- -system-- ------cpu-----
 r  b   swpd   free   buff  cache   si   so    bi    bo   in   cs us sy id wa st
 1  0      0 789368  52472 14688544    0    0   227  6238  613 1037  6  2 91  0  0
 0  0      0 789204  52472 14688588    0    0     0    40  890 1476  1  0 99  0  0
 0  0      0 791192  52472 14688588    0    0     0     0  879 1474  1  0 98  0  0
Linux 6.18.44-fc-v5796 (oralab)         12/31/26         _x86_64_        (4 CPU)

Device            r/s     rkB/s   rrqm/s  %rrqm r_await rareq-sz     w/s     wkB/s   wrqm/s  %wrqm w_await wareq-sz     d/s     dkB/s   drqm/s  %drqm d_await dareq-sz     f/s f_await  aqu-sz  %util
vda             23.14    710.63     1.48   6.01    0.22    30.71   46.79  24777.52    68.87  59.54    4.50   529.55    3.55  10486.71     0.00   0.00    0.77  2957.33    0.00    0.00    0.22   1.84
vdb              0.22     12.17     0.00   0.00    0.22    54.32    0.00      0.00     0.00   0.00    0.00     0.00    0.00      0.00     0.00   0.00    0.00     0.00    0.00    0.00    0.00   0.00
vdc              5.11    155.66     0.05   0.89    3.56    30.48    0.00      0.00     0.00   0.00    0.00     0.00    0.00      0.00     0.00   0.00    0.00     0.00    0.00    0.00    0.02   0.04
vdd              1.29     23.27     0.00   0.09    2.36    18.02    0.00      0.00     0.00   0.00    0.00     0.00    0.00      0.00     0.00   0.00    0.00     0.00    0.00    0.00    0.00   0.00
vde              0.03      0.70     0.00   0.00    0.14    27.18    0.00      0.00     0.00   0.00    0.00     0.00    0.00      0.00     0.00   0.00    0.00     0.00    0.00    0.00    0.00   0.00
```

### 6-5 網路與 port

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
ss -lnt
hostname
timeout 3 bash -c '</dev/tcp/localhost/1521' && echo "1521 可連線"
timeout 3 bash -c '</dev/tcp/localhost/1599' 2>/dev/null || echo "1599 無法連線"
```

執行結果（實測）：

```text
State  Recv-Q Send-Q Local Address:Port  Peer Address:Port
LISTEN 0      4096      127.0.0.11:41693      0.0.0.0:*
LISTEN 0      1024         0.0.0.0:1521       0.0.0.0:*
LISTEN 0      1024         0.0.0.0:43935      0.0.0.0:*
oralab
1521 可連線
1599 無法連線
```

### 6-6 查 log

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
cd $ORACLE_BASE/diag/rdbms/free/FREE/trace
tail -5 alert_FREE.log
grep -c 'ORA-' alert_FREE.log
grep -n 'Completed: ALTER DATABASE' alert_FREE.log | tail -3
```

執行結果（實測）：

```text
2026-12-31T02:54:21.795387+00:00
FREEPDB1(3):Resize operation completed for file# 15, fname /opt/oracle/oradata/FREE/FREEPDB1/users01.dbf, old size 7168K, new size 73728K
FREEPDB1(3):TABLE SYS.WRI$_OPTSTAT_HISTHEAD_HISTORY: ADDED INTERVAL PARTITION SYS_P596 (46386) VALUES LESS THAN (TO_DATE(' 2027-01-01 00:00:00', 'SYYYY-MM-DD HH24:MI:SS', 'NLS_CALENDAR=GREGORIAN'))
2026-12-31T02:55:13.076983+00:00
FREEPDB1(3):JIT: pid 807 requesting full stop
2
142:Completed: ALTER DATABASE   MOUNT
166:Completed: ALTER DATABASE OPEN
```

### 6-7 把 OS PID 對應到資料庫 session

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
COL username FORMAT a10
COL program FORMAT a34
SELECT p.spid AS os_pid, s.sid, s.serial#, s.username, s.program
FROM   v$session s JOIN v$process p ON s.paddr = p.addr
WHERE  s.type = 'USER';
```

執行結果（實測）：

```text
OS_PID                          SID    SERIAL# USERNAME   PROGRAM
------------------------ ---------- ---------- ---------- ----------------------------------
544                              41      60439            oracle@oralab (J000)
546                             207      18873            oracle@oralab (J001)
548                              43      24455            oracle@oralab (J002)
550                             162       1042            oracle@oralab (J003)
1610                             60      15213 SYS        sqlplus@oralab (TNS V1-V3)

5 rows selected.
```

## 7. 指令解析

| 指令 | 說明 |
|---|---|
| `ps -ef` | 列出所有程序，含父程序（PPID）與完整指令 |
| `ps -eo 欄位 --sort=-rss` | 自訂欄位並依記憶體遞減。Oracle 程序的 RSS 含共享的 SGA，**不可直接加總** |
| `top` | 即時畫面。按 `P` 依 CPU、`M` 依記憶體排序，按 `c` 顯示完整指令，`q` 離開 |
| `vmstat 1 3` | 每 1 秒取樣、共 3 次。**第一行是開機以來平均**，應該看後面幾行 |
| `iostat -dx` | 磁碟延伸統計，`r_await`、`w_await` 是平均延遲（毫秒） |
| `ss -lnt` | `-l` 監聽中、`-n` 顯示數字、`-t` TCP。加 `-p` 顯示程序 |
| `</dev/tcp/主機/port` | Bash 內建的 TCP 測試，沒有 `telnet` 或 `nc` 時很實用 |
| `tail -f 檔案` | 持續顯示新內容，`Ctrl+C` 結束 |
| `grep -n -i -A 3 -B 3` | 顯示行號、不分大小寫、顯示前後各 3 行 |

## 8. 執行結果判讀

- **Load average 要和 CPU 數比**：4 核主機的 load 為 4 代表剛好滿載，不是 400%。Linux 的 load 也包含等待 I/O 的程序。
- **`free` 看 `available`，不是 `free`**：Linux 會用閒置記憶體做檔案快取，`free` 很低是正常現象。
- **`ss -lnt` 的 Local Address**：`0.0.0.0:1521` 表示所有網路介面都可連；`127.0.0.1:1521` 只有本機能連，遠端會失敗。
- **`vmstat` 的 `si`、`so`**：持續不為 0 才代表記憶體壓力，偶爾出現不必緊張。

## 9. 實務應用

- 每日檢查：`df -h`、`free -h`、`uptime`、alert log 的 ORA- 錯誤。
- 某個 `oracleFREE` 程序占滿一個核心：用 6-7 的查詢把 PID 對應到 session，再查 `sql_id`，不需要先 kill。
- 應用程式連不上：依第 5 節流程圖從網路往資料庫逐層排除。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| `ping` 不通就是主機當機 | 很多環境封鎖 ICMP，要再測 port |
| 有 listener 就代表資料庫開著 | 兩者是獨立程式，listener 活著但 instance 可以是關閉的 |
| Free memory 很少要趕快加記憶體 | 看 `available` 與 swap 進出 |
| 程序卡住就 `kill -9` | 見下一節 |

## 11. 風險與注意事項

- **絕對不要對背景程序（pmon、lgwr 等）執行 `kill -9`**。關鍵背景程序消失會讓整個 instance 立即終止。
- 要中止使用者連線，優先用 SQL：`ALTER SYSTEM KILL SESSION 'sid,serial#' IMMEDIATE;`，它屬於高風險操作，會 rollback 該 session 未提交的交易，大型交易的 rollback 可能很久。
- 不要用 `ipcrm` 隨意清除共享記憶體，這等於抽掉 SGA。
- Alert log 可以輪替或清理，但不要對使用中的檔案直接 `rm`，空間不一定會釋放。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「看 pmon 在不在」 | 確認 instance 是否啟動 |
| 「tail alert log」 | 用 `tail -f` 追蹤 alert log |
| 「這台 I/O bound」 | 瓶頸在磁碟，不是 CPU |
| 「SPID 是多少」 | Server process 的 OS PID，來自 `v$process.spid` |

## 13. 重點摘要

- Oracle 在 Linux 預設是多程序架構，PID 可以對應回 session。
- `pmon` 代表 instance，`tnslsnr` 代表 listener，互相獨立。
- 記憶體看 `available` 與 swap，負載要和 CPU 數比較。
- 結束連線用 SQL，不要 `kill -9` 背景程序。

## 14. 實作練習

1. 計算目前 instance 有多少個背景程序。
2. 在一個視窗 `tail -f` alert log，另一個視窗執行 `ALTER SYSTEM SWITCH LOGFILE;`（環境異動，僅限測試環境），觀察新增的紀錄。
3. 找出自己目前 SQL*Plus session 對應的 OS PID，再用 `ps -fp` 驗證。

<details><summary>參考答案</summary>

1. `ps -ef | grep -E -c '(ora|db)_[a-z0-9]+_FREE$'`
2. 會看到 `Thread 1 advanced to log sequence ...` 之類的訊息，ARCHIVELOG 模式還會看到封存紀錄。
3. `SELECT p.spid FROM v$process p JOIN v$session s ON s.paddr=p.addr WHERE s.sid = SYS_CONTEXT('USERENV','SID');`，再執行 `ps -fp 該PID`。

</details>

## 15. 自我測驗

1. （觀念）`ora_pmon_ORCL` 與 `oracleORCL (LOCAL=NO)` 有何不同？
2. （觀念）4 核主機 load average 為 3.8，算過載嗎？
3. （情境）`lsnrctl status` 正常，但找不到 pmon，使用者會遇到什麼情況？
4. （情境）`free -h` 顯示 free 只剩 300MB、available 有 20GB，需要處理嗎？

<details><summary>答案與解析</summary>

1. 前者是背景程序，代表 instance；後者是服務某條遠端連線的 server process。
2. 接近滿載但未明顯過載。要再看是 CPU 還是 I/O 等待造成。
3. Listener 收得到請求，但沒有可用的 instance。通常得到 ORA-12514，因為動態註冊的 service 已消失；若有靜態註冊，則可能得到 ORA-01034。
4. 不需要。記憶體被檔案快取使用，需要時可立即回收。

</details>

## 16. 延伸閱讀

- [Database Concepts (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/cncpt/index.html)：Process Architecture
- [Database Administrator's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/admin/index.html)：Managing Processes
- [Database Installation Guide for Linux (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/ladbi/index.html)：HugePages 與核心參數

---

上一章：[Shell、環境變數與 vi](02-Shell-and-Oracle-Environment.md) ｜ [回首頁](../README.md) ｜ 下一章：[Oracle SQL 基礎](../02-SQL/01-SQL-Fundamentals.md)

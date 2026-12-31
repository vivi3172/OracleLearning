# Linux 檔案系統、使用者與權限

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P0** | 90 分鐘 | 預備知識（非課程單元） | 需要 |

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

讀完本章，你應該能：

- 說出 Oracle 的軟體、資料檔、log 分別放在 Linux 的哪個目錄，為什麼要分開。
- 看懂 `ls -l` 的每一欄，判斷「oracle 使用者能不能讀寫這個檔案」。
- 說明 `oracle`、`oinstall`、`dba` 各自的用途，以及它們和 `sqlplus / as sysdba` 的關係。
- 分辨安全的查看指令，以及 `rm`、`chown -R` 這類高風險指令。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| Kernel | 核心 | 作業系統的中樞，管理 CPU、記憶體、磁碟。Oracle 的所有 I/O 最後都要請它代勞 |
| Distribution（Distro） | 發行版 | Kernel 加上工具的完整套件，如 Oracle Linux、RHEL |
| File system | 檔案系統 | 磁碟上組織檔案的方式，常見為 XFS、ext4 |
| Mount point | 掛載點 | 把一顆磁碟「接到」某個目錄。Linux 沒有 `C:`、`D:` |
| Absolute path | 絕對路徑 | 從 `/` 開始寫的完整路徑，在哪裡執行結果都一樣 |
| Relative path | 相對路徑 | 從目前目錄算起的路徑，如 `../trace` |
| UID / GID | 使用者／群組編號 | Linux 實際用數字認人，名稱只是對照 |
| Owner / Group / Others | 擁有者／群組／其他人 | 權限的三種對象 |
| Permission（rwx） | 權限 | read、write、execute |
| Root | 根目錄或超級使用者 | `/` 是根目錄，`root` 是最高權限帳號，兩者不同 |
| Inode | 索引節點 | 記錄檔案屬性的結構。檔案太多時，空間沒滿也可能用盡 inode |
| Symbolic link | 符號連結 | 類似 Windows 捷徑，但程式會直接當成真檔案 |

## 3. 基本觀念

### 這是什麼、為什麼需要

Windows 以磁碟代號區分空間，Linux 只有**一棵目錄樹**。每顆磁碟都掛在樹的某個分支上，所以 `/u01` 和 `/u02` 看起來像兩個普通資料夾，實際上可能是兩組不同的儲存設備。

DBA 需要這個概念，因為 Oracle 會把不同性質的檔案分開放：

| 檔案 | 慣用位置（OFA 風格） | 為什麼分開 |
|---|---|---|
| Oracle 軟體 | `/u01/app/oracle/product/...` | 升級與 patch 只動軟體，不碰資料 |
| Datafile | `/u02/oradata/...` | 量大、隨機 I/O 多 |
| Archived log、備份 | `/u03/fra/...` | 資料碟損壞時，備份還在 |
| Log、trace | `$ORACLE_BASE/diag` | 會持續成長，不該塞滿資料碟 |

OFA（Optimal Flexible Architecture）是 Oracle 建議的目錄命名慣例，並非強制。本教材的容器環境使用 `/opt/oracle`，就是另一種合法配置。

### 與 Windows、MSSQL 的對照

| 你熟悉的 | Linux／Oracle 對應 |
|---|---|
| `C:\Program Files\Microsoft SQL Server` | `$ORACLE_HOME` |
| `D:\Data\*.mdf` | `/u02/oradata/.../*.dbf` |
| Windows 服務帳號 | OS 使用者 `oracle` |
| 本機 Administrators 群組 | 不完全等同，最接近的是 OS 群組 `dba` |
| NTFS ACL | `rwx` 權限（另有 POSIX ACL） |

## 4. 運作原理

### 權限如何判定

存取檔案時，核心依序檢查，**符合第一個身分就停止**：

1. 你是 owner 嗎？是，就只看 owner 那組權限。
2. 你在檔案的 group 裡嗎？是，就只看 group 那組。
3. 都不是，看 others。

因此 owner 若沒有讀取權，即使 others 可讀，owner 仍然讀不到。目錄的 `x` 代表「可以進入」，只有 `r` 沒有 `x` 時，看得到名字卻打不開內容。

### 為什麼群組成員可以不用密碼登入資料庫

`sqlplus / as sysdba` 使用 **OS authentication**：Oracle 檢查目前的 OS 使用者是否屬於安裝時指定的 OSDBA 群組（通常叫 `dba`）。屬於，就以 SYS 身分連入，不驗證資料庫密碼。

結論是：**能登入 `oracle` 帳號的人，就等於擁有整個資料庫**。這也是 OS 帳號管理屬於資料庫安全一環的原因。

## 5. 架構圖

```mermaid
flowchart TD
    R["/ 根目錄"] --> ETC["/etc<br/>設定檔：oratab、hosts"]
    R --> HOME["/home/oracle<br/>oracle 使用者家目錄"]
    R --> VAR["/var/log<br/>作業系統 log"]
    R --> TMP["/tmp<br/>暫存，可能被清除"]
    R --> U01["/u01 掛載點 A"]
    R --> U02["/u02 掛載點 B"]
    R --> U03["/u03 掛載點 C"]
    U01 --> OB["ORACLE_BASE"]
    OB --> OH["ORACLE_HOME<br/>軟體"]
    OB --> DIAG["diag<br/>alert log 與 trace"]
    U02 --> DF["datafile、control file、redo log"]
    U03 --> FRA["FRA：archive log、備份"]
```

## 6. 實際操作

### 6-1 我是誰、我在哪

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
whoami
id
pwd
```

執行結果（實測）：

```text
oracle
uid=54321(oracle) gid=54321(oinstall) groups=54321(oinstall),54322(dba),54323(oper),54324(backupdba),54325(dgdba),54326(kmdba),54330(racdba)
/home/oracle
```

### 6-2 瀏覽 Oracle 資料檔目錄

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
ls -lh /opt/oracle/oradata/FREE
```

執行結果（實測）：

```text
total 2.4G
drwxr-x--- 2 oracle oinstall 4.0K Oct 18 04:43 FREEPDB1
-rw-r----- 1 oracle oinstall  18M Dec 31 02:55 control01.ctl
-rw-r----- 1 oracle oinstall  18M Dec 31 02:55 control02.ctl
drwxr-x--- 2 oracle oinstall 4.0K Oct 18 04:40 pdbseed
-rw-r----- 1 oracle oinstall 201M Dec 31 02:55 redo01.log
-rw-r----- 1 oracle oinstall 201M Dec 31 02:53 redo02.log
-rw-r----- 1 oracle oinstall 201M Dec 31 02:53 redo03.log
-rw-r----- 1 oracle oinstall 681M Dec 31 02:53 sysaux01.dbf
-rw-r----- 1 oracle oinstall 1.1G Dec 31 02:53 system01.dbf
-rw-r----- 1 oracle oinstall  21M Oct 18 04:41 temp01.dbf
-rw-r----- 1 oracle oinstall  26M Dec 31 02:53 undotbs01.dbf
-rw-r----- 1 oracle oinstall 7.1M Dec 31 02:53 users01.dbf
```

### 6-3 絕對路徑與相對路徑

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
cd /opt/oracle/oradata/FREE
pwd
cd ../..
pwd
ls -d oradata/FREE/FREEPDB1
```

執行結果（實測）：

```text
/opt/oracle/oradata/FREE
/opt/oracle
oradata/FREE/FREEPDB1
```

### 6-4 建立、複製、改名、刪除（只在練習目錄）

> **[環境異動]** 執行身分：`OS 使用者 oracle`

```bash
mkdir -p /tmp/lab/dir1
echo "hello oracle" > /tmp/lab/dir1/a.txt
cp -p /tmp/lab/dir1/a.txt /tmp/lab/dir1/b.txt
mv /tmp/lab/dir1/b.txt /tmp/lab/dir1/c.txt
ls -l /tmp/lab/dir1
```

執行結果（實測）：

```text
total 8
-rw-rw-rw- 1 oracle oinstall 13 Dec 31 02:55 a.txt
-rw-rw-rw- 1 oracle oinstall 13 Dec 31 02:55 c.txt
```

### 6-5 調整權限

> **[環境異動]** 執行身分：`OS 使用者 oracle`

```bash
chmod 640 /tmp/lab/dir1/a.txt
ls -l /tmp/lab/dir1/a.txt
chmod g+w,o+r /tmp/lab/dir1/a.txt
ls -l /tmp/lab/dir1/a.txt
stat -c '%A %a %U:%G %n' /tmp/lab/dir1/a.txt
```

執行結果（實測）：

```text
-rw-r----- 1 oracle oinstall 13 Dec 31 02:55 /tmp/lab/dir1/a.txt
-rw-rw-r-- 1 oracle oinstall 13 Dec 31 02:55 /tmp/lab/dir1/a.txt
-rw-rw-r-- 664 oracle:oinstall /tmp/lab/dir1/a.txt
```

### 6-6 尋找檔案

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
find $ORACLE_BASE/diag -name "alert_*.log" 2>/dev/null
find /opt/oracle/oradata -name "*.dbf" -size +100M -exec ls -lh {} \;
```

執行結果（實測）：

```text
/opt/oracle/diag/rdbms/free/FREE/trace/alert_FREE.log
-rw-r----- 1 oracle oinstall 681M Dec 31 02:53 /opt/oracle/oradata/FREE/sysaux01.dbf
-rw-r----- 1 oracle oinstall 411M Dec 31 02:54 /opt/oracle/oradata/FREE/FREEPDB1/sysaux01.dbf
-rw-r----- 1 oracle oinstall 101M Dec 31 02:53 /opt/oracle/oradata/FREE/FREEPDB1/undotbs01.dbf
-rw-r----- 1 oracle oinstall 301M Dec 31 02:53 /opt/oracle/oradata/FREE/FREEPDB1/system01.dbf
-rw-r----- 1 oracle oinstall 401M Oct 18 04:42 /opt/oracle/oradata/FREE/pdbseed/sysaux01.dbf
-rw-r----- 1 oracle oinstall 101M Oct 18 04:42 /opt/oracle/oradata/FREE/pdbseed/undotbs01.dbf
-rw-r----- 1 oracle oinstall 291M Oct 18 04:42 /opt/oracle/oradata/FREE/pdbseed/system01.dbf
-rw-r----- 1 oracle oinstall 1.1G Dec 31 02:53 /opt/oracle/oradata/FREE/system01.dbf
```

### 6-7 磁碟與 inode

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
df -hT /opt/oracle/oradata
df -i /opt/oracle/oradata
du -sh /opt/oracle/oradata/FREE /opt/oracle/diag
```

執行結果（實測）：

```text
Filesystem     Type     Size  Used Avail Use% Mounted on
overlay        overlay  252G   21G   49G  30% /
Filesystem       Inodes  IUsed    IFree IUse% Mounted on
overlay        16777216 252578 16524638    2% /
4.1G        /opt/oracle/oradata/FREE
5.7M        /opt/oracle/diag
```

### 6-8 變更擁有者（需要 root）

> **[高風險操作]** 未在實驗環境執行，請依你的環境調整

```bash
# 例：root 複製檔案後，把擁有者改回 oracle。執行前先用 ls -ld 確認路徑
chown oracle:oinstall /u02/oradata/ORCL/users01.dbf
```

## 7. 指令解析

| 指令 | 說明 |
|---|---|
| `ls -lh` | `-l` 詳細列表，`-h` 以 K/M/G 顯示大小。加 `-a` 顯示隱藏檔，加 `-t` 依時間排序 |
| `mkdir -p` | 連同不存在的上層目錄一起建立，已存在也不報錯 |
| `cp -p` | 保留權限、擁有者（需權限）與時間。複製 Oracle 檔案時很重要 |
| `chmod 640` | 三個數字依序為 owner、group、others；r=4、w=2、x=1，相加而成 |
| `chmod g+w` | 符號寫法，只加上 group 的寫入權，不影響其他權限 |
| `chown 使用者:群組` | 變更擁有者，需要 root。`-R` 會遞迴套用 |
| `find 路徑 -name` | 依名稱搜尋；`-size +100M` 大於 100MB；`-mtime +7` 超過 7 天前修改 |
| `2>/dev/null` | 丟棄錯誤訊息，詳見[下一章](02-Shell-and-Oracle-Environment.md) |
| `df` / `du` | `df` 看檔案系統剩多少，`du` 看某目錄用多少 |

數字權限速查：`7`=rwx、`6`=rw-、`5`=r-x、`4`=r--、`0`=無。

## 8. 執行結果判讀

以 6-2 其中一行為例：

```text
-rw-r----- 1 oracle oinstall 1.1G Dec 31 02:53 system01.dbf
```

| 片段 | 意義 |
|---|---|
| `-` | 檔案類型：`-` 一般檔、`d` 目錄、`l` 連結 |
| `rw-` | owner（oracle）可讀寫 |
| `r-----` | group 可讀、others 無權限 |
| `oracle oinstall` | 擁有者與群組 |
| `1.1G` | 檔案大小 |
| 日期 | 最後修改時間。運作中的 datafile 時間不一定每秒更新，不能據此判斷資料庫是否停擺 |

6-1 的 `id` 顯示 `dba` 群組，表示這個帳號可以使用 `/ as sysdba`。6-7 若 `Use%` 超過告警門檻（常見設 80～85%），就要找出是哪個目錄在成長。

## 9. 實務應用

- **安裝前檢查**：確認 `/u01`、`/u02` 是獨立掛載點，擁有者為 `oracle:oinstall`。
- **資料庫起不來並出現 ORA-27041 或 Permission denied**：常見原因是有人用 root 複製或還原檔案，擁有者變成 root。
- **磁碟告警**：`df -h` 找出滿的掛載點，再用 `du -sh *` 一層層往下找。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| 權限有問題就 `chmod 777` | 等於讓主機上所有人都能改資料檔，應找出正確的 owner 與 mode |
| `df` 與 `du` 應該一樣 | 檔案被刪除但仍有程序開啟時，空間不會釋放，`df` 會比 `du` 大。可用 `lsof +L1` 查出 |
| 刪掉 `.dbf` 就等於刪掉 tablespace | 資料庫仍記得它，會造成資料遺失與錯誤。應使用 SQL 管理 |
| Linux 副檔名決定檔案類型 | Linux 不靠副檔名，`.dbf` 只是慣例 |
| 大小寫無所謂 | Linux 路徑**區分大小寫**，`ORCL` 和 `orcl` 是兩個目錄 |

## 11. 風險與注意事項

- `rm` 沒有資源回收筒。執行 `rm -rf` 前，先用同樣的路徑執行 `ls`，並避免使用未確認內容的變數，例如 `rm -rf $DIR/*` 在 `DIR` 為空時會變成 `rm -rf /*`。
- `chown -R`、`chmod -R` 若用在 `$ORACLE_HOME`，會破壞部分執行檔的 setuid 權限，導致無法連線，修復很麻煩。
- 平常使用 `oracle` 帳號操作，只在必要步驟切換 `root`。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「先 `cd` 到 Oracle Home 底下的 `dbs`」 | 進入 `$ORACLE_HOME/dbs`，參數檔與密碼檔的預設位置 |
| 「這個檔案的 owner 不對」 | 擁有者不是 `oracle`，用 `chown` 修正 |
| 「用 root 跑 `root.sh`」 | 安裝的最後步驟，需要 root 權限設定系統檔 |
| 「看一下 mount point 還有多少空間」 | 執行 `df -h` |

## 13. 重點摘要

- Linux 是單一目錄樹，磁碟透過 mount point 接上來。
- 權限分 owner、group、others 三組，每組 rwx。
- `oracle` 擁有資料庫檔案；屬於 `dba` 群組就能以 SYSDBA 登入。
- 刪除與遞迴變更是高風險操作，先 `ls` 再動手。

## 14. 實作練習

1. 建立 `/tmp/lab/perm/test.sh`，設定成 owner 可讀寫執行、group 可讀執行、others 無權限，並用 `stat` 驗證。
2. 找出 `$ORACLE_BASE` 下大於 50MB 的檔案。
3. 只用一行指令，從任意位置列出 `$ORACLE_HOME/dbs` 的內容。

<details><summary>參考答案</summary>

1. `mkdir -p /tmp/lab/perm && touch /tmp/lab/perm/test.sh && chmod 750 /tmp/lab/perm/test.sh && stat -c '%a' /tmp/lab/perm/test.sh`
2. `find $ORACLE_BASE -type f -size +50M -exec ls -lh {} \; 2>/dev/null`
3. `ls -l $ORACLE_HOME/dbs`，環境變數展開後是絕對路徑，所以在哪裡執行都可以。

</details>

## 15. 自我測驗

1. （觀念）檔案權限是 `-rw-r-----`，owner 為 `oracle`、group 為 `oinstall`。不屬於 `oinstall` 的使用者能讀取嗎？
2. （觀念）目錄權限的 `x` 代表什麼？
3. （情境）同事用 root 把備份的 datafile 複製回原位後，資料庫回報無法開啟檔案。你先檢查什麼？
4. （情境）`df` 顯示 95%，但 `du` 加總只有 60%，可能原因是什麼？

<details><summary>答案與解析</summary>

1. 不能，others 沒有任何權限。
2. 可以進入或穿越該目錄，不是「執行」。
3. 用 `ls -l` 檢查 owner 與 mode。root 複製出來的檔案預設擁有者是 root，`oracle` 程序無法寫入，要 `chown` 改回來。
4. 有檔案已被刪除但仍被程序開啟，例如直接 `rm` 使用中的 log。用 `lsof +L1` 找出該程序，重啟程序或正確地截斷檔案後才會釋放空間。另外也要考慮掛載點底下遮住的檔案。

</details>

## 16. 延伸閱讀

- [Database Installation Guide for Linux (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/ladbi/index.html)：安裝前的群組、使用者與目錄需求
- [Database Installation Guide for Linux (19c)](https://docs.oracle.com/en/database/oracle/oracle-database/19/ladbi/index.html)
- [Oracle Linux 9 文件](https://docs.oracle.com/en/operating-systems/oracle-linux/9/)

---

[回首頁](../README.md) ｜ 下一章：[Shell、環境變數與 vi](02-Shell-and-Oracle-Environment.md)

# Shell、環境變數與 vi

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P0** | 75 分鐘 | 2、3 | 需要 |

**先備章節**：[Linux 檔案系統、使用者與權限](01-Filesystem-and-Permissions.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 說明 shell、環境變數、profile 與 session 的關係。
- 解釋 `ORACLE_BASE`、`ORACLE_HOME`、`ORACLE_SID`、`PATH`、`TNS_ADMIN` 各自影響什麼。
- 看懂 pipe、redirect 與 here document，能讀懂老師示範的一行指令。
- 用 `vi` 完成最基本的編輯、存檔與放棄。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| Shell | 殼層 | 接收你輸入的指令並交給核心的程式，Linux 預設多為 Bash |
| Environment variable | 環境變數 | 程式啟動時會繼承的設定值 |
| Profile | 設定檔 | 登入時自動執行的腳本，如 `~/.bash_profile`。**與 Oracle 的 Profile（密碼與資源限制）完全不同** |
| Session | 工作階段 | 一次登入。每個 shell session 有自己的環境變數 |
| `ORACLE_BASE` | Oracle 基底目錄 | Oracle 相關檔案的上層目錄，`diag` 預設在這裡 |
| `ORACLE_HOME` | Oracle 軟體目錄 | 某一套 Oracle 軟體的安裝位置 |
| `ORACLE_SID` | 系統識別碼 | 本機要連到哪一個 instance（SID：System Identifier） |
| `PATH` | 執行檔搜尋路徑 | shell 依序在這些目錄尋找指令 |
| `TNS_ADMIN` | 網路設定檔目錄 | 指定 `tnsnames.ora`、`sqlnet.ora` 的位置 |
| stdin / stdout / stderr | 標準輸入／輸出／錯誤 | 編號 0、1、2 的三條資料流 |
| Pipe `\|` | 管線 | 把前一個指令的輸出交給下一個指令 |
| Redirect `>` `>>` | 重新導向 | 把輸出寫到檔案，覆寫或附加 |

## 3. 基本觀念

同一台主機可以安裝多套 Oracle 軟體（19c、26ai），並執行多個 instance。當你輸入 `sqlplus / as sysdba` 時，系統需要知道：

1. `sqlplus` 這支程式在哪？由 `PATH` 決定。
2. 它屬於哪一套軟體？由 `ORACLE_HOME` 決定。
3. 要連到哪個 instance？由 `ORACLE_SID` 決定。

在 Windows 版 SQL Server，你用「伺服器名稱\執行個體名稱」指定目標；Oracle 本機連線沒有指定位址的欄位，靠的就是這組環境變數。**設錯不一定報錯，可能會連到錯誤的資料庫**，這是最危險的情況。

## 4. 運作原理

### ORACLE_SID 如何對應到 instance

Instance 啟動時，Oracle 用 `ORACLE_HOME` 與 `ORACLE_SID` 算出一組識別 key，建立共享記憶體。本機用戶端以相同的 `ORACLE_HOME` 與 `ORACLE_SID` 算出同樣的 key，就能接上 SGA。所以：

- 兩個值都必須與啟動時一致，`ORACLE_HOME` 尾端多一個 `/` 也可能造成連不上。
- `ORACLE_SID` 區分大小寫。
- 找不到對應的 instance 時，SQL*Plus 顯示 `Connected to an idle instance`，並不是「資料庫壞掉」。

### 設定檔何時執行

| 檔案 | 何時執行 |
|---|---|
| `/etc/profile`、`~/.bash_profile` | login shell，例如 SSH 登入、`su - oracle` |
| `~/.bashrc` | 互動式 non-login shell |
| 都不執行 | cron 排程。所以排程腳本必須自己設定環境變數 |

`su oracle` 與 `su - oracle` 差一個減號：前者保留原使用者的部分環境，後者重新載入 `oracle` 的完整環境。DBA 要用 `su - oracle`。

### 子程序只繼承 export 過的變數

`ORACLE_SID=FREE` 只存在目前 shell；加上 `export` 後，`sqlplus` 這類子程序才看得到。

## 5. 流程圖

```mermaid
flowchart LR
    A["su - oracle<br/>登入"] --> B["執行 ~/.bash_profile"]
    B --> C["export ORACLE_HOME<br/>ORACLE_SID、PATH"]
    C --> D["輸入 sqlplus / as sysdba"]
    D --> E{"PATH 找得到<br/>sqlplus？"}
    E -- 否 --> F["command not found"]
    E -- 是 --> G{"該 HOME＋SID<br/>有執行中的 instance？"}
    G -- 有 --> H["連線成功"]
    G -- 沒有 --> I["Connected to an idle instance"]
```

## 6. 實際操作

### 6-1 查看 Oracle 環境變數

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
env | grep -E '^(ORACLE_(BASE|HOME|SID)|TNS_ADMIN|PATH)=' | sort
which sqlplus
cat /etc/oratab | grep -v '^#'
```

執行結果（實測）：

```text
ORACLE_BASE=/opt/oracle
ORACLE_HOME=/opt/oracle/product/26ai/dbhomeFree
ORACLE_SID=FREE
PATH=/opt/oracle/product/26ai/dbhomeFree/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
/opt/oracle/product/26ai/dbhomeFree/bin/sqlplus
FREE:/opt/oracle/product/26ai/dbhomeFree:N
```

### 6-2 export 的差別

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
MYVAR=hello
bash -c 'echo "沒有 export：[$MYVAR]"'
export MYVAR
bash -c 'echo "有 export：[$MYVAR]"'
```

執行結果（實測）：

```text
沒有 export：[]
有 export：[hello]
```

### 6-3 SID 設錯會發生什麼事

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
ORACLE_SID=WRONG sqlplus -s / as sysdba <<'EOF'
SELECT instance_name FROM v$instance;
EOF
```

執行結果（實測）：

```text
SELECT instance_name FROM v$instance
*
ERROR at line 1:
ORA-01034: The Oracle instance is not available for use. Start the instance.
Process ID: 0
Session ID: 0 Serial number: 0
Help: https://docs.oracle.com/error-help/db/ora-01034/
```

### 6-4 典型的 oracle 使用者 profile

> **[環境異動]** 未在實驗環境執行，請依你的環境調整

```bash
# ~/.bash_profile（19c 範例，路徑請依實際環境調整）
export ORACLE_BASE=/u01/app/oracle
export ORACLE_HOME=$ORACLE_BASE/product/19.0.0/dbhome_1
export ORACLE_SID=ORCL
export PATH=$ORACLE_HOME/bin:$ORACLE_HOME/OPatch:$PATH
export LD_LIBRARY_PATH=$ORACLE_HOME/lib
export NLS_LANG=AMERICAN_AMERICA.AL32UTF8
```

### 6-5 Pipe 與 redirect

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
ps -ef | grep '_FREE$' | wc -l
ps -ef | grep '_FREE$' | awk '{print $NF}' | sort | head -5
```

執行結果（實測）：

```text
65
db_aqpc_FREE
db_arc0_FREE
db_arc1_FREE
db_arc2_FREE
db_arc3_FREE
```

> **[環境異動]** 執行身分：`OS 使用者 oracle`

```bash
mkdir -p /tmp/lab
echo "第一行" >  /tmp/lab/out.txt
echo "第二行" >> /tmp/lab/out.txt
ls /no_such_dir >> /tmp/lab/out.txt 2>&1
cat /tmp/lab/out.txt
```

執行結果（實測）：

```text
第一行
第二行
ls: cannot access '/no_such_dir': No such file or directory
```

### 6-6 用 here document 執行 SQL

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
sqlplus -s / as sysdba <<'EOF'
SET PAGESIZE 0 FEEDBACK OFF
SELECT instance_name || ' is ' || status FROM v$instance;
EOF
```

執行結果（實測）：

```text
FREE is OPEN
```

### 6-7 vi 生存指令

| 按鍵 | 作用 | 按鍵 | 作用 |
|---|---|---|---|
| `i` | 進入插入模式 | `Esc` | 回到命令模式 |
| `:w` | 存檔 | `:q!` | 不存檔離開 |
| `:wq` | 存檔離開 | `u` | 復原 |
| `dd` | 刪除一行 | `yy`、`p` | 複製一行、貼上 |
| `/文字` | 向下搜尋 | `n` | 下一個符合處 |
| `gg`、`G` | 檔首、檔尾 | `:set nu` | 顯示行號 |

迷路時的標準動作：按 `Esc`，輸入 `:q!`，按 Enter。

## 7. 指令解析

| 語法 | 說明 |
|---|---|
| `export VAR=值` | 設定並讓子程序繼承。等號兩側**不能有空白** |
| `$VAR`、`${VAR}` | 取值。後面緊接文字時用大括號，如 `${ORACLE_SID}_bak` |
| `>` / `>>` | 覆寫 / 附加。`>` 會直接清空既有檔案 |
| `2>&1` | 把 stderr 併入 stdout |
| `<<'EOF'` | Here document。**單引號很重要**：不加時 shell 會把 `v$instance` 的 `$instance` 當成變數，結果變成查 `v` |
| `grep '_FREE$'` | `$` 代表行尾，只留下以 `_FREE` 結尾的背景程序，也不會搜尋到 grep 自己。26ai 的背景程序前綴是 `db_`，19c 是 `ora_`，所以這裡用 SID 過濾 |
| `awk '{print $NF}'` | 印出每行最後一欄 |
| `. oraenv` | Oracle 提供的腳本，依 `/etc/oratab` 切換環境。前面的 `.` 表示在目前 shell 執行，否則變數不會留下 |

## 8. 執行結果判讀

- **6-1**：`PATH` 最前面應該是目標 `ORACLE_HOME/bin`。`/etc/oratab` 每行格式為 `SID:ORACLE_HOME:Y|N`，最後一欄表示 `dbstart` 是否自動啟動它。
- **6-3**：得到 ORA-01034，表示 `WRONG` 這個 SID 沒有執行中的 instance。看到這個錯誤，**先檢查 `echo $ORACLE_SID`，再懷疑資料庫沒開**。
- **6-5 第二段**：錯誤訊息也被寫進檔案，因為 `2>&1` 合併了 stderr。這是排程腳本保留錯誤紀錄的標準寫法。

## 9. 實務應用

- 多 instance 主機切換目標，操作前固定執行 `echo $ORACLE_SID; echo $ORACLE_HOME`。
- cron 備份腳本手動可跑、排程失敗，幾乎都是缺少環境變數。
- 升級後 `sqlplus` 版本不對，用 `which sqlplus` 檢查 `PATH` 順序。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| `ORACLE_SID` 可用來連遠端資料庫 | 它只對本機連線有用，遠端要用 [service name](../07-Network/01-Oracle-Net-and-Listener.md) |
| 修改 `.bash_profile` 立即生效 | 要重新登入，或執行 `. ~/.bash_profile` |
| `ORACLE_SID` 可以填 PDB 名稱 | SID 對應整個 instance，PDB 要用 service name 或切換 container |
| 執行腳本後變數沒變是系統問題 | 直接執行腳本是在子 shell，要用 `source` 或 `.` |

## 11. 風險與注意事項

- 在正式主機執行 `SHUTDOWN` 或 `DROP` 前，**必須**在 SQL 內確認：`SELECT name, host_name FROM v$database, v$instance;`。不要只相信提示字元。
- 不要把密碼寫在指令列，如 `sqlplus user/password`。其他使用者執行 `ps -ef` 可能看得到，也會留在 shell history。
- `>` 會覆寫檔案。導向到設定檔前先備份。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「先 source 一下環境」 | 執行 `. oraenv` 或 `source ~/.bash_profile` |
| 「你的 SID 沒 set」 | 沒有設定 `ORACLE_SID` |
| 「connected to an idle instance」 | 連上了，但 instance 還沒啟動，可以執行 `STARTUP` |
| 「pipe 給 grep」 | 用 `\|` 把輸出交給 `grep` 過濾 |

## 13. 重點摘要

- `PATH` 找程式，`ORACLE_HOME` 決定軟體，`ORACLE_SID` 決定本機 instance。
- 只有 `export` 的變數會傳給子程序。
- cron 不載入 profile。
- Here document 裡查 `V$` view，結束標記要加單引號。

## 14. 實作練習

1. 寫一個腳本 `/tmp/lab/dbname.sh`，自行設定環境變數並輸出資料庫名稱與開啟模式。
2. 把 `lsnrctl status` 的正常與錯誤輸出一起存到 `/tmp/lab/lsnr.log`。
3. 用 `vi` 建立檔案、輸入三行、刪除第二行後存檔。

<details><summary>參考答案</summary>

1. 注意 `v$database` 不能被 shell 展開：

```text
#!/bin/bash
export ORACLE_HOME=/opt/oracle/product/26ai/dbhomeFree
export ORACLE_SID=FREE
export PATH=$ORACLE_HOME/bin:$PATH
sqlplus -s / as sysdba <<'EOF'
SELECT name, open_mode FROM v$database;
EOF
```

2. `lsnrctl status > /tmp/lab/lsnr.log 2>&1`。順序不可顛倒成 `2>&1 > 檔案`，否則 stderr 仍會輸出到畫面。
3. `vi 檔名` → `i` 輸入 → `Esc` → 游標移到第二行按 `dd` → `:wq`。

</details>

## 15. 自我測驗

1. （觀念）`ORACLE_HOME` 與 `ORACLE_BASE` 有何不同？
2. （觀念）為什麼 `<<EOF` 與 `<<'EOF'` 查 `v$session` 的結果不同？
3. （情境）手動執行備份腳本正常，cron 執行卻出現 `rman: command not found`，怎麼修正？
4. （情境）`sqlplus / as sysdba` 顯示 idle instance，但 `ps -ef | grep pmon` 看得到 `ora_pmon_ORCL`，原因可能是什麼？

<details><summary>答案與解析</summary>

1. `ORACLE_BASE` 是上層目錄，可包含多個 `ORACLE_HOME` 與 `diag`；`ORACLE_HOME` 是一套特定版本的軟體。
2. 不加引號時 shell 先做變數展開，`$session` 是空的，SQL 變成查 `v`，得到 ORA-00942。
3. cron 不載入 profile。在腳本開頭明確設定 `ORACLE_HOME`、`ORACLE_SID`、`PATH`。
4. 目前 shell 的 `ORACLE_SID` 或 `ORACLE_HOME` 與執行中的 instance 不一致，例如大小寫錯誤，或 HOME 尾端多了斜線。

</details>

## 16. 延伸閱讀

- [Database Administrator's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/admin/index.html)：Getting Started 章節的環境變數說明
- [SQL*Plus User's Guide and Reference (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/sqpug/index.html)
- [GNU Bash 手冊](https://www.gnu.org/software/bash/manual/)

---

上一章：[Linux 檔案系統、使用者與權限](01-Filesystem-and-Permissions.md) ｜ [回首頁](../README.md) ｜ 下一章：[程序、資源、網路與 Log 排查](03-Process-Resource-Network-Logs.md)

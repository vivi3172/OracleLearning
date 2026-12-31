# Linux 指令速查表（Oracle DBA）

標示：`R` 唯讀查詢｜`W` 環境異動｜`X` 高風險操作｜`D` 依情境判斷。完整說明見 [01-Linux](../01-Linux/01-Filesystem-and-Permissions.md)。

## 檔案與目錄

| 指令 | 用途 | 類 |
|---|---|---|
| `pwd`、`ls -lh`、`ls -ltr` | 目前位置、清單、依時間排序（最新在最下） | R |
| `cd -` | 回到上一個目錄 | R |
| `cp -p 檔 檔.bak` | 複製並保留權限與時間，改設定檔前必做 | W |
| `mv` | 搬移或改名。**不可搬移使用中的 datafile** | D |
| `rm 檔`、`rm -r 目錄` | 刪除，**沒有資源回收筒** | X |
| `find /u01 -name "*.trc" -mtime +30` | 找 30 天前的 trace | R |
| `find / -xdev -size +1G 2>/dev/null` | 找大檔案 | R |
| `chmod 640 檔`、`chown oracle:oinstall 檔` | 權限、擁有者。對 Oracle Home 遞迴執行屬 X | D |

## 看內容與搜尋

| 指令 | 用途 | 類 |
|---|---|---|
| `less 檔` | 分頁閱讀，`/字串` 搜尋、`G` 到結尾、`q` 離開 | R |
| `tail -f alert_SID.log` | 持續追蹤 log | R |
| `grep -n "ORA-" 檔` | 搜尋並顯示行號 | R |
| `grep -C3 "ORA-00600" 檔` | 含前後 3 行 | R |
| `指令 \| sort \| uniq -c \| sort -rn` | 統計出現次數 | R |
| `指令 > 檔 2>&1` | 標準輸出與錯誤都寫入檔案，**覆蓋原檔** | W |
| `指令 >> 檔` | 附加 | W |

## 使用者與環境

| 指令 | 用途 | 類 |
|---|---|---|
| `id`、`whoami` | 我是誰、屬於哪些群組 | R |
| `su - oracle` | 切換並載入對方環境，**不要漏掉 `-`** | D |
| `env \| grep ORA` | Oracle 環境變數 | R |
| `. oraenv` | 依 `/etc/oratab` 設定環境 | D |
| `cat /etc/oratab` | 主機上的資料庫清單 | R |
| `source ~/.bash_profile` | 重新載入設定 | D |

## 程序與資源

| 指令 | 用途 | 類 |
|---|---|---|
| `ps -ef \| grep '[_]pmon_'` | 有哪些 instance 正在執行（19c 為 `ora_pmon_`，26ai 實測為 `db_pmon_`） | R |
| `ps -ef \| grep '[t]nslsnr'` | Listener 是否執行 | R |
| `top` | 即時負載；按 `M` 依記憶體、`P` 依 CPU 排序 | R |
| `free -h` | 記憶體，看 `available` | R |
| `vmstat 2 5` | CPU 與 swap 趨勢，`si`、`so` 持續大於 0 表示記憶體不足 | R |
| `iostat -x 2 3` | 磁碟延遲 | R |
| `df -h`、`df -i` | 磁碟空間、inode | R |
| `du -sh * \| sort -h` | 目錄大小 | R |
| `kill 程序` | 要求程序結束。**不可對 Oracle 背景程序使用** | X |

## 網路與服務

| 指令 | 用途 | 類 |
|---|---|---|
| `ip addr`、`hostname -f` | IP 與主機名稱 | R |
| `ss -lntp \| grep 1521` | 誰在聽 1521 | R |
| `ping 主機` | 基本連通，可能被防火牆擋 | R |
| `nc -zv 主機 1521` | 測試 port | R |
| `systemctl status 服務` | 服務狀態 | R |
| `journalctl -u 服務 --since "1 hour ago"` | 服務 log | R |

## vi 最小生存指令

| 按鍵 | 用途 |
|---|---|
| `i` | 進入輸入模式 |
| `Esc` | 回到命令模式 |
| `:wq` / `:q!` | 存檔離開／放棄修改離開 |
| `/字串`、`n` | 搜尋、下一個 |
| `dd`、`yy`、`p`、`u` | 刪除行、複製行、貼上、復原 |

## 常用組合

```bash
# 唯讀查詢：最近 200 行 alert log 中的錯誤
tail -200 $ORACLE_BASE/diag/rdbms/*/*/trace/alert_*.log | grep "ORA-"
```

```bash
# 唯讀查詢：檔案系統使用率超過 85%
df -hP | awk 'NR==1 || $5+0 > 85'
```

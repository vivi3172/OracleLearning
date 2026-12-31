# Lab 04：連線故障排除演練

**目標**：看到錯誤代碼，一分鐘內說出卡在哪一層。
**時間**：45 分鐘｜**層級**：P0｜**先備**：[命名方法與排錯](../07-Network/02-Naming-SharedServer-Troubleshooting.md)

## 玩法

依序製造故障，**先記錄錯誤與推論，再看答案**。最好請同事幫你設定，你來診斷。

| 關卡 | 製造方法（高風險操作，限練習環境） | 你的推論 |
|---|---|---|
| 1 | `lsnrctl stop` | |
| 2 | `ALTER PLUGGABLE DATABASE freepdb1 CLOSE IMMEDIATE;` | |
| 3 | 別名中的 service name 拼錯 | |
| 4 | 帳號連到 `FREE`（root）而不是 `FREEPDB1` | |
| 5 | `ALTER USER lab ACCOUNT LOCK;` | |

## 實測結果

> **[高風險操作]** 執行身分：`OS 使用者 oracle`

```bash
try() { echo "== $1"; sqlplus -s -L "$2" </dev/null 2>&1 | grep -m1 ORA- || echo "連線成功"; }
sql() { echo "$1" | sqlplus -s / as sysdba >/dev/null; }
OK='lab/Lab_Only_1234@//localhost/FREEPDB1'
lsnrctl stop >/dev/null;  try "1 listener 停止" $OK;  lsnrctl start >/dev/null; sql "ALTER SYSTEM REGISTER;"; sleep 2
sql "ALTER PLUGGABLE DATABASE freepdb1 CLOSE IMMEDIATE;"; try "2 PDB 關閉" $OK; sql "ALTER PLUGGABLE DATABASE freepdb1 OPEN;"
try "3 service 拼錯" 'lab/Lab_Only_1234@//localhost/FREEPDB'
try "4 連到 root" 'lab/Lab_Only_1234@//localhost/FREE'
printf 'ALTER SESSION SET CONTAINER=FREEPDB1;\nALTER USER lab ACCOUNT LOCK;\n' | sqlplus -s / as sysdba >/dev/null
try "5 帳號鎖定" $OK
printf 'ALTER SESSION SET CONTAINER=FREEPDB1;\nALTER USER lab ACCOUNT UNLOCK;\n' | sqlplus -s / as sysdba >/dev/null
try "全部復原" $OK
```

執行結果（實測）：

```text
== 1 listener 停止
ORA-12541: Cannot connect. No listener at host 127.0.0.1 port 1521.
== 2 PDB 關閉
ORA-01109: database not open
== 3 service 拼錯
ORA-12514: Cannot connect to database. Service FREEPDB is not registered with
== 4 連到 root
ORA-01017: invalid credential or not authorized; logon denied
== 5 帳號鎖定
ORA-28000: The account is locked; login denied.
== 全部復原
連線成功
```

<details><summary>解析</summary>

| 關卡 | 層次 | 判斷依據 |
|---|---|---|
| 1 | Listener | 沒有程式在該 port 等待 |
| 2 | PDB 狀態 | 依版本與時間點，可能得到 ORA-12514（service 已移除）、ORA-01109 或 ORA-01033 |
| 3 | Service 比對 | Listener 有回應，但不認得名稱 |
| 4 | 驗證 | Local user 不存在於 root，錯誤仍是帳號密碼錯誤，**刻意不透露帳號是否存在** |
| 5 | 帳號狀態 | 明確指出鎖定 |

</details>

## 驗收

- [ ] 說出每種錯誤的第一個檢查指令。
- [ ] 把其中一關寫成[異常案例](../Templates/Incident-Case-Template.md)。

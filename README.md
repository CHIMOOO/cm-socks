# cm-socks

在新服务器上用一条指令装好 [GOST 3](https://github.com/go-gost/gost) SOCKS5 代理（服务器的公网 IPv4 一条，每个公网 IPv6 各一条），以及可选的 **VLESS + REALITY + Vision 加密入口**（[Xray](https://github.com/XTLS/Xray-core)）。装好之后输入 `cm` 进入管理面板。

## 一键安装

用 root 执行：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/CHIMOOO/cm-socks/main/install.sh)
```

先选部署方式（直接回车就是 1）：

```text
请选择部署方式：
  1) 全部：SOCKS5 代理 + VLESS 加密入口
  2) 只装 SOCKS5
  3) 只装 VLESS：SOCKS5 只在本机监听，外部只能经 VLESS 连接
```

然后安装脚本会依次：

1. 安装依赖（curl、python3、iproute2）
2. 下载最新版 GOST 3 到 `/usr/local/bin/gost`
3. 询问代理的分配方式（直接回车就是默认值）
4. 生成配置，注册并启动 `gost` 系统服务
5. 逐条通过代理访问外网，核对出口 IP，只打印验证通过的 `socks5://账号:密码@地址:端口`
6. 选了 1 或 3 时：下载 Xray，检查伪装站，启动 `cm-xray` 服务，打印每条代理的 `vless://` 链接

支持 Debian、Ubuntu、CentOS、Rocky、AlmaLinux 等使用 systemd 的发行版，CPU 架构支持 amd64、arm64、armv7、386。VLESS 需要 systemd 236 或更新（Debian 10+、Ubuntu 18.04+、CentOS / Rocky / Alma 8+），CentOS 7 只能装 SOCKS5。

## 管理面板

```text
========================================
   cm-socks  ·  GOST SOCKS5 + VLESS 管理面板
========================================
   GOST：v3.3.0    服务：运行中    代理：3 条
   SOCKS5：对外    VLESS：运行中（端口 443）
----------------------------------------
   1) 安装 / 更新 GOST
   2) 创建 / 重建 SOCKS5 代理
   3) 查看代理列表
   4) 修改统一账号 / 端口
   5) 服务状态
   6) 重启服务
   7) 停止服务
   8) 查看日志
   9) 更新 cm 面板
  10) 卸载
  11) VLESS 加密入口
  12) 一键部署（全部 / 只装 SOCKS5 / 只装 VLESS）
   0) 退出
```

每一项也能直接当子命令用：`cm deploy`、`cm install`、`cm create`、`cm list`、`cm account`、`cm status`、`cm restart`、`cm stop`、`cm log`、`cm update`、`cm uninstall`、`cm vless …`。运行 `cm help` 可以看到全部用法。

## 分配方式

| 代理 | 选项 | 说明 |
| --- | --- | --- |
| IPv4 | 统一（默认） | 使用统一账号和统一端口 |
| | 随机 | 随机端口和随机账号密码 |
| | 沿用 | 已有代理时，保留原来的端口和账号密码 |
| IPv6 | 顺序（默认） | 从 IPv6 起始端口开始递增，账号密码与统一账号相同 |
| | 随机 | 每个 IPv6 使用随机端口和随机账号密码 |
| IPv6 连接地址 | IPv6（默认） | 用每条代理自己的 IPv6 连接，进出同一个 IPv6，客户端需要有 IPv6 网络 |
| | IPv4 | 统一用服务器公网 IPv4 连接，出口仍是各自的 IPv6 |

仓库里不包含任何账号、密码或端口。统一账号会在第一次创建时随机生成（账号、20 位密码、20000–60000 之间的端口），只保存在服务器本机的 `/etc/gost-auto/cm.conf`，之后可以用 `cm account` 修改。如果服务器上已经有旧版脚本生成的配置，会直接沿用原来的 IPv4 端口和账号。

## VLESS 加密入口

明文 SOCKS5 跨境容易被识别、封 IP，账号密码和访问的域名也是明文。VLESS 入口把客户端到服务器这一段换成加密的：

```text
客户端 --VLESS + REALITY + Vision--> 服务器 :443（Xray）--本机 SOCKS5--> GOST 代理 --> 出口 IP
```

- **每个出口 IP 一个 VLESS 用户（UUID）**，Xray 按用户把流量交给那条 SOCKS5 代理，出口 IP 和原来一样。所有代理共用一个入口端口（默认 443），用 UUID 区分。
- 链接示例：`vless://UUID@服务器IP:443?encryption=none&flow=xtls-rprx-vision&security=reality&sni=www.logitech.com&fp=chrome&pbk=公钥&sid=shortId&type=tcp#IPv4-出口IP`，v2rayN、Clash Verge（Mihomo）等能直接导入。
- 伪装站默认 `www.logitech.com`，部署时从服务器检查它支持 TLS 1.3 和 HTTP/2。别用 apple、microsoft、cloudflare 这类被大量代理借用过的站。
- 入口端口尽量用 443；443 被网站占了，可以让 nginx 按域名分流、和网站共用 443（见下面「和网站共用 443」），或者换一个端口，比如 `VLESS_PORT=8443 cm vless setup`，但非 443 更容易被封。
- 重建代理（`cm create`、`cm account`）后 VLESS 自动跟上：出口 IP 没变的，链接不变；新出口自动配新 UUID。
- 经 VLESS 访问内网地址、服务器自己（包括解析到这些地址的域名）一律拦下；UDP 也拦下（GOST 代理只走 TCP，浏览器的 QUIC 会退回 TCP）。
- Xray 固定 v26.11.9，下载后核对 SHA256，装到 `/usr/local/bin/cm-xray`，不碰服务器上已有的 `xray`。`cm-xray` 服务用临时用户运行，配置只有 root 能读，由 systemd 从标准输入交给 Xray；不写访问日志。
- 只装 VLESS 时，SOCKS5 只监听 `127.0.0.1`，外面连不上。已有对外 SOCKS5 的服务器改成只装 VLESS，直接连 SOCKS5 的客户端会断开，面板会先确认。
- 脚本不改防火墙：自己在云安全组和防火墙放行入口端口（TCP）。
- UUID 相当于密码，泄露了用 `cm vless rotate 出口IP` 换掉，旧链接立即失效。

```bash
cm vless                      # 状态，顺带检查伪装站还通不通
cm vless setup                # 部署 / 更新，会问入口端口和伪装站
cm vless links                # 每条代理的 vless:// 链接
cm vless rotate 203.0.113.10  # 给这个出口换 UUID（也可以写 SOCKS5 端口）
cm vless off                  # 停用；密钥和 UUID 保留，再 setup 链接不变
```

`cm list` 会同时列出 SOCKS5 和 VLESS 链接（标题写到标准错误，标准输出只有链接）。

### 和网站共用 443

443 被 nginx 上的网站占着，又想让 VLESS 也走 443：让 nginx 在 443 上只看 TLS 握手里的域名（SNI）来分流，不解密。伪装站的域名转给 Xray，其他照旧给网站；Xray 改在本机地址监听，链接里仍写 443。

```text
客户端 --> :443（nginx stream，按 SNI 分流）
             ├─ www.logitech.com --> 127.0.0.1:10443（Xray）
             └─ 其他域名         --> [::1]:443（网站）
```

```bash
VLESS_PORT=443 VLESS_LISTEN=127.0.0.1:10443 cm vless setup
```

- Xray 只在 `VLESS_LISTEN` 上监听（只能是 `127.0.0.1` 或 `::1` 上的端口），而且只收带 PROXY protocol 的连接，所以 nginx 要开 `proxy_protocol on`。
- 这时不检查入口端口有没有被占用（它是 nginx 的），检查的是 `VLESS_LISTEN` 的端口。
- 网站也会收到 PROXY protocol，要用 `real_ip_header proxy_protocol` 还原客户端 IP，不然日志、按 IP 放行的规则看到的都是本机地址。
- 用 cm 换了伪装站，nginx 里的域名要一起改。
- `VLESS_LISTEN=off cm vless setup` 恢复成 Xray 直接监听入口端口。

nginx 配置示例（需要 `stream` 和 `ssl_preread` 模块，`stream {}` 写在 `http {}` 外面）：

```nginx
stream {
    map $ssl_preread_server_name $vless_or_web {
        www.logitech.com  127.0.0.1:10443;   # 伪装站 -> Xray
        default           [::1]:443;         # 其他 -> 网站
    }
    server {
        listen 443;
        ssl_preread on;
        proxy_pass $vless_or_web;
        proxy_protocol on;
    }
}

# 网站的 server {} 里，把 listen 443 ssl; 改成：
#     listen [::1]:443 ssl proxy_protocol;
#     set_real_ip_from ::1;
#     real_ip_header proxy_protocol;
```

网站改到 `[::1]:443` 而不是换个端口：端口还是 443，按端口判断的跳转规则（比如宝塔的「强制 HTTPS」）不用改。stream 的 `listen 443` 和网站原来的监听是同一个地址，`nginx -s reload` 时直接沿用，已有连接不会断。用宝塔的话，在面板里改这个站点的设置可能把 `listen 443 ssl` 写回去，改完检查一下。

## 免交互安装

在一键安装指令前加环境变量，就不会再询问。

用自己的账号密码（只写在你执行的命令里，不会上传到仓库）：

```bash
CM_USER=myname CM_PASS=mypassword CM_PORT=30000 bash <(curl -fsSL https://raw.githubusercontent.com/CHIMOOO/cm-socks/main/install.sh)
```

全部随机，只装 VLESS，入口用 8443：

```bash
DEPLOY=vless V4_MODE=rand V6_MODE=rand VLESS_PORT=8443 bash <(curl -fsSL https://raw.githubusercontent.com/CHIMOOO/cm-socks/main/install.sh)
```

| 变量 | 取值 | 作用 |
| --- | --- | --- |
| `DEPLOY` | `all` / `socks5` / `vless` | 部署方式：全部 / 只装 SOCKS5 / 只装 VLESS（没有终端时默认 `all`） |
| `V4_MODE` | `keep` / `fixed` / `rand` | IPv4：沿用 / 统一 / 随机 |
| `V6_MODE` | `seq` / `rand` | IPv6：顺序 / 随机 |
| `ENTRY` | `v6` / `v4` | IPv6 代理的连接地址 |
| `CM_USER` `CM_PASS` | 字符串 | 统一账号和密码 |
| `CM_PORT` `CM_V6_PORT` | 端口号 | IPv4 端口、IPv6 起始端口（不填就用 IPv4 端口 +20） |
| `GOST_VERSION` | 如 `v3.3.0` | 安装指定版本的 GOST，不填就装最新版 |
| `VLESS_PORT` | 端口号 | VLESS 入口端口，默认 443 |
| `VLESS_SNI` | 域名 | 伪装站，默认 `www.logitech.com` |
| `VLESS_LISTEN` | 如 `127.0.0.1:10443`，或 `off` | Xray 改在本机地址监听，入口端口留给按域名分流的 nginx（见「和网站共用 443」）；`off` 恢复直接监听 |

这些变量同样适用于 `cm deploy`、`cm create`、`cm vless setup`，例如 `V4_MODE=rand cm create`。

## 文件位置

| 路径 | 内容 |
| --- | --- |
| `/usr/local/bin/cm` | 管理面板 |
| `/usr/local/bin/gost` | GOST 程序 |
| `/usr/local/bin/cm-xray` | Xray 程序（只在部署了 VLESS 时有） |
| `/etc/gost-auto/config.json` | GOST 配置（上一版备份为 `config.json.bak`） |
| `/etc/gost-auto/cm.conf` | 统一账号、端口，SOCKS5 是否只在本机 |
| `/etc/gost-auto/proxies.txt` | 验证通过的 SOCKS5 代理列表 |
| `/etc/gost-auto/vless.json` | VLESS 密钥、shortId、入口端口、伪装站、本机监听地址（`VLESS_LISTEN`）、每个出口的 UUID |
| `/etc/gost-auto/xray.json` | Xray 配置（含到本机 SOCKS5 的账号） |
| `/etc/gost-auto/vless.txt` | VLESS 链接 |
| `/etc/systemd/system/gost.service` | GOST 系统服务 |
| `/etc/systemd/system/cm-xray.service` | VLESS 入口系统服务 |

## 注意

- 云服务器要在安全组或防火墙里放行代理端口和 VLESS 入口端口（TCP），否则外部连不上。本机验证通过只说明代理本身可用。
- 代理列表和 VLESS 链接里有明文密码和 UUID，`/etc/gost-auto` 下的文件权限都是 600，只有 root 能读。

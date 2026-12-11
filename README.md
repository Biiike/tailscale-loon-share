# Tailscale + Loon (iPhone 访问 Windows 桌面文件)

本项目包含 Windows 电脑端一键配置脚本，以及适用于 iOS **Loon (3.5.4+)** 的 Tailscale 节点订阅与分流配置。

## 说明：Loon 插件与节点订阅的区别

根据 Loon 官方规范，`.plugin` 插件**不支持**直接定义 `[Proxy]` 节点，且插件内的 `[Rule]` 策略仅允许填写 `DIRECT`、`REJECT` 或 `PROXY`。因此推荐按以下两步接入：

1. **导入 Tailscale 节点**（二选一）：
   - **方式 A（远程节点订阅）**：在 Loon「节点 -> 订阅」中添加本仓库 `tailscale-node.conf` 的 Raw 链接。
     - 若本仓库为**私有仓库**，直接填 `raw.githubusercontent.com` 链接会返回 404，需要带 GitHub Token（含 `repo` 权限）访问：
       `https://<你的GitHub_Token>@raw.githubusercontent.com/Biiike/tailscale-loon-share/main/tailscale-node.conf`
       （或使用 Cloudflare Workers 反代注入 Token）。
   - **方式 B（手动添加，最省心）**：在 Loon 主配置 `[Proxy]` 中加入一行：
     ```ini
     Tailscale = tailscale, hostname=loon-iphone, accept-routes=true, accept-dns=true, magic-dns=true
     ```
2. **添加分流规则（确保 `100.64.0.0/10` 走 Tailscale 节点）**：
   - 在 Loon「配置 -> 规则」最上方添加以下规则（策略选 `Tailscale` 节点）：
     ```ini
     IP-CIDR, 100.64.0.0/10, Tailscale, no-resolve
     DOMAIN-SUFFIX, ts.net, Tailscale
     ```
   - （如果你在主配置中将 `PROXY` 策略组指向了 `Tailscale`，也可以直接订阅本仓库的 `tailscale-smb.plugin` 插件。）

## iPhone 连接电脑桌面

1. 在电脑以**管理员身份**运行 `setup-pc.ps1`，完成 Tailscale 安装、桌面 SMB 共享及防火墙放行，并登录你的 Tailscale 账号。
2. 在 Loon 开启 VPN 并点击通知完成 Tailscale 网页授权（与电脑登录同一个 Tailscale 账号）。
3. 打开 iPhone 自带 **「文件」App** -> 右上角 `...` -> **「连接服务器」**：
   - 输入 `smb://<电脑的Tailscale_IP>`（如 `smb://100.64.x.x`）
   - 选择「注册用户」，用户名填电脑系统账户名或微软账户邮箱，密码填对应的登录密码，即可看到 `Desktop` 共享目录。

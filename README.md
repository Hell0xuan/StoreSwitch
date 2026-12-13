# 光环 Halo

一键切换 App Store 地区账号的 iOS App：多个地区小号登在 App 内，点一下账号卡即切换商店地区，在 App 内搜索、下载官方 IPA 并本机安装到桌面，全程不退系统 iCloud / App Store 主账号。

- 中文名：光环；英文名：Halo（环 = 轨道 / 订阅周期 / 液态玻璃光晕）
- 内部工程名：StoreSwitch；Bundle ID：`com.storeswitch.app`
- 部署目标：iOS 26（Liquid Glass 液态玻璃界面）
- 界面：底部 Tab「商店 / 账号 / 订阅 / 下载」，黑白基调：深黑背景 + 白色液态玻璃卡/描边 + 微交互 spring 动画（按压弹性、当前账号胶囊滑动），强调色只用于状态

## 功能

- 多账号管理：邮箱 + 密码 + 双重认证验证码登录，账号会话只存本机 Keychain
- 账号卡点一下切换当前商店地区；商店页顶部也可下拉切换
- App 内搜索该区 App（图标、名称、版本、大小、价格），点「获取」：
  获取许可（免费 App）→ 下载官方 IPA → 注入 sinf → 本地 HTTPS OTA 安装到桌面
- 订阅提醒：本地记录订阅（预填 iCloud+ / 网易云 / TNT 合计 ¥51/月），续费前 3 天 09:00 本地通知，可增删改
- 付费 App 仅支持当前账号已购买的；未购买会明确报错

## 首次使用

1. 「账号」页添加地区小号（**只用小号，不要登主力 Apple ID**）
2. 「下载」页点「首次安装前：安装并信任证书」，按引导安装并完全信任本地 CA 证书（一次性）
3. 「商店」页搜索 App，点「获取」，系统弹窗点「安装」

## 技术

- 商店协议：[ApplePackage](https://github.com/Lakr233/ApplePackage)（MIT，SPM 依赖 main 分支）
- 本机安装：本地 HTTPS 服务（Vapor / SwiftNIO）+ `itms-services`，适配移植自
  [Asspp](https://github.com/Lakr233/Asspp)（MIT）的 Installer 实现与 localhost 证书
- 工程：XcodeGen（`project.yml`）；CI：GitHub Actions 未签名打包 IPA

出处与许可见 [LICENSE-NOTICES.md](LICENSE-NOTICES.md)。

## 注意

- 本地安装的 App 不会被 App Store 自动更新，更新需回本 App 重新下载新版
- 账号协议为非官方接口，可能被苹果限制；请只用小号
- 证书 `app.localhost.qaq.wiki` 有效期至 2027-10-20，过期需更新证书文件

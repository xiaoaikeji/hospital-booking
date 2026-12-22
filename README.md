<h1 align="center">
  <img src="backend/public/icon.svg" width="42" height="42" align="absmiddle" alt="">
  小艾预约挂号系统
</h1>

<p align="center">面向医院或诊所的微信预约挂号系统，支持自行部署。</p>

<p align="center">
  <img src="https://img.shields.io/badge/Ruby-3.4.12-CC342D" alt="Ruby 3.4.12">
  <img src="https://img.shields.io/badge/Rails-8.1-D30001" alt="Rails 8.1">
  <img src="https://img.shields.io/badge/PostgreSQL-18-336791" alt="PostgreSQL 18">
  <img src="https://img.shields.io/badge/uni--app-Vue_3-008566" alt="uni-app · Vue 3">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-2563EB" alt="MIT License"></a>
</p>

<p align="center">
  <a href="#小程序展示">微信小程序</a> ·
  <a href="#后台展示">管理后台</a> ·
  <a href="#预约挂号">预约挂号</a> ·
  <a href="#医生排班">医生排班</a> ·
  <a href="#项目特色">项目特色</a> ·
  <a href="#快速开始">快速开始</a> ·
  <a href="#部署与使用">部署指南</a>
</p>

患者在微信里选医生、约时段，也能替家人挂号。医院在后台安排出诊、控制每个时段的号数，前台按当天的预约名单接诊。免费号提交后即可确认，收费号支持微信支付。

## 小程序展示

### 同一套挂号服务，三种首页

<p align="center">
  <a href="backend/app/assets/images/admins/mini_program_appearances/home-a.webp"><img width="28%" src="docs/screenshots/phone/home-a.webp" alt="外观 A，医院公告、预约须知与常用入口"></a>
  <a href="backend/app/assets/images/admins/mini_program_appearances/home-b.webp"><img width="28%" src="docs/screenshots/phone/home-b.webp" alt="外观 B，门诊挂号、在线咨询与就诊提醒"></a>
  <a href="backend/app/assets/images/admins/mini_program_appearances/home-c.webp"><img width="28%" src="docs/screenshots/phone/home-c.webp" alt="外观 C，专病入口和推荐医生"></a>
</p>

<p align="center"><sub>A · 公告与须知　　B · 挂号与咨询　　C · 专病与医生</sub></p>

### 从选医生到查预约

患者可以按科室、病种或出诊日期找医生，也可以直接搜索姓名。点进医生主页，「最近可约」会列出未来 14 天内最早能约的班次或时段。

<p align="center">
  <a href="docs/screenshots/doctors.png"><img width="28%" src="docs/screenshots/phone/doctors.webp" alt="医生团队，按科室筛选或按挂号费排序"></a>
  <a href="docs/screenshots/time-slots.png"><img width="28%" src="docs/screenshots/phone/time-slots.webp" alt="分时预约，选中林医生上午 08:30 至 09:00 的时段"></a>
  <a href="docs/screenshots/account.png"><img width="28%" src="docs/screenshots/phone/account.webp" alt="我的，查看预约记录、医生团队和常用服务"></a>
</p>

<p align="center"><sub>医生团队　·　选择半小时时段　·　个人中心</sub></p>

<details>
<summary>查看收费号从选择时段到付款确认的过程</summary>

患者选择陈医生 10:00–10:30 的号，提交后进入「待支付」。微信确认收款 10 元后，小程序显示「预约成功」，患者可以在「我的」查看就诊时间和地址。

<p align="center">
  <a href="docs/screenshots/paid-slot.png"><img width="28%" src="docs/screenshots/phone/paid-slot.webp" alt="陈医生 12 月 14 日 10:00 至 10:30 有 3 个余号"></a>
  <a href="docs/screenshots/paid-pending.png"><img width="28%" src="docs/screenshots/phone/paid-pending.webp" alt="待支付 10 元，详情显示付款倒计时"></a>
  <a href="docs/screenshots/paid-confirmed.png"><img width="28%" src="docs/screenshots/phone/paid-confirmed.webp" alt="原预约付款确认，显示预约成功和实付金额"></a>
</p>

<p align="center"><sub>选择时段　·　待支付　·　收款确认后预约成功</sub></p>

</details>

## 后台展示

### 今日门诊

打开首页就能看到今天谁出诊，还有多少患者待接诊。这里也列出新增预约、微信实收和退号待审，前台可以直接打开接诊名单或待审列表。

[![后台首页，今日门诊、预约趋势、接诊名单、医生排班和退号待审核](docs/screenshots/browser/dashboard.png)](docs/screenshots/dashboard.png)

### 预约名单与接诊

按预约号、就诊人或联系电话查单，也可以按日期、科室、医生和状态筛选。患者到院后，前台按当天的预约日号找到记录，登记就诊后预约转为「已完成」。

[![预约列表中的免费退号、收费退号与待支付取消记录](docs/screenshots/browser/reservations.png)](docs/screenshots/reservations.png)

图中三笔预约都已取消，只有中间一笔退了钱。另两笔分别是免费号和未付款的预约。点「查看」可以核对每笔预约的办理经过。

### 小程序外观与底部导航

在「运营管理 → 小程序外观」选择应用，切换首页外观，调整底部入口的名称、顺序和显示状态。例如，可以在「预约挂号」与「我的」之间加上「医生团队」。

[![后台按应用切换外观与设置底部导航](docs/screenshots/browser/appearance.png)](docs/screenshots/appearance.png)

## 核心功能

### 预约挂号

- **选择就诊人**　选好医生和时段后，填写就诊资料或选择常用就诊人。替家人预约时，可以留下自己的联系电话。
- **提交预约**　免费号直接进入「待就诊」。收费号先占号，患者须在 30 分钟内付款，微信确认收款后预约成功。超时后，系统确认未付款并关单才释放号源。
- **接诊与退号**　预约成功后，系统按就诊日期分配日号，前台按号接诊。医院可设置退号免审或人工审核。待审期间保留原号，通过后释放，驳回后仍可就诊。

<details>
<summary>患者申请退号后，余号何时从 2 个恢复到 3 个？</summary>

林医生 08:30–09:00 共放 3 个号。患者约走 1 个，申请退号后仍剩 2 个。医院审核通过，余号恢复到 3 个。若此时已过截止时间，其他患者也无法再约这一段。

<p align="center">
  <a href="docs/screenshots/free-before.png"><img width="28%" src="docs/screenshots/phone/free-before.webp" alt="林医生 08:30 时段，预约后剩 2 个号"></a>
  <a href="docs/screenshots/free-pending.png"><img width="28%" src="docs/screenshots/phone/free-pending.webp" alt="免费预约进入退号审核中，仍保留预约"></a>
  <a href="docs/screenshots/free-after.png"><img width="28%" src="docs/screenshots/phone/free-after.webp" alt="同一时段退号后恢复为 3 个余号"></a>
</p>

<p align="center"><sub>预约后余 2 号　·　退号审核中　·　审核同意后余 3 号</sub></p>

</details>

### 医生排班

医院为医生设置每周固定班次，调班或停诊只需改动指定日期。撤销调整后恢复原周班。原预约保留原时段，后台提示受影响的预约笔数，方便医院联系患者。

| 放号方式 | 患者选择 | 截止时间 |
| --- | --- | --- |
| 整班预约 | 上午 08:00–12:00 | 12:00（班次结束） |
| 分时预约 | 上午 08:30–09:00 | 08:30（时段开始） |

**时段和整班都能限号。** 上午 4 小时分成 8 段，每段 3 个号，最多可约 24 人。整班限额调到 20 后，约满 20 人就停止放号。同一医生在不同科室的入口共用这批号源。

<details>
<summary>查看医生排班日历和各班次余号</summary>

[![林医生排班日历，12 月 13 日上午 24 个号中还有 23 个可约](docs/screenshots/browser/schedule.png)](docs/screenshots/schedule.png)

</details>

## 项目特色

### 按应用切换外观

每个小程序可以独立选择外观和底部导航。小程序已包含目标外观时，用户下次打开并读取配置即可看到变化，无需为这次切换重新发版。

| 配置项 | 适用范围 | 后台入口 |
| --- | --- | --- |
| 首页外观 | 按 AppID 选择 A、B 或 C | 运营管理 → 小程序外观 |
| 底部导航 | 同一应用的各套外观共用 | 运营管理 → 小程序外观 |
| 轮播与个人菜单 | 两处可分别使用通用或专属内容 | 运营管理 → 小程序页面 |
| 专病图标 | 使用该病种的应用共用 | 医院管理 → 科室列表 |

切换外观会保留原轮播和菜单。某个位置有应用专属内容时，只显示其中已启用的条目。全部停用会留空，删除最后一条专属记录才恢复通用配置。

### 门诊统计与医院运营

| 业务 | 医院可以做什么 |
| --- | --- |
| 科室与病种 | 医生关联科室，科室下的病种共用医生 |
| 预约统计 | 按来源、日期和医生查预约与接诊量 |
| 名单导出 | 按筛选结果或勾选记录导出 Excel，每次最多 1,000 笔 |
| 用户管理 | 统一查询小程序用户和公众号粉丝，按共享组关联账号 |
| 微信运营 | 制作渠道码和带码海报，配置自动回复与在线咨询 |
| 工作群通知 | 向企业微信群发送预约、退号和退款等七类通知 |
| 岗位权限 | 区分超管、运营和客服，保留业务操作记录 |

<details>
<summary>查看预约统计，了解下单日、付款日和接诊日的区别</summary>

周一 23:55 下单，周二 00:05 付款，周三到院并登记。成功预约计入周一，微信收款计入周二，实际接诊计入周三。对于预约成功后又退号的记录，历史成功数仍会计入，当前有效数会扣除。

[![后台预约统计，按下单日查看历史成功笔数和当前有效预约](docs/screenshots/browser/statistics.png)](docs/screenshots/statistics.png)

</details>

## 快速开始

| 体验方式 | 需要准备 | 可以验证 |
| --- | --- | --- |
| 本机试约 | HBuilderX、微信开发者工具 | 模拟挂号和支付 |
| 运行后台 | Ruby、PostgreSQL、Redis 等 | 医生资料和排班 |
| 两端联调 | 已登记的 AppID、开发后台 | 提交预约与退号 |

下载源码，或用 Git 获取项目。

```sh
git clone https://github.com/xiaoaikeji/hospital-booking.git
cd hospital-booking
```

### 在本机试约一单

**游客体验无需启动 Rails。** 普通运行和扫码预览默认连接生产环境，请先完成下面两项本机设置，体验时使用虚构资料。

1. 在 [小程序接口配置](miniapp/config/api.js) 中把 `API_TARGET` 改成 `'development'`，确保开发环境的 `VITE_BOOKING_API_ORIGIN` 为空。
2. 在 [manifest.json](miniapp/manifest.json) 中把 `mp-weixin.appid` 设为 `touristappid`。
3. 用 HBuilderX 打开 `miniapp/`，选择「运行 → 运行到小程序模拟器 → 微信开发者工具」。
4. 进入「预约挂号」，选医生和有余号的时段。按提示点「体验登录」，填写就诊信息并提交。

选择收费号后应看到「模拟支付」。确认后，在「我的」中查看预约记录。体验记录只保存在本机。若出现微信收银台，请退出并核对环境与 AppID。

### 启动管理后台

准备 Ruby 3.4.12、Bundler 4、PostgreSQL、Redis 和 ImageMagick。本地演示使用 PostgreSQL 18。启动 PostgreSQL 和 Redis，从仓库根目录执行以下命令。

```sh
cd backend
bundle install
```

按[本地运行指南](docs/setup/本地运行.md#管理后台)创建 `config/database.yml`，分开配置开发库与测试库。首次使用全新数据库时，依次执行下列命令。打开凭据编辑器后，保存并退出。

```sh
bin/rails credentials:edit
bin/rails db:prepare
bin/rails settings:encryption_keys
bin/rails admin:create
bin/rails dartsass:build
bin/dev
```

另开终端，在 `backend/` 下运行 `bin/jobs`。登录[本机后台](http://localhost:3000/admins/sign_in)，添加科室、医生和未来的出诊班次。

### 联调第一笔免费预约

1. **准备号源。** 在「医院管理 → 医院设置」确认预约模式和班次。启用一个一级科室和一位医生，挂号费填 0 元，在日历上为明天排班。
2. **登记小程序。** 进入「应用管理 → 应用列表」登记并启用微信小程序。把 `mp-weixin.appid` 从游客标识改为已登记的 AppID。AppSecret 只在服务端配置。
3. **连接开发后台。** 保持 `API_TARGET` 为 `'development'`，在 `miniapp/.env.development.local` 中设置开发地址。以下 IP 是示例，替换为微信开发者工具可访问的本机地址。

   ```dotenv
   VITE_BOOKING_API_ORIGIN=http://192.168.1.100:3000
   ```

4. **提交并查单。** 重新运行小程序，按[本地联调说明](docs/setup/本地运行.md#选择小程序后台)完成微信登录。选刚排班的医生，用虚构资料提交免费预约。复制预约号，到后台「预约列表」查找，核对医生、就诊时间和状态。
5. **验证退号。** 在隔离开发环境中开启自行退号和审核，从小程序提交申请。在后台「退号待审」审核同意，回到小程序刷新，检查原预约和同一时段的余号。

游客模式和服务端演示模式用途不同。游客预约只存本机。若后台启用了 `BOOKING_DEMO_MODE`，服务端会拦截创建预约等业务提交。需要验证双方共同操作时，请使用允许测试写入的独立开发环境。

## 技术架构

小程序负责选科、选时段和展示预约结果。医院后台和小程序 API 由同一个 Rails 应用提供，创建预约时以服务端核对的排班、费用和余号为准。后台任务负责核对待支付订单、跟进退款和投递通知。

```mermaid
flowchart LR
    P["微信小程序"] -->|预约与查询| R["Rails API 与后台"]
    A["医院工作人员"] -->|排班与接诊| R
    R --> D[("PostgreSQL")]
    R --> Q["Redis 任务队列"]
    Q --> J["Sidekiq"]
    J -->|核对支付、发送通知| W["微信与企业微信"]
```

| 目录 | 职责 |
| --- | --- |
| [miniapp/](miniapp/) | uni-app 与 Vue 3 编写的微信小程序 |
| [backend/](backend/) | Rails 管理后台、小程序 API 和后台任务 |
| [docs/](docs/) | 本地运行、接入、部署和日常使用指南 |

开发者可以从[创建预约](backend/app/services/appointments/create.rb)、[支付核对](backend/app/services/appointments/payment.rb)、[退号与退款](backend/app/services/appointments/refunds.rb)和[工作群通知](backend/app/services/appointments/group_notice.rb)追踪一笔订单。后台任务的执行频率见[定时任务配置](backend/config/schedule.yml)。

## 部署与使用

### 医院首次启用

1. **部署 Web 与后台任务。** 两个进程共用 PostgreSQL、任务 Redis 和加密密钥。应用缓存使用独立的 Redis 实例或逻辑库。升级前备份数据库、附件及原有密钥。
2. **录入门诊资料。** 配置医院名称、坐标、联系电话、接诊时间和预约须知。当前版本最多同时启用 5 位医生。排班后核对每个时段的余号。
3. **接入微信。** 登记本院小程序 AppID，在 `miniapp/.env.production.local` 设置医院的 HTTPS 后台地址，并在微信公众平台登记对应域名。Web 部署与微信小程序发布分别进行。联调时先用两笔免费预约，分别验证接诊和退号。
4. **开通收费。** 需要收取挂号费时，先核对收款小程序与微信支付商户的绑定，再配置支付版本、商户凭据和回调域名。系统支持普通商户的 V2、V3 接入。按原单分别核对收款和退款结果。
5. **安排日常运营。** 按岗位创建管理员，启用需要的消息模板。为头像、轮播和海报选择存储服务。切换存储只影响新附件，旧文件仍需保留原存储的读取条件。

### 详细指南

| 任务 | 指南 |
| --- | --- |
| 发布与升级 | [部署 Web](docs/setup/部署与配置.md#使用-capistrano-部署到自有服务器) · [小程序发版](docs/setup/部署与配置.md#从旧版升级与小程序发版) · [后台任务](docs/background-jobs.md) |
| 接入微信 | [小程序登录](docs/setup/部署与配置.md#微信小程序登录) · [微信支付](docs/setup/部署与配置.md#微信支付) |
| 配置页面与素材 | [外观和菜单](docs/setup/本地运行.md#联调页面配置) · [通用海报](docs/posters.md) · [媒体上传](docs/media-upload.md) |
| 配置通知 | [医院群与公众号通知](docs/setup/通知使用.md) · [发送记录与补发](docs/notifications.md#通知记录与补发) |
| 存储图片与附件 | [本地存储、腾讯云 COS 与阿里云 OSS](docs/setup/部署与配置.md#附件存储) |

小程序「意见反馈」目前**仅模拟提交**，医院后台收不到内容。正式运营前可先停用这条菜单。

### 常见问题

<details>
<summary>已经排班，为什么患者还是约不到？</summary>

先确认医生和科室已启用，日期在可约范围内，再看当天有无休诊或临时改班。分时模式还要看所选时段是否已经开始、时段和整班是否还有余号。

</details>

<details>
<summary>切换外观后，怎样更换轮播图和专病图标？</summary>

进入「小程序页面」，编辑轮播或停用旧图后上传新图。在「科室列表」编辑原病种即可换图，无需重复创建病种。病种图标会影响所有共用该病种的应用。

</details>

<details>
<summary>后台已有预约，工作群为什么没收到通知？</summary>

检查事件模板和企业微信机器人。未启用模板或没有有效的机器人 Key 时，系统不会生成发送记录。两项齐全，再到「通知记录」查看发送结果和跳过原因。

退号和退款各有通知。医院同意退号时可以先通知退款处理中，微信确认后再通知本次实际退款金额。

</details>

<details>
<summary>患者已经付款，为什么后台仍显示待支付？</summary>

按原预约号查看支付状态。系统通过微信回执或主动查单确认收款。后台任务会继续核对结果，先保留原单，避免重复付款。

</details>

<details>
<summary>预约已取消，为什么还没收到退款？</summary>

先确认原单是否实际付款，再到「退款记录」查看每笔退款状态。处理中需等待微信确认。若显示异常，按原退款单号到微信支付商户平台核对。

</details>

<details>
<summary>「我的」里为什么没有来院路线？</summary>

除了启用菜单，还需在医院资料中保存有效的经纬度。只有地址文字时，导航入口会隐藏。

</details>

## 开源协议

本项目采用 [MIT License](LICENSE)。

随附的第三方组件遵循各自的许可证，详见[后台界面组件](backend/vendor/licenses/tabler/)、[Leaflet](backend/vendor/assets/leaflet/LICENSE) 和 [gcoord](backend/vendor/assets/gcoord/LICENSE)。

## 参与贡献

- **问题反馈**　请在 [Issues](https://github.com/xiaoaikeji/hospital-booking/issues) 中说明运行环境、复现步骤、预期和实际结果。请用虚构数据复现，隐去患者信息和凭据。
- **功能建议**　说明谁在什么场景下使用，当前操作遇到了什么困难。
- **代码贡献**　提交 [Pull Request](https://github.com/xiaoaikeji/hospital-booking/pulls) 时附变更说明和测试结果。界面调整可附脱敏截图。

在独立测试库中验证后端，在小程序目录中验证客户端。以下命令均从仓库根目录执行。

```sh
(cd backend && bin/rails test)
(cd miniapp && node --test tests/*.test.mjs)
```

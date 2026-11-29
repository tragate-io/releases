<p align="center"><img src="assets/tragate-icon.png" width="140" alt="TraGate"></p>

<h1 align="center">TraGate</h1>

<p align="center">Tunnel gateway for MikroTik, in one container, with a web panel · دروازه‌ی تانل برای میکروتیک، در یک کانتینر، با پنل وب</p>

<p align="center"><a href="#english">English</a> · <a href="#فارسی">فارسی</a></p>

---

## English

TraGate links two MikroTik routers, one in Iran and one abroad, with a tunnel that runs inside a RouterOS container. Everything is done from a web panel: build a tunnel with a wizard (or let it test every protocol and keep the fastest), add a WireGuard exit for the router, watch traffic, run a speed test.

- **Engines:** BackPack, Backhaul, Rathole, Phantun: tcp, tcpmux, wss, wssmux, kcp and more
- **Simple mode:** tries the protocols on your own path and keeps the fastest
- **Exits:** WireGuard to the router, WARP
- **Panel:** HTTPS only, with a secret path; English and Persian
- One container per router; everything it makes on the router is named or commented `tragate`

### Requirements

- RouterOS **7.20 or newer** on **x86_64** (CHR or x86)
- The `container` package and container mode on
- About 300 MB free disk
- On CHR: a paid or trial CHR license (the free level caps each interface at 1 Mbit/s)

### Install

The same on both routers. Once per router, turn on container mode, then press the router's button or power it off and on (on a VPS: power off and on from the provider's panel):

```
/system/device-mode/update container=yes
```

Then, in the router terminal:

```
/tool fetch url="https://raw.githubusercontent.com/tragate-io/releases/main/tragate/install.rsc"; /import install.rsc
```

It prints the panel address, user `admin` and a password at the end. The panel's certificate is self-signed: the browser warns the first time.

**No access to GitHub from the router?** Download [`install.rsc`](https://raw.githubusercontent.com/tragate-io/releases/main/tragate/install.rsc) and [`tragate.tar`](https://raw.githubusercontent.com/tragate-io/releases/main/tragate/tragate.tar) on a computer, drag both into Winbox → Files (the top level, not a folder), then run `/import install.rsc`. The installer uses the uploaded image.

### Abroad side on a Linux server

The abroad side can also be any x86_64 Linux server (the Iran side must be a MikroTik). The script installs Docker when it is missing (Docker's own get.docker.com) and starts it when it is stopped. As root:

```
curl -fsSL https://raw.githubusercontent.com/tragate-io/releases/main/tragate/install.sh | sh
```

It prints the panel address (port 8443 by default), user `admin` and a password. In the panel: New tunnel → Abroad, and paste the connection code from the Iran router's panel. The server needs no open port for the tunnels, only the panel's. Another port: `| PORT=9443 sh`. Running it again upgrades; settings stay in `/etc/tragate`. Forgot the panel address or password? `| sh -s info` shows them again (nothing restarts). Remove: `| sh -s uninstall`.

### Upgrade

Settings, password, tunnels and license stay:

```
/tool fetch url="https://raw.githubusercontent.com/tragate-io/releases/main/tragate/upgrade.rsc"; /import upgrade.rsc
```

### Remove

Removes TraGate and everything it made on the router (container, tunnels, exits, the users' routing, VPN), and puts back what the panel changed on the router's own settings (DNS, the PPP profiles' DNS server, mangle rules an exit took over). Tunnel configs stay in `/tragate/cfg`:

```
/tool fetch url="https://raw.githubusercontent.com/tragate-io/releases/main/tragate/uninstall.rsc"; /import uninstall.rsc
```

### License

Every router (Iran or abroad, MikroTik or Linux server) gets a 3-day trial with everything on. After that one simple tunnel stays free on each side; a second tunnel and the advanced features (auto test, WireGuard exit, WARP, VPN server, emergency DNS, protocol switch) need a license from the Telegram bot [@tragate_bot](https://t.me/tragate_bot) (copy the router code from the panel's License page). Running tunnels are never cut because of the license.

---

<div dir="rtl" align="right">

## فارسی

TraGate دو روتر میکروتیک را، یکی در ایران و یکی در خارج، با تانلی که داخل کانتینر RouterOS اجرا می‌شود به هم وصل می‌کند. همه‌ی کارها از پنل وب انجام می‌شود: ساختن تانل با ویزارد (یا اینکه همه‌ی پروتکل‌ها را روی مسیر خودتان تست کند و سریع‌ترین را نگه دارد)، خروجی WireGuard برای روتر، دیدن ترافیک و تست سرعت.

- **موتورها:** BackPack، Backhaul، Rathole و Phantun، با tcp، tcpmux، wss، wssmux، kcp و بقیه
- **حالت ساده:** پروتکل‌ها را روی مسیر خودتان امتحان می‌کند و سریع‌ترین را نگه می‌دارد
- **خروجی‌ها:** WireGuard برای روتر، WARP
- **پنل:** فقط HTTPS با مسیر مخفی؛ فارسی و انگلیسی
- روی هر روتر یک کانتینر؛ هر چیزی که روی روتر می‌سازد اسم یا کامنت `tragate` دارد

### پیش‌نیازها

- RouterOS **نسخه‌ی 7.20 یا بالاتر** روی **x86_64** (CHR یا x86)
- پکیج `container` نصب و container mode روشن
- حدود ۳۰۰ مگابایت فضای خالی دیسک
- روی CHR: لایسنس پولی یا تریال CHR (نسخه‌ی رایگان سرعت هر اینترفیس را به ۱ مگابیت محدود می‌کند)

### نصب

روی هر دو روتر یکسان است. یک بار برای هر روتر container mode را روشن کنید، بعد دکمه‌ی روتر را بزنید یا آن را خاموش و روشن کنید (روی VPS: از پنل سرور خاموش و روشن):

```
/system/device-mode/update container=yes
```

بعد در ترمینال روتر:

```
/tool fetch url="https://raw.githubusercontent.com/tragate-io/releases/main/tragate/install.rsc"; /import install.rsc
```

در آخر آدرس پنل، کاربر `admin` و رمز چاپ می‌شود. گواهی پنل خودامضاست؛ مرورگر بار اول هشدار می‌دهد.

**روتر به GitHub دسترسی ندارد؟** فایل‌های [`install.rsc`](https://raw.githubusercontent.com/tragate-io/releases/main/tragate/install.rsc) و [`tragate.tar`](https://raw.githubusercontent.com/tragate-io/releases/main/tragate/tragate.tar) را روی کامپیوتر دانلود کنید، هر دو را در Winbox → Files بکشید (ریشه‌ی Files، نه داخل پوشه) و بعد `/import install.rsc` را بزنید. نصب‌کننده از همان فایل آپلودشده استفاده می‌کند.

### سمت خارج روی سرور لینوکس

اگر سمت خارج میکروتیک نیست، TraGate روی هر سرور لینوکس x86_64 هم اجرا می‌شود. اگر Docker نصب نباشد، اسکریپت خودش آن را با اسکریپت رسمی Docker (get.docker.com) نصب می‌کند و اگر خاموش باشد روشنش می‌کند. این حالت فقط برای سمت خارج است و سمت ایران باید میکروتیک باشد. با root اجرا کنید:

```
curl -fsSL https://raw.githubusercontent.com/tragate-io/releases/main/tragate/install.sh | sh
```

در آخر آدرس پنل (پیش‌فرض پورت 8443)، کاربر `admin` و رمز چاپ می‌شود. در پنل «تانل جدید ← خارج» را بزنید و کد اتصال پنل روتر ایران را بچسبانید. این سرور برای تانل پورت باز لازم ندارد و فقط پورت پنل را باز می‌کند. برای پورت دیگر `PORT=9443` را قبل از `sh` بگذارید (`| PORT=9443 sh`). اجرای دوباره‌ی همین دستور آپدیت می‌کند و تنظیمات در `/etc/tragate` می‌ماند. اگر آدرس یا رمز پنل یادتان رفت، `| sh -s info` دوباره نشانش می‌دهد (چیزی ری‌استارت نمی‌شود). برای حذف: `| sh -s uninstall`.

### آپدیت

تنظیمات، رمز، تانل‌ها و لایسنس می‌مانند:

```
/tool fetch url="https://raw.githubusercontent.com/tragate-io/releases/main/tragate/upgrade.rsc"; /import upgrade.rsc
```

### حذف

TraGate و هر چیزی که روی روتر ساخته (کانتینر، تانل‌ها، خروجی‌ها، مسیر کاربران، VPN) پاک می‌شود، و چیزهایی که پنل در تنظیمات خود روتر عوض کرده (DNS، DNS پروفایل‌های PPP، قانون‌های mangle که خروجی برداشته) به حالت قبل برمی‌گردد. تنظیمات تانل‌ها در `/tragate/cfg` می‌ماند:

```
/tool fetch url="https://raw.githubusercontent.com/tragate-io/releases/main/tragate/uninstall.rsc"; /import uninstall.rsc
```

### لایسنس

هر روتر (ایران یا خارج، میکروتیک یا سرور لینوکس) ۳ روز آزمایشی با همه‌ی امکانات دارد. بعد از آن روی هر سمت یک تانل ساده رایگان می‌ماند؛ تانل دوم و امکانات پیشرفته (تست خودکار، خروجی وایرگارد، WARP، سرور VPN، DNS اضطراری، تغییر پروتکل) لایسنس می‌خواهد که از ربات تلگرام [@tragate_bot](https://t.me/tragate_bot) گرفته می‌شود (کد روتر را از صفحه‌ی «لایسنس» پنل کپی کنید). تانل‌های در حال کار هیچ‌وقت به‌خاطر لایسنس قطع نمی‌شوند.

</div>

---

<sub>Third-party parts and their licenses are listed in `/NOTICE` inside the image. BackPack (AGPL-3.0) is shipped unmodified; source: https://github.com/AminMGMT/BackPack</sub>

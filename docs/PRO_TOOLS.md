# TechFlex Pro Tools - full list

Extended mode adds **582 tools** in 12 categories. Turn it on with the **Standard / Extended** button in the title bar, or press **Ctrl+K** in any mode.

- **READ**: only looks at the PC. Pi Agent may run these by itself.
- **CHANGE**: changes the PC. TechFlex shows the plan and asks first; Dry-run shows the plan only.
- **OPENS**: opens a Windows tool, a window or a file.
- ⚠️ **Sensitive**: the output contains secrets (keys or passwords). Never sent to Pi; do not share it.

Command line: `powershell -File TechFlex-Toolkit.ps1 -Pro sto-smart,hw-temps -Json` (add `-DryRun` for change tools, `-ProArgs "Name=value"` for parameters, `-ProList` for this list).

## Contents

- [Network / רשת](#network) (91)
- [Security / אבטחה](#security) (85)
- [Storage & disks / אחסון ודיסקים](#storage) (59)
- [Hardware & power / חומרה וחשמל](#hardware) (70)
- [Windows & shell / Windows ומעטפת](#system) (76)
- [Updates & licensing / עדכונים ורישוי](#updates) (33)
- [Apps & runtimes / תוכנות וסביבות ריצה](#apps) (28)
- [Office & mail / Office ודואר](#office) (24)
- [Printers & peripherals / מדפסות וציוד היקפי](#print) (18)
- [Domain & enterprise / דומיין וארגון](#enterprise) (41)
- [Backup & migration / גיבוי והעברה](#backup) (19)
- [Lab & reports / מעבדה ודוחות](#lab) (38)
- [All 463 ideas: what was built](#ideas)

<a id="network"></a>
## Network / רשת

| Id | Mode | English | עברית | Parameters |
|---|---|---|---|---|
| `net-arp-conflict` | READ | IP / MAC conflict check (ARP table + event 4199) | בדיקת התנגשויות IP ו-MAC (טבלת ARP ואירוע 4199) |  |
| `net-wol-send` | CHANGE | Send Wake-on-LAN magic packet | שליחת חבילת Wake-on-LAN | MAC |
| `net-wol-ready` | READ | Wake-on-LAN readiness (NIC, device wake, Fast Startup) | מוכנות ל-Wake-on-LAN (כרטיס, השכמה, אתחול מהיר) |  |
| `net-mtr` | READ | Hop-by-hop loss and latency (MTR style) | איבוד חבילות וזמן תגובה לכל קפיצה (בסגנון MTR) | Target |
| `net-mtu` | READ | Path MTU discovery (VPN black-hole check) | גילוי MTU בנתיב (בדיקת חור שחור ב-VPN) | Target |
| `net-vpn-adapters` | READ | VPN and virtual adapters (TAP, Wintun, Forti, AnyConnect) | מתאמי VPN ומתאמים וירטואליים |  |
| `net-proxy` | READ | Proxy audit: WinINET vs WinHTTP, PAC and WPAD | בדיקת Proxy: ‏WinINET מול WinHTTP, ‏PAC ו-WPAD |  |
| `net-proxy-reset` | CHANGE | Reset leftover proxy settings (WinINET + WinHTTP) | איפוס הגדרות Proxy שנשארו (WinINET ו-WinHTTP) |  |
| `net-smb-doctor` | READ | SMB / NAS access doctor (0x80070035, guest auth, signing) | אבחון גישה ל-SMB ו-NAS (‏0x80070035, אורח, חתימה) | Server |
| `net-smb-sessions` | READ | SMB open files and sessions on this PC | קבצים פתוחים וחיבורי SMB למחשב הזה |  |
| `net-smb-close` | CHANGE | Close a locked SMB file by id | סגירת קובץ SMB נעול לפי מזהה | FileId |
| `net-wifi-scan` | READ | Wi-Fi survey: nearby networks and channel congestion | סקר Wi-Fi: רשתות קרובות ועומס ערוצים |  |
| `net-wifi-nic` | READ | Wi-Fi adapter tuning (band, width, roaming) | כוונון כרטיס Wi-Fi (פס, רוחב ערוץ, נדידה) |  |
| `net-ipv6` | READ | IPv6 health and prefix policy | בריאות IPv6 ומדיניות קידומות |  |
| `net-ipv4-prefer` | CHANGE | Prefer IPv4 over IPv6 (keeps IPv6 on) | העדפת IPv4 על IPv6 (‏IPv6 נשאר פעיל) |  |
| `net-link-speed` | READ | Ethernet link speed and cable check | מהירות קישור Ethernet ובדיקת כבל |  |
| `net-nic-power` | READ | NIC power saving (Wi-Fi dead after sleep) | חיסכון חשמל בכרטיס רשת (Wi-Fi מת אחרי שינה) |  |
| `net-nic-power-off` | CHANGE | Turn off NIC power saving and EEE | כיבוי חיסכון חשמל ו-EEE בכרטיסי רשת |  |
| `net-category` | READ | Network profiles (Public / Private) and stale profiles | פרופילי רשת (ציבורית/פרטית) ופרופילים ישנים |  |
| `net-set-private` | CHANGE | Set the connected network to Private | הגדרת הרשת המחוברת כפרטית |  |
| `net-profiles-purge` | CHANGE | Delete stale saved network profiles (Network 2, 3...) | מחיקת פרופילי רשת ישנים (Network 2, 3...) |  |
| `net-excluded-ports` | READ | Hyper-V / WinNAT reserved port ranges | טווחי פורטים שמורים של Hyper-V ו-WinNAT |  |
| `net-winnat-restart` | CHANGE | Restart WinNAT to release reserved ports | הפעלה מחדש של WinNAT לשחרור פורטים |  |
| `net-hosts-portproxy` | READ | hosts file overrides and portproxy rules | שינויים בקובץ hosts וכללי portproxy |  |
| `net-dhcp-lease` | READ | DHCP lease and DNS registration (A / PTR) | חכירת DHCP ורישום DNS (‏A ו-PTR) |  |
| `net-rogue-dhcp` | READ | Rogue DHCP server detector | גילוי שרת DHCP זר ברשת |  |
| `net-name-matrix` | READ | Name resolution matrix (DNS, hosts, LLMNR, NetBIOS, mDNS) | טבלת זיהוי שמות (DNS, ‏hosts, ‏LLMNR, ‏NetBIOS, ‏mDNS) | Name |
| `net-llmnr-off` | CHANGE | Harden name resolution: turn off LLMNR and NetBIOS | הקשחה: כיבוי LLMNR ו-NetBIOS |  |
| `net-split-dns` | READ | Split DNS comparator (local DNS vs router vs public) | השוואת DNS מפוצל (מקומי מול נתב מול ציבורי) | Name |
| `net-dns-cache` | READ | DNS cache with failed (NXDOMAIN) entries | מטמון DNS כולל רשומות שנכשלו |  |
| `net-dns-flush` | CHANGE | Flush DNS cache | ניקוי מטמון DNS |  |
| `net-nrpt` | READ | VPN split DNS (NRPT) and DNS suffixes | DNS מפוצל של VPN ‏(NRPT) וסיומות DNS |  |
| `net-routes` | READ | Routing table and interface metrics (multi-NIC conflicts) | טבלת ניתוב ומדדי ממשקים (התנגשויות בין כרטיסים) |  |
| `net-public-ip` | READ | Public IP, ISP location and egress DNS | כתובת IP ציבורית, ספק ו-DNS יוצא |  |
| `net-port-matrix` | READ | Port reachability matrix (AD, SMB, RDP, mail, web, RMM) | טבלת זמינות פורטים (AD, ‏SMB, ‏RDP, דואר, ווב, ניטור) | Host |
| `net-watchlist` | READ | Live watchlist: gateway, DNS and your hosts (30 s) | רשימת מעקב חיה: נתב, DNS ומכשירים (30 שניות) | Hosts |
| `net-pktmon` | CHANGE | Packet capture with pktmon (no Wireshark install) | הקלטת תעבורה עם pktmon (בלי להתקין Wireshark) | Seconds |
| `net-reset-safe` | CHANGE | Full network reset that keeps static IPs | איפוס רשת מלא ששומר כתובות IP קבועות |  |
| `net-ncsi` | READ | False "No Internet" globe (NCSI) check | בדיקת "אין אינטרנט" שגוי (NCSI) |  |
| `net-airplane` | READ | Airplane mode / greyed-out Wi-Fi check | בדיקת מצב טיסה ו-Wi-Fi אפור |  |
| `net-airplane-fix` | CHANGE | Fix stuck airplane mode (restart radio service, bounce Wi-Fi) | תיקון מצב טיסה תקוע (שירות רדיו וכרטיס Wi-Fi) |  |
| `net-ics` | CHANGE | Share this PC internet to another adapter (ICS) | שיתוף האינטרנט של המחשב לכרטיס אחר (ICS) | FromAdapter,ToAdapter |
| `net-ics-off` | CHANGE | Turn off internet connection sharing | כיבוי שיתוף חיבור אינטרנט |  |
| `net-subnet` | READ | Subnet calculator and free static IP finder | מחשבון רשת ומציאת כתובות פנויות | CIDR |
| `net-static-apply` | CHANGE | Field-tech IP profile: set static IP (empty IP = DHCP) | פרופיל IP לשטח: כתובת קבועה (ריק = DHCP) | Adapter,IPCIDR,Gateway,DNS |
| `net-lldp` | READ | Switch port / VLAN discovery (LLDP, CDP) | גילוי פורט במתג ו-VLAN ‏(LLDP, ‏CDP) | Seconds |
| `net-bufferbloat` | READ | Bufferbloat: latency idle vs under download | Bufferbloat: זמן תגובה במנוחה מול בזמן הורדה |  |
| `net-rdp-check` | READ | Remote Desktop health (service, NLA, firewall, UDP) | בריאות Remote Desktop (שירות, ‏NLA, חומת אש, UDP) | Host |
| `net-rdp-udp-off` | CHANGE | RDP client: use TCP only (fixes freezes over VPN) | לקוח RDP: רק TCP (מתקן קפיאות ב-VPN) |  |
| `net-rdp-clip` | CHANGE | Fix RDP clipboard (restart rdpclip) | תיקון לוח העתקה ב-RDP (‏rdpclip) |  |
| `net-credssp` | READ | RDP CredSSP "encryption oracle" check | בדיקת CredSSP ‏"encryption oracle" ב-RDP |  |
| `net-credssp-allow` | CHANGE | Temporarily allow RDP to unpatched servers (CredSSP = 2) | היתר זמני ל-RDP לשרת לא מעודכן (CredSSP = 2) |  |
| `net-credssp-restore` | CHANGE | Restore safe CredSSP default | החזרת ברירת המחדל הבטוחה של CredSSP |  |
| `net-icmp-on` | CHANGE | Allow ping (ICMP echo) on this PC | היתר פינג (ICMP) למחשב הזה |  |
| `net-sharing-wizard` | CHANGE | Small-office sharing: discovery + file & printer sharing | שיתוף במשרד קטן: גילוי רשת ושיתוף קבצים ומדפסות |  |
| `net-discovery` | READ | Why is the Network folder empty? (discovery services) | למה תיקיית רשת ריקה? (שירותי גילוי) |  |
| `net-mapped-drives` | READ | Mapped drives and reconnect status (red X) | כוננים ממופים ומצב חיבור (‏X אדום) |  |
| `net-mapped-reconnect` | CHANGE | Reconnect mapped drives after Wi-Fi/VPN at logon | חיבור מחדש של כוננים ממופים אחרי Wi-Fi/VPN |  |
| `net-webdav` | READ | WebDAV / SharePoint drive limits | מגבלות כונן WebDAV ו-SharePoint |  |
| `net-webdav-fix` | CHANGE | Raise WebDAV file limit to 4 GB and start WebClient | הגדלת מגבלת WebDAV ל-4GB והפעלת WebClient |  |
| `net-mail-dns` | READ | Mail domain doctor (MX, SPF, DMARC, Autodiscover, ports) | אבחון דומיין דואר (‏MX, ‏SPF, ‏DMARC, ‏Autodiscover, פורטים) | Domain |
| `net-vpn-native` | READ | Windows built-in VPN errors (809, 789, 619) | שגיאות VPN מובנה של Windows ‏(809, ‏789, ‏619) |  |
| `net-vpn-natt` | CHANGE | Fix VPN error 809 (L2TP behind NAT) | תיקון שגיאת VPN ‏809 ‏(L2TP מאחורי NAT) |  |
| `net-vswitch` | READ | Hyper-V / VM virtual switches and bridges | מתגים וירטואליים של Hyper-V ומכונות וירטואליות |  |
| `net-winrm` | READ | WinRM / PowerShell remoting status | מצב WinRM ו-PowerShell Remoting |  |
| `net-winrm-on` | CHANGE | Enable PowerShell remoting (local subnet only) | הפעלת PowerShell Remoting (רשת מקומית בלבד) |  |
| `net-remote-pull` | READ | Pull diagnostics from another PC (CIM/WinRM) | משיכת אבחון ממחשב אחר (CIM/WinRM) | Computer |
| `net-openssh` | READ | OpenSSH server status | מצב שרת OpenSSH |  |
| `net-openssh-on` | CHANGE | Install and start OpenSSH server (port 22, LAN only) | התקנה והפעלה של שרת OpenSSH (פורט 22, רשת מקומית) |  |
| `net-dc-health` | READ | Domain controller reachability (DNS SRV, Kerberos, LDAP, SYSVOL, time) | זמינות בקר תחום (‏SRV, ‏Kerberos, ‏LDAP, ‏SYSVOL, שעה) |  |
| `net-time` | READ | Time sync, clock skew and time zone | סנכרון שעון, סטייה ואזור זמן |  |
| `net-time-resync` | CHANGE | Repair Windows Time and resync now | תיקון שירות הזמן וסנכרון מיידי |  |
| `net-tz-auto` | CHANGE | Turn on automatic time zone | הפעלת אזור זמן אוטומטי |  |
| `net-ms-endpoints` | READ | Microsoft endpoints test (winget, Store, Windows Update, M365) | בדיקת שרתי Microsoft ‏(winget, חנות, עדכונים, M365) |  |
| `net-macs-copy` | READ | Hostname, MACs and serial for DHCP / firewall whitelists | שם מחשב, ‏MAC ומספר סידורי לרשימות היתר |  |
| `net-port-owner` | READ | Who is listening on which port (80/443/8080 conflicts) | מי מאזין על איזה פורט (התנגשויות 80/443/8080) |  |
| `net-upnp` | READ | Router UPnP port forwards (exposed RDP/SMB/cameras) | הפניות פורטים UPnP בנתב (‏RDP, ‏SMB, מצלמות חשופים) |  |
| `net-upnp-remove` | CHANGE | Remove a UPnP port forward from the router | הסרת הפניית פורט UPnP מהנתב | ExternalPort,Protocol |
| `net-rds-sessions` | READ | User sessions on this PC / server (quser) | משתמשים מחוברים למחשב או לשרת (quser) |  |
| `net-rdp-shadow` | OPENS | Shadow a user session (mstsc /shadow /control) | צפייה ושליטה בחיבור של משתמש (mstsc /shadow) | SessionId |
| `net-rdp-connect` | OPENS | Remote Desktop to a LAN host | חיבור Remote Desktop למחשב ברשת | Host |
| `net-firewall-drops` | CHANGE | Live firewall drop watcher (event 5157) | מעקב חי אחרי חסימות חומת אש (אירוע 5157) | Seconds |
| `net-doh-bypass` | READ | Browser secure-DNS (DoH) bypass check | בדיקת עקיפת DNS בדפדפן (DoH) |  |
| `net-doh-off` | CHANGE | Force browsers to use the office DNS (DoH off) | חיוב הדפדפנים להשתמש ב-DNS המשרדי (כיבוי DoH) |  |
| `net-dhcp-trace` | CHANGE | DHCP / 802.1X handshake trace during renew | מעקב DHCP ו-802.1X בזמן חידוש כתובת |  |
| `net-privacy-dns` | READ | Privacy DNS (DoH) and telemetry status | מצב DNS פרטי (DoH) וטלמטריה |  |
| `net-privacy-on` | CHANGE | Turn on privacy DNS over HTTPS + reduce telemetry (with rollback) | הפעלת DNS מוצפן (DoH) והפחתת טלמטריה (עם שחזור) | Provider |
| `net-privacy-off` | CHANGE | Undo privacy DNS / telemetry changes (restore backup) | ביטול DNS פרטי וטלמטריה (שחזור) |  |
| `net-wifi-drops` | READ | Wi-Fi drops: disconnect reasons, roaming between access points, nearby networks | ניתוקי Wi-Fi: סיבות ניתוק, מעברים בין נקודות גישה, רשתות סביבה |  |
| `net-remote-preflight` | READ | Remote support pre-flight: Quick Assist, WebView2, reachability of AnyDesk / TeamViewer / ScreenConnect / RustDesk | בדיקה לפני תמיכה מרחוק: Quick Assist, ‏WebView2 וגישה לשרתי AnyDesk/TeamViewer/RustDesk |  |
| `net-tls-inspect` | READ | SSL inspection check: who signed the Microsoft / winget certificates this PC sees | בדיקת יירוט SSL: מי חתם על תעודות Microsoft ו-winget שהמחשב רואה |  |

<a id="security"></a>
## Security / אבטחה

| Id | Mode | English | עברית | Parameters |
|---|---|---|---|---|
| `sec-bitlocker` | READ | BitLocker status of every volume (suspended, cipher, protectors) | מצב BitLocker בכל הכוננים (מושהה, הצפנה, מגנים) |  |
| `sec-bitlocker-keys` | CHANGE ⚠️ | Back up BitLocker recovery keys to a folder (USB) | גיבוי מפתחות שחזור BitLocker לתיקייה (USB) | Folder |
| `sec-bitlocker-resume` | CHANGE | Resume suspended BitLocker protection | חידוש הגנת BitLocker מושהית |  |
| `sec-bitlocker-rotate` | CHANGE ⚠️ | Rotate BitLocker recovery password | החלפת סיסמת שחזור של BitLocker | Drive |
| `sec-bitlocker-prebios` | CHANGE | Prepare for BIOS update (key check, suspend 1 reboot, power check) | הכנה לעדכון BIOS (מפתח, השהיה לאתחול אחד, חשמל) |  |
| `sec-bitlocker-pin` | CHANGE ⚠️ | BitLocker TPM + pre-boot PIN | BitLocker עם TPM וקוד PIN לפני אתחול | PIN |
| `sec-tpm` | READ | TPM status, version and attestation readiness | מצב TPM, גרסה ומוכנות לאימות |  |
| `sec-persistence` | READ | Persistence audit (tasks, Run keys, Winlogon, IFEO, WMI, services) | בדיקת התמדה (משימות, Run, ‏Winlogon, ‏IFEO, ‏WMI, שירותים) |  |
| `sec-autoruns-signed` | READ | Signature check of every startup item and service | בדיקת חתימה לכל פריט הפעלה ושירות |  |
| `sec-baseline-save` | READ | Save a clean handover baseline (services, tasks, startup, apps) | שמירת תמונת מצב נקייה במסירה (שירותים, משימות, הפעלה, תוכנות) |  |
| `sec-baseline-diff` | READ | Compare this PC with a saved baseline | השוואת המחשב לתמונת מצב שמורה | BaselineFile |
| `sec-compliance` | READ | Security baseline score (CIS-style) + HTML proof | ציון אבטחה בסגנון CIS ודוח HTML |  |
| `sec-defender` | READ | Antivirus state: Defender, ghost AV, exclusions, ASR blocks | מצב אנטי-וירוס: Defender, שאריות, החרגות, חסימות ASR |  |
| `sec-defender-sigs-reset` | CHANGE | Reset corrupted Defender signatures and update | איפוס חתימות Defender פגומות ועדכון |  |
| `sec-defender-offline` | CHANGE | Defender Offline boot scan (reboots now) | סריקת Defender Offline באתחול (מאתחל מיד) |  |
| `sec-defender-full` | CHANGE | Defender full scan + second opinion launcher | סריקה מלאה של Defender וסורק נוסף |  |
| `sec-wmi-repo` | READ | WMI repository and Security Center health | בריאות מאגר WMI ומרכז האבטחה |  |
| `sec-wmi-salvage` | CHANGE | Salvage WMI repository and re-register Windows Security | שחזור מאגר WMI ורישום מחדש של Windows Security |  |
| `sec-applocker` | READ | AppLocker, WDAC and Smart App Control blocks | חסימות AppLocker, ‏WDAC ו-Smart App Control |  |
| `sec-local-admins` | READ | Local admins, RDP users and password policy | מנהלים מקומיים, משתמשי RDP ומדיניות סיסמאות |  |
| `sec-user-unlock` | CHANGE | Unlock a local account and set password never expires | שחרור חשבון מקומי נעול וסיסמה ללא תפוגה | User |
| `sec-break-glass` | CHANGE ⚠️ | Create IT break-glass local admin (random password) | יצירת מנהל מקומי לחירום (סיסמה אקראית) | Name |
| `sec-policy-locks` | READ | Malware policy locks (TaskMgr, Regedit, CMD, Folder Options) | נעילות מדיניות של נוזקה (מנהל משימות, ‏Regedit, ‏CMD) |  |
| `sec-policy-unlock` | CHANGE | Remove malware policy locks | הסרת נעילות מדיניות של נוזקה |  |
| `sec-hello` | READ | Windows Hello / PIN / fingerprint health | בריאות Windows Hello, ‏PIN וטביעת אצבע |  |
| `sec-hello-reset` | CHANGE | Reset Windows Hello PIN storage (NGC) | איפוס אחסון ה-PIN של Windows Hello ‏(NGC) |  |
| `sec-uac` | READ | UAC settings (remote-support black screen) | הגדרות UAC (מסך שחור בתמיכה מרחוק) |  |
| `sec-uac-remote` | CHANGE | Let remote support see UAC prompts (no secure desktop) | הצגת חלונות UAC בתמיכה מרחוק (בלי שולחן מאובטח) |  |
| `sec-uac-default` | CHANGE | Restore default UAC | החזרת UAC לברירת המחדל |  |
| `sec-certs` | READ | Certificates expiring soon (VPN, Wi-Fi, RDP, client) | תעודות שפגות בקרוב (‏VPN, ‏Wi-Fi, ‏RDP, לקוח) |  |
| `sec-cert-urlfetch` | READ | Check a certificate chain and CRL/OCSP reachability | בדיקת שרשרת תעודה וזמינות CRL/OCSP | Thumbprint |
| `sec-cert-root-sync` | CHANGE | Refresh trusted root certificates from Windows Update | רענון תעודות שורש מ-Windows Update |  |
| `sec-cert-import` | CHANGE | Import an enterprise/proxy CA into Windows, Java, Python and Git | ייבוא תעודת CA ארגונית ל-Windows, ‏Java, ‏Python ו-Git | CertFile |
| `sec-schannel` | READ | TLS protocols and .NET strong crypto (old portals) | פרוטוקולי TLS והצפנה חזקה ב-.NET (פורטלים ישנים) |  |
| `sec-tls12-fix` | CHANGE | Turn on TLS 1.2 for .NET and WinHTTP (old apps) | הפעלת TLS 1.2 ל-.NET ו-WinHTTP (תוכנות ישנות) |  |
| `sec-lsa` | READ | LSASS protection, Credential Guard, WDigest | הגנת LSASS, ‏Credential Guard, ‏WDigest |  |
| `sec-lsa-harden` | CHANGE | Harden LSASS (RunAsPPL on, WDigest off) | הקשחת LSASS ‏(RunAsPPL, כיבוי WDigest) |  |
| `sec-dma` | READ | Kernel DMA protection, VBS and virtualization security | הגנת DMA, ‏VBS ואבטחת וירטואליזציה |  |
| `sec-secureboot` | READ | Secure Boot keys (db/dbx, Windows UEFI CA 2023) | מפתחות Secure Boot ‏(db/dbx, ‏CA 2023) |  |
| `sec-wsh-off` | CHANGE | Block .vbs/.js/.hta double-click malware | חסימת קבצי ‏vbs/js/hta זדוניים בלחיצה כפולה |  |
| `sec-remote-tools` | READ | Remote-access tools on this PC (scam check) | כלי שליטה מרחוק במחשב (בדיקת הונאה) |  |
| `sec-browser-policies` | READ | Browser hijack check ("Managed by your organization") | בדיקת השתלטות על דפדפן ("מנוהל על ידי הארגון") |  |
| `sec-browser-policies-clear` | CHANGE | Remove browser policies (backup first) | הסרת מדיניות דפדפן (עם גיבוי) |  |
| `sec-motw` | READ | Files blocked as "downloaded from the internet" | קבצים חסומים כ"הורדו מהאינטרנט" | Folder |
| `sec-motw-unblock` | CHANGE | Unblock files in a folder (only ones you trust) | שחרור חסימה של קבצים בתיקייה (רק קבצים בטוחים) | Folder |
| `sec-sandbox` | OPENS | Open a folder read-only in Windows Sandbox (no network) | פתיחת תיקייה לקריאה בלבד ב-Windows Sandbox (בלי רשת) | Folder |
| `sec-listeners` | READ | Apps listening on the network (unsigned flagged) | תוכנות שמאזינות לרשת (לא חתומות מסומנות) |  |
| `sec-block-app` | CHANGE | Block an app from the internet (in + out) | חסימת תוכנה מהאינטרנט (נכנס ויוצא) | ExePath |
| `sec-fw-profiles` | READ | Firewall profiles and Domain-only allow rules | פרופילי חומת אש וכללים לתחום בלבד |  |
| `sec-lockdown-on` | CHANGE | Kiosk / exam lockdown: block all outbound except a list | נעילת קיוסק/מבחן: חסימת כל היציאה חוץ מרשימה | AllowPrograms |
| `sec-lockdown-off` | CHANGE | Undo kiosk / exam lockdown | ביטול נעילת קיוסק/מבחן |  |
| `sec-tech-footprints` | CHANGE | Clean technician footprints before handover | ניקוי עקבות טכנאי לפני מסירה |  |
| `sec-loaner-clean` | CHANGE | Loaner laptop sanitizer (Wi-Fi, recent files, Office sign-in) | ניקוי מחשב השאלה (‏Wi-Fi, קבצים אחרונים, כניסה ל-Office) |  |
| `sec-logon-timeline` | READ | Who used this PC: logons, RDP, lock/unlock timeline | מי השתמש במחשב: כניסות, ‏RDP, נעילה ושחרור |  |
| `sec-brute-force` | READ | Failed logon bursts (RDP/SMB brute force, event 4625) | ניסיונות כניסה כושלים (מתקפת RDP/SMB, אירוע 4625) |  |
| `sec-block-ip` | CHANGE | Block an attacking IP in the firewall | חסימת כתובת תוקפת בחומת האש | IP |
| `sec-eventlog-size` | READ | Event log sizes and retention | גודל יומני אירועים ושמירה |  |
| `sec-eventlog-grow` | CHANGE | Grow event logs for forensics (Security 512 MB, others 128 MB) | הגדלת יומני אירועים לחקירה |  |
| `sec-usb-history` | READ | USB storage history (every drive ever connected) | היסטוריית התקני USB (כל כונן שחובר) |  |
| `sec-incident-snapshot` | READ | Incident response snapshot (processes, connections, DNS, new files) | תמונת מצב לאירוע אבטחה (תהליכים, חיבורים, DNS, קבצים חדשים) |  |
| `sec-isolate` | CHANGE | Isolate this PC from the network (all adapters off) | בידוד המחשב מהרשת (כיבוי כל הכרטיסים) |  |
| `sec-isolate-off` | CHANGE | Reconnect after isolation | חיבור מחדש אחרי בידוד |  |
| `sec-drivers-byovd` | READ | Loaded drivers: unsigned and known-vulnerable (BYOVD) | דרייברים טעונים: לא חתומים ופגיעים ידועים |  |
| `sec-verifier-on` | CHANGE | Driver Verifier on 3rd-party drivers (auto-off after 2 boots) | Driver Verifier על דרייברים חיצוניים (כיבוי אוטומטי אחרי 2 אתחולים) |  |
| `sec-verifier-off` | CHANGE | Turn Driver Verifier off now | כיבוי Driver Verifier מיד |  |
| `sec-password-gen` | READ ⚠️ | Generate easy-to-read strong passwords | יצירת סיסמאות חזקות וקלות לקריאה |  |
| `sec-wifi-key` | READ ⚠️ | Show the saved Wi-Fi password of the current network (+ QR text) | הצגת סיסמת ה-Wi-Fi השמורה של הרשת הנוכחית (וטקסט QR) |  |
| `sec-kerberos` | READ | Kerberos tickets and Entra PRT | כרטיסי Kerberos ו-PRT של Entra |  |
| `sec-kerberos-purge` | CHANGE | Purge Kerberos tickets + gpupdate (new group rights now) | ניקוי כרטיסי Kerberos ו-gpupdate (הרשאות קבוצה חדשות מיד) |  |
| `sec-cmdkey` | READ | Saved Windows credentials (mapped drives, Office, RDP) | פרטי התחברות שמורים (כוננים, ‏Office, ‏RDP) |  |
| `sec-cmdkey-delete` | CHANGE | Delete one saved credential | מחיקת פרט התחברות שמור | Target |
| `sec-smartcard` | READ | Smart card / USB e-token readers | קוראי כרטיס חכם ו-eToken |  |
| `sec-trust` | READ | Domain trust relationship check | בדיקת יחסי אמון עם הדומיין |  |
| `sec-trust-repair` | CHANGE | Repair broken domain trust without rejoining | תיקון יחסי אמון עם הדומיין בלי הצטרפות מחדש |  |
| `sec-ps-policy` | READ | PowerShell execution policy and language mode | מדיניות הרצת PowerShell ומצב שפה |  |
| `sec-ad-user` | READ | Domain user status (password, lockout, groups) without RSAT | מצב משתמש בדומיין (סיסמה, נעילה, קבוצות) בלי RSAT | User |
| `sec-gpresult` | READ | Applied Group Policy (gpresult) and failures | מדיניות קבוצה שהוחלה (gpresult) ותקלות |  |
| `sec-gpupdate` | CHANGE | gpupdate /force | רענון מדיניות קבוצה (gpupdate) |  |
| `sec-dsreg` | READ | Entra ID / hybrid join and Intune enrollment health | בריאות הצטרפות ל-Entra ID ורישום Intune |  |
| `sec-autopilot-hash` | READ | Export Windows Autopilot hardware hash (CSV) | ייצוא Hardware Hash של Autopilot ‏(CSV) |  |
| `sec-intune` | READ | Intune Management Extension log errors | שגיאות ביומן Intune Management Extension |  |
| `sec-intune-sync` | CHANGE | Force Intune sync now | סנכרון Intune מיידי |  |
| `sec-mdm-presale` | READ | Pre-sale check: MDM / Autopilot / Computrace locks | בדיקה לפני מכירה: נעילות MDM, ‏Autopilot, ‏Computrace |  |
| `sec-sid` | READ | Machine SID (cloned image check) | SID של המחשב (בדיקת שכפול) |  |
| `sec-policy-export` | READ | Export local security policy and policy registry (backup) | ייצוא מדיניות אבטחה מקומית (גיבוי) |  |

<a id="storage"></a>
## Storage & disks / אחסון ודיסקים

| Id | Mode | English | עברית | Parameters |
|---|---|---|---|---|
| `sto-smart` | READ | SSD/HDD health: wear, errors, temperature, power-on hours | בריאות SSD/HDD: בלאי, שגיאות, טמפרטורה, שעות פעולה |  |
| `sto-pcie-link` | READ | PCIe link speed and width (NVMe/GPU stuck at x1 or Gen1) | מהירות ורוחב PCIe ‏(NVMe/GPU שתקוע על x1) |  |
| `sto-latency` | READ | Disk latency and queue (prove a dying disk, 10 s) | השהיית דיסק ותור (הוכחת דיסק גוסס, 10 שניות) |  |
| `sto-io-hogs` | READ | Top disk I/O processes right now | התהליכים שמעמיסים על הדיסק עכשיו |  |
| `sto-lower-priority` | CHANGE | Lower priority of a hog process | הורדת עדיפות של תהליך מעמיס | ProcessName |
| `sto-bloat` | READ | Hidden space hogs (hiberfil, shadows, Windows.old, caches, VHDX) | זוללי מקום נסתרים (‏hiberfil, צללים, ‏Windows.old, מטמונים, VHDX) |  |
| `sto-reclaim` | CHANGE | Safe space reclaim pipeline (reports GB freed per step) | שחרור מקום בטוח בשלבים (כמה GB כל שלב) |  |
| `sto-hibernate-off` | CHANGE | Turn off hibernation (deletes hiberfil.sys) | כיבוי מצב שינה עמוקה (מוחק hiberfil.sys) |  |
| `sto-windows-old` | READ | Rollback window and Windows.old | חלון החזרה לגרסה קודמת ו-Windows.old |  |
| `sto-windows-old-extend` | CHANGE | Extend rollback window to 30 days | הארכת חלון ההחזרה ל-30 יום |  |
| `sto-windows-old-remove` | CHANGE | Remove Windows.old (no rollback after this) | מחיקת Windows.old (אין חזרה אחרי זה) |  |
| `sto-treemap` | READ | Biggest folders and files (treemap list) | התיקיות והקבצים הגדולים ביותר | Path |
| `sto-dupes` | READ | Duplicate files (SHA-256) | קבצים כפולים (‏SHA-256) | Path |
| `sto-trim` | READ | SSD TRIM status | מצב TRIM ב-SSD |  |
| `sto-trim-fix` | CHANGE | Enable TRIM and re-trim SSD volumes now | הפעלת TRIM והרצת ReTrim עכשיו |  |
| `sto-partitions` | READ | Partition map (GPT/MBR, EFI, recovery, 4K alignment, BitLocker) | מפת מחיצות (‏GPT/MBR, ‏EFI, שחזור, יישור 4K, ‏BitLocker) |  |
| `sto-esp` | READ | EFI partition free space and contents | מקום פנוי ותוכן מחיצת EFI |  |
| `sto-esp-fonts` | CHANGE | Free EFI space: remove boot fonts (safe, Microsoft method) | פינוי מקום ב-EFI: הסרת גופני אתחול (שיטת Microsoft) |  |
| `sto-bcd` | READ | Boot entries (BCD) and UEFI firmware boot order | רשומות אתחול (BCD) וסדר אתחול UEFI |  |
| `sto-bootnext` | CHANGE | Boot once into a firmware entry (USB / PXE) next restart | אתחול חד-פעמי לרשומת קושחה (‏USB/PXE) בהפעלה הבאה | EntryId |
| `sto-bcd-backup` | READ | Back up the BCD store | גיבוי מאגר האתחול (BCD) |  |
| `sto-bcdboot` | CHANGE | Rebuild boot files on the EFI partition (bcdboot) | בנייה מחדש של קבצי האתחול (bcdboot) |  |
| `sto-mbr2gpt` | READ | MBR to GPT readiness (validate only) | מוכנות להמרת MBR ל-GPT (בדיקה בלבד) |  |
| `sto-mbr2gpt-convert` | CHANGE | Convert boot disk MBR to GPT (keeps data) | המרת דיסק האתחול מ-MBR ל-GPT (שומר נתונים) |  |
| `sto-winre` | READ | Recovery environment (WinRE) and recovery partition size | סביבת השחזור (WinRE) וגודל מחיצת השחזור |  |
| `sto-winre-enable` | CHANGE | Enable WinRE (restore Winre.wim from an ISO if missing) | הפעלת WinRE (שחזור Winre.wim מ-ISO אם חסר) |  |
| `sto-winre-resize` | CHANGE | Grow the recovery partition by 250 MB (Microsoft KB5028997 method) | הגדלת מחיצת השחזור ב-250MB (שיטת KB5028997) |  |
| `sto-vss` | READ | Shadow copies, shadow storage and VSS writers | עותקי צל, אחסון צל וכותבי VSS |  |
| `sto-vss-fix` | CHANGE | Restart VSS-related services (fix failed writers) | הפעלה מחדש של שירותי VSS (תיקון כותבים) |  |
| `sto-vss-mount` | CHANGE | Open a shadow copy as a folder (file time machine) | פתיחת עותק צל כתיקייה (מכונת זמן לקבצים) | ShadowId |
| `sto-vss-size` | CHANGE | Set shadow storage limit for C: (restore points space) | הגדרת מקום לעותקי צל ב-C: (נקודות שחזור) | Percent |
| `sto-vss-schedule` | CHANGE | Previous Versions: snapshots at 08:00 and 13:00 daily | גרסאות קודמות: צילום ב-08:00 וב-13:00 כל יום |  |
| `sto-dirty` | READ | Dirty bit, boot-time CHKDSK loop and last CHKDSK result | סימון "מלוכלך", לולאת CHKDSK ותוצאת CHKDSK אחרונה |  |
| `sto-chkdsk-scan` | CHANGE | Online CHKDSK scan (+ spot fix) | סריקת CHKDSK בזמן עבודה (ותיקון נקודתי) | Drive |
| `sto-chkdsk-boot` | CHANGE | Schedule full CHKDSK /f at next boot | תזמון CHKDSK /f מלא באתחול הבא | Drive |
| `sto-chkdsk-loop-fix` | CHANGE | Stop endless boot-time CHKDSK | עצירת CHKDSK שרץ בכל אתחול |  |
| `sto-sfc-verify` | READ | Read-only integrity check (SFC verify, DISM CheckHealth, CBS unrepairable) | בדיקת שלמות לקריאה בלבד (SFC, ‏DISM, קבצים שלא תוקנו) |  |
| `sto-dism-source` | CHANGE | DISM RestoreHealth from a mounted ISO, then SFC | DISM RestoreHealth ממקור ISO מחובר ואז SFC |  |
| `sto-write-protect` | READ | Write-protected disk / USB check | בדיקת דיסק או USB מוגן מכתיבה |  |
| `sto-write-protect-clear` | CHANGE | Clear write protection on a disk | הסרת הגנת כתיבה מדיסק | DiskNumber |
| `sto-format-usb` | CHANGE | Format a USB drive (FAT32 / exFAT / NTFS) - erases it | פרמוט כונן USB ‏(FAT32/exFAT/NTFS) - מוחק הכל | DriveLetter,FileSystem,Label |
| `sto-bitlocker-to-go` | CHANGE ⚠️ | Encrypt a USB drive with a password (BitLocker To Go) | הצפנת כונן USB בסיסמה (BitLocker To Go) | DriveLetter,Password |
| `sto-takeown` | CHANGE | Take ownership and reset permissions on a rescued folder | לקיחת בעלות ואיפוס הרשאות לתיקייה משוחזרת | Path |
| `sto-longpaths` | READ | Long paths (>260) and broken junctions before migration | נתיבים ארוכים (מעל 260) וקיצורי NTFS שבורים לפני העברה | Path |
| `sto-longpaths-on` | CHANGE | Enable long paths in Windows | הפעלת נתיבים ארוכים ב-Windows |  |
| `sto-storage-spaces` | READ | Storage Spaces pools and virtual disks (degraded mirrors) | מאגרי Storage Spaces ודיסקים וירטואליים |  |
| `sto-image-mount` | CHANGE | Mount a VHDX / VHD / ISO read-only | חיבור VHDX/VHD/ISO לקריאה בלבד | ImagePath |
| `sto-image-unmount` | CHANGE | Dismount a mounted image | ניתוק קובץ תמונה מחובר | ImagePath |
| `sto-vhdx-compact` | CHANGE | Compact WSL2 / Docker virtual disks | דחיסת דיסקים וירטואליים של WSL2 ו-Docker |  |
| `sto-driverstore` | READ | Old driver versions in DriverStore (reclaimable) | גרסאות דרייבר ישנות ב-DriverStore (אפשר לפנות) |  |
| `sto-driverstore-prune` | CHANGE | Delete superseded driver packages (keeps newest 2) | מחיקת חבילות דרייבר ישנות (שומר את 2 החדשות) |  |
| `sto-winsxs` | READ | WinSxS real size vs reclaimable | הגודל האמיתי של WinSxS ומה אפשר לפנות |  |
| `sto-winsxs-resetbase` | CHANGE | Deep component cleanup (ResetBase - updates cannot be uninstalled) | ניקוי רכיבים עמוק (‏ResetBase - אי אפשר להסיר עדכונים) |  |
| `sto-storage-sense` | CHANGE | Storage Sense: temp > 7 days, Recycle Bin > 14 days, keep Downloads | חוש אחסון: זמניים מעל 7 ימים, סל מחזור מעל 14, בלי הורדות |  |
| `sto-wipe-free` | CHANGE | Wipe free space + data destruction certificate | מחיקת שטח פנוי ותעודת השמדת מידע | Drive |
| `sto-robocopy` | CHANGE | Fast multithreaded copy / dying-drive rescue (robocopy) | העתקה מהירה מרובת תהליכים / הצלת דיסק גוסס | Source,Destination |
| `sto-move-userfolders` | CHANGE | Move Desktop/Documents/Downloads/Pictures/Videos to another drive | העברת שולחן עבודה, מסמכים, הורדות, תמונות וסרטונים לכונן אחר | TargetRoot |
| `sto-raid-ahci` | CHANGE | Prepare RAID/RST <-> AHCI switch (no 0x7B) | הכנה להחלפה בין RAID/RST ל-AHCI (בלי 0x7B) |  |
| `sto-ntfs-health` | READ | NTFS health: dirty bit, MFT size, USN journal, NTFS corruption events | בריאות NTFS: ביט מלוכלך, גודל MFT, יומן USN ואירועי שחיתות | Drive |

<a id="hardware"></a>
## Hardware & power / חומרה וחשמל

| Id | Mode | English | עברית | Parameters |
|---|---|---|---|---|
| `hw-temps` | READ | Temperatures and thermal throttling now | טמפרטורות והאטה תרמית עכשיו |  |
| `hw-thermal-test` | READ | 60 s CPU load test: idle, peak and cool-down temperature | בדיקת עומס 60 שניות: טמפרטורה במנוחה, בשיא ובקירור |  |
| `hw-bench` | READ | 15 s micro-benchmark (CPU single/multi, RAM, disk 4K) | בנצ'מרק קצר של 15 שניות (מעבד, זיכרון, דיסק 4K) |  |
| `hw-battery` | READ | Battery health, wear, cycles, charge rate and trend | בריאות סוללה: בלאי, מחזורים, קצב טעינה ומגמה |  |
| `hw-sleep` | READ | Sleep / battery drain detective (requests, wake timers, last wake) | בלש שינה וריקון סוללה (בקשות, טיימרים, השכמה אחרונה) |  |
| `hw-wake-off` | CHANGE | Stop a device from waking the PC | מניעת השכמת המחשב על ידי התקן | DeviceName |
| `hw-waketimers-off` | CHANGE | Disable wake timers and maintenance wake-up | כיבוי טיימרי השכמה והשכמה לתחזוקה |  |
| `hw-energy` | READ | Energy efficiency report summary (10 s) | סיכום דוח יעילות אנרגיה (10 שניות) |  |
| `hw-usb-tree` | READ | USB devices, controllers and slow (USB 2) links | התקני USB, בקרים וחיבורים איטיים (USB 2) |  |
| `hw-usb-reset` | CHANGE | Reset failed USB devices and root hubs (no reboot) | איפוס התקני USB תקועים ו-Root Hubs (בלי אתחול) |  |
| `hw-ghost` | READ | Ghost devices (disconnected NICs, COM ports, monitors, audio) | התקני רפאים (כרטיסי רשת, ‏COM, מסכים ושמע מנותקים) |  |
| `hw-ghost-remove` | CHANGE | Remove ghost devices of a class (Net, Ports, Monitor...) | הסרת התקני רפאים מסוג מסוים | Class |
| `hw-pnp-errors` | READ | Device Manager errors decoded (Code 10, 28, 43, 52...) | שגיאות מנהל ההתקנים בהסבר (קוד 10, 28, 43, 52...) |  |
| `hw-pnp-bounce` | CHANGE | Disable and re-enable one device | כיבוי והפעלה מחדש של התקן | InstanceId |
| `hw-gaming` | READ | Gaming sanity: RAM speed (XMP), refresh rate, HAGS, Game Mode | בדיקת גיימינג: מהירות זיכרון (XMP), קצב רענון, HAGS |  |
| `hw-display` | READ | Display lab: monitors (EDID), MPO, TDR, HAGS, DPI | מעבדת תצוגה: מסכים (EDID), ‏MPO, ‏TDR, ‏HAGS, ‏DPI |  |
| `hw-mpo-off` | CHANGE | Disable MPO (flicker / black screen fix) | כיבוי MPO (תיקון הבהובים ומסך שחור) |  |
| `hw-mpo-on` | CHANGE | Re-enable MPO | הפעלה מחדש של MPO |  |
| `hw-tdr` | CHANGE | Set GPU timeout (TdrDelay) for 0x116 crashes | הגדרת זמן המתנה לכרטיס מסך (TdrDelay) לקריסות 0x116 | Seconds |
| `hw-hags` | CHANGE | Toggle hardware-accelerated GPU scheduling | הפעלה/כיבוי תזמון GPU בחומרה (HAGS) | OnOff |
| `hw-display-reset` | CHANGE | Reset stuck monitor layout cache (HDMI/projector not detected) | איפוס זיכרון סידור מסכים (HDMI/מקרן לא מזוהה) |  |
| `hw-display-backup` | READ | Back up the multi-monitor layout | גיבוי סידור המסכים |  |
| `hw-display-restore` | CHANGE | Restore a saved monitor layout | שחזור סידור מסכים שמור | Folder |
| `hw-dpi-app` | CHANGE | Fix a blurry app on 4K / mixed DPI | תיקון תוכנה מטושטשת במסך 4K | ExePath |
| `hw-ddu-pipeline` | CHANGE | Clean GPU driver reinstall: Safe Mode + DDU | התקנה נקייה של דרייבר מסך: מצב בטוח ו-DDU |  |
| `hw-whea` | READ | Hardware errors (WHEA: RAM, CPU cache, PCIe) | שגיאות חומרה (WHEA: זיכרון, מטמון מעבד, PCIe) |  |
| `hw-memtest` | CHANGE | Schedule Windows Memory Diagnostic at next restart | תזמון בדיקת זיכרון של Windows באתחול הבא |  |
| `hw-rma` | READ | Warranty / RMA evidence report | דוח ראיות לאחריות / RMA |  |
| `hw-cmos` | READ | Dying CMOS battery check (clock resets) | בדיקת סוללת CMOS חלשה (איפוס שעון) |  |
| `hw-ups` | READ | UPS (USB) status and shutdown settings | מצב אל-פסק (USB) והגדרות כיבוי |  |
| `hw-touch-off` | CHANGE | Disable touch screen (cracked screen ghost touches) | כיבוי מסך מגע (מגעי רפאים במסך סדוק) |  |
| `hw-touch-on` | CHANGE | Re-enable touch screen | הפעלה מחדש של מסך המגע |  |
| `hw-touchpad` | READ | Touchpad / touchscreen / pen (I2C HID) check | בדיקת משטח מגע, מסך מגע ועט (I2C HID) |  |
| `hw-audio` | READ | Audio and Bluetooth headset doctor (HFP vs A2DP, endpoints, enhancements) | רופא שמע ואוזניות Bluetooth ‏(HFP מול A2DP, התקנים, שיפורים) |  |
| `hw-hfp-off` | CHANGE | Disable Bluetooth Hands-Free endpoints (keep stereo quality) | כיבוי מצב Hands-Free ב-Bluetooth (שמירה על איכות סטריאו) |  |
| `hw-hfp-on` | CHANGE | Re-enable Bluetooth Hands-Free endpoints | הפעלה מחדש של Hands-Free ב-Bluetooth |  |
| `hw-audio-reset` | CHANGE | Restart the audio stack | הפעלה מחדש של מערכת השמע |  |
| `hw-bt-reset` | CHANGE | Reset Bluetooth stack (service + radio) | איפוס Bluetooth (שירות ורדיו) |  |
| `hw-webcam` | READ | Camera / mic privacy: global switches and which apps used them | פרטיות מצלמה ומיקרופון: מתגים ואילו תוכנות השתמשו |  |
| `hw-camera-allow` | CHANGE | Allow camera and microphone (desktop apps too) | מתן גישה למצלמה ולמיקרופון (גם לתוכנות שולחניות) |  |
| `hw-dock` | READ | Dock / USB-C / Thunderbolt check | בדיקת תחנת עגינה, ‏USB-C ו-Thunderbolt |  |
| `hw-usb-suspend-off` | CHANGE | Disable USB selective suspend + USB power saving (dropouts) | כיבוי השהיה סלקטיבית ב-USB וחיסכון חשמל (ניתוקים) |  |
| `hw-lid` | CHANGE | Lid close action on AC (nothing / sleep / hibernate / shutdown) | מה קורה בסגירת מכסה בחשמל (כלום/שינה/תרדמה/כיבוי) | Action |
| `hw-cooling` | CHANGE | Cooling policy and max CPU state (quiet / cool laptop) | מדיניות קירור ומקסימום מעבד (מחשב שקט וקריר) | Mode |
| `hw-power-plans` | READ | Power plans and active overlay | תוכניות צריכת חשמל |  |
| `hw-ultimate-plan` | CHANGE | Add Ultimate Performance plan | הוספת תוכנית Ultimate Performance |  |
| `hw-com` | READ | COM / serial ports and USB-serial adapters | יציאות COM וממירי USB לטורי |  |
| `hw-com-renumber` | CHANGE | Change the COM number of a serial device | שינוי מספר COM של התקן טורי | InstanceId,Port |
| `hw-bios` | READ | BIOS / UEFI info: version, mode, Secure Boot, VT-x, age | מידע BIOS/UEFI: גרסה, מצב, ‏Secure Boot, וירטואליזציה |  |
| `hw-oem-tools` | READ | OEM update tools on this PC (Dell / Lenovo / HP) | כלי עדכון של יצרן המחשב (Dell/Lenovo/HP) |  |
| `hw-oem-scan` | CHANGE | Run the OEM tool: scan and apply driver/BIOS updates | הרצת כלי היצרן: סריקה והתקנת עדכוני דרייבר ו-BIOS |  |
| `hw-oem-bios-settings` | READ | Read BIOS settings via OEM WMI (Dell / Lenovo / HP) | קריאת הגדרות BIOS דרך WMI של היצרן |  |
| `hw-snapshot` | READ | Hardware snapshot (save) for later diff | צילום מצב חומרה (שמירה) להשוואה בהמשך |  |
| `hw-snapshot-diff` | READ | Compare hardware with the saved snapshot (swapped parts) | השוואת חומרה לצילום שמור (רכיבים שהוחלפו) | SnapshotFile |
| `hw-sticker` | READ | Asset sticker / spec label (HTML, printable, with QR text) | מדבקת ציוד / מפרט להדפסה (HTML עם טקסט QR) |  |
| `hw-spec-cert` | READ | Spec certificate for sale / pre-purchase check | תעודת מפרט למכירה / בדיקה לפני קנייה |  |
| `hw-dpc` | READ | DPC / interrupt latency (audio crackle, stutter) 10 s | השהיית DPC ופסיקות (קרקושים, גמגום) 10 שניות |  |
| `hw-leaks` | READ | Memory, handle and GDI leak hunt | איתור דליפות זיכרון, ‏Handles ו-GDI |  |
| `hw-pagefile` | READ | Page file and crash dump settings | קובץ החלפה והגדרות Crash Dump |  |
| `hw-dumps-on` | CHANGE | Make sure BSODs leave dumps (auto page file, small+auto dump) | וידוא שמסכים כחולים שומרים Dump (קובץ החלפה אוטומטי) |  |
| `hw-vbs` | READ | VBS / Memory integrity / Hyper-V (performance and anti-cheat) | VBS, שלמות זיכרון ו-Hyper-V (ביצועים ומשחקים) |  |
| `hw-hvci` | CHANGE | Memory integrity (HVCI) on or off | הפעלה/כיבוי שלמות זיכרון (HVCI) | OnOff |
| `hw-faststartup` | READ | Fast Startup state (and real uptime) | מצב הפעלה מהירה (וזמן פעולה אמיתי) |  |
| `hw-faststartup-off` | CHANGE | Turn Fast Startup off (dual boot, driver updates, Wake-on-LAN) | כיבוי הפעלה מהירה (Dual boot, עדכוני דרייברים, WoL) |  |
| `hw-qc-screen` | OPENS | Dead pixel / backlight test (full-screen colors) | בדיקת פיקסלים מתים ותאורה (צבעים במסך מלא) |  |
| `hw-qc-keys` | OPENS | Keyboard tester (every key lights up) | בודק מקלדת (כל מקש נדלק) |  |
| `hw-qc-checklist` | READ | Refurb QC checklist (auto checks + manual list) | רשימת בדיקות איכות למחשב משופץ |  |
| `hw-ram-slots` | READ | RAM slots: population, dual channel, rated vs running speed, mixed modules | זיכרון: חריצים, ערוץ כפול, מהירות מדורגת מול בפועל, מודולים מעורבים |  |
| `hw-frameserver-restart` | CHANGE | Restart the camera Frame Server (camera not found 0xA00F4244) | הפעלה מחדש של שירות המצלמה (מצלמה לא נמצאה 0xA00F4244) |  |
| `hw-svchost-top` | READ | Busy svchost split into services (CPU, disk I/O) and storage interrupt mode | פירוק svchost עמוס לשירותים (מעבד, דיסק) ומצב פסיקות האחסון |  |

<a id="system"></a>
## Windows & shell / Windows ומעטפת

| Id | Mode | English | עברית | Parameters |
|---|---|---|---|---|
| `sys-reboots` | READ | Last reboots and why (clean, crash, power loss, update) | אתחולים אחרונים ולמה (רגיל, קריסה, חשמל, עדכון) |  |
| `sys-timeline` | READ | Correlated incident timeline (events grouped within 5 minutes) | ציר זמן של תקלות (אירועים מקובצים בטווח 5 דקות) | Hours |
| `sys-event-explain` | READ | Explain an event ID (ignore vs critical) | הסבר מספר אירוע (להתעלם או קריטי) | EventId |
| `sys-event-tail` | READ | Events from the last minutes (live check while reproducing) | אירועים מהדקות האחרונות (בדיקה בזמן שחזור תקלה) | Minutes |
| `sys-boot-perf` | READ | Boot performance (boot time, slow drivers, services, apps) | ביצועי אתחול (זמן אתחול, דרייברים, שירותים ותוכנות איטיים) |  |
| `sys-reliability` | READ | Reliability history (stability index and failures) | היסטוריית אמינות (מדד יציבות ותקלות) |  |
| `sys-shell-reset` | CHANGE | Soft reset Explorer, Start, taskbar and search host | איפוס רך של סייר, תפריט התחל, שורת משימות וחיפוש |  |
| `sys-shellex` | READ | Right-click / preview extensions (non-Microsoft, slow menus) | הרחבות קליק ימני ותצוגה מקדימה (לא של Microsoft) |  |
| `sys-shellex-block` | CHANGE | Block one shell extension (fix freezing right-click) | חסימת הרחבת מעטפת (תיקון קליק ימני תקוע) | CLSID |
| `sys-shellex-unblock` | CHANGE | Unblock a shell extension | ביטול חסימת הרחבת מעטפת | CLSID |
| `sys-preview-fix` | CHANGE | Fix PDF/Office preview pane (prevhost crashes, blocked files) | תיקון חלונית תצוגה מקדימה של PDF/Office |  |
| `sys-icon-cache` | CHANGE | Rebuild icon and thumbnail cache | בנייה מחדש של מטמון סמלים ותמונות ממוזערות |  |
| `sys-tray-reset` | CHANGE | Clear stale tray icons and notification flood | ניקוי סמלי מגש ישנים והצפת התראות |  |
| `sys-notifications` | READ | Which apps send the most notifications | אילו תוכנות שולחות הכי הרבה התראות |  |
| `sys-search` | READ | Windows Search / indexer health | בריאות חיפוש Windows והאינדקס |  |
| `sys-search-rebuild` | CHANGE | Rebuild the search index | בנייה מחדש של אינדקס החיפוש |  |
| `sys-start-reregister` | CHANGE | Re-register Start menu, Settings and shell apps | רישום מחדש של תפריט התחל, הגדרות ואפליקציות מעטפת |  |
| `sys-lockscreen-reset` | CHANGE | Fix frozen lock screen / Spotlight images | תיקון מסך נעילה תקוע ותמונות Spotlight |  |
| `sys-store` | READ | Microsoft Store, App Installer and AppX dependencies | Microsoft Store, ‏App Installer ותלויות AppX |  |
| `sys-store-reset` | CHANGE | Reset Microsoft Store and re-register it | איפוס Microsoft Store ורישום מחדש |  |
| `sys-codecs` | READ | Media codecs (HEVC, HEIF, AV1, WebP) and Photos/Media Player | קודקים (HEVC, HEIF, AV1, WebP) ותמונות/נגן מדיה |  |
| `sys-assoc` | READ | Broken file associations (.exe, .lnk, .bat, .ps1, .reg) | שיוכי קבצים שבורים (‏exe, lnk, bat, ps1, reg) |  |
| `sys-assoc-fix` | CHANGE | Restore .exe/.lnk/.bat/.cmd/.reg/.msi associations | שחזור שיוכים של exe/lnk/bat/cmd/reg/msi |  |
| `sys-userchoice-reset` | CHANGE | Reset a stuck default app (UserChoice hash lock) | איפוס אפליקציית ברירת מחדל תקועה (נעילת UserChoice) | Extension |
| `sys-fonts` | READ | Fonts: broken registrations, font cache, ClearType | גופנים: רישומים שבורים, מטמון גופנים, ClearType |  |
| `sys-fontcache-reset` | CHANGE | Rebuild font cache and turn ClearType on | בנייה מחדש של מטמון גופנים והפעלת ClearType |  |
| `sys-locale` | READ | Language, region, Hebrew/encoding (non-Unicode, UTF-8 beta, keyboards) | שפה, אזור, עברית וקידוד (לא-Unicode, ‏UTF-8, מקלדות) |  |
| `sys-locale-hebrew` | CHANGE | Hebrew business setup (system locale he-IL, UTF-8 beta off, Hebrew keyboard, Israel region) | הגדרת עברית לעסק (אזור he-IL, כיבוי UTF-8, מקלדת עברית, ישראל) |  |
| `sys-locale-copy-welcome` | CHANGE | Copy language settings to Welcome screen and new users | העתקת הגדרות שפה למסך הפתיחה ולמשתמשים חדשים |  |
| `sys-ctfmon-fix` | CHANGE | Fix language switching and Win+V (ctfmon, TextInputHost) | תיקון החלפת שפה ו-Win+V ‏(ctfmon, ‏TextInputHost) |  |
| `sys-path` | READ | PATH doctor (missing folders, duplicates, length, shadowed tools) | בדיקת PATH (תיקיות חסרות, כפילויות, אורך, כלים מוסתרים) |  |
| `sys-path-clean` | CHANGE | Remove missing and duplicate PATH entries (backup first) | הסרת רשומות PATH חסרות וכפולות (עם גיבוי) |  |
| `sys-services` | READ | Services: stopped auto-start, wrong start type, missing binaries | שירותים: אוטומטיים שעצרו, סוג הפעלה שגוי, קבצים חסרים |  |
| `sys-services-defaults` | CHANGE | Restore core services to Windows defaults (undo debloaters) | החזרת שירותי ליבה לברירת מחדל (ביטול "מנקים") |  |
| `sys-service-deps` | READ | Service dependency tree (what it needs and what needs it) | עץ תלויות של שירות | Service |
| `sys-orphans` | READ | Orphaned scheduled tasks (missing program) | משימות מתוזמנות יתומות (תוכנה חסרה) |  |
| `sys-orphans-remove` | CHANGE | Delete orphaned non-Microsoft tasks and services | מחיקת משימות ושירותים יתומים (לא של Microsoft) |  |
| `sys-service-recovery` | CHANGE | Auto-restart a business service when it crashes | הפעלה מחדש אוטומטית של שירות עסקי כשהוא קורס | Service |
| `sys-tasks-timeline` | READ | 24-hour scheduled task timeline (overlaps at the same hour) | ציר זמן של משימות מתוזמנות ב-24 שעות (חפיפות) |  |
| `sys-startup-stagger` | CHANGE | Delay one startup app by 2 minutes (move to a task) | השהיית תוכנת הפעלה ב-2 דקות (העברה למשימה) | Name |
| `sys-win11-polish` | CHANGE | Win11 polish: classic right-click, no widgets/chat/ads, left taskbar option off | ליטוש Windows 11: תפריט קליק ימני קלאסי, בלי ווידג'טים ופרסומות |  |
| `sys-win11-polish-undo` | CHANGE | Undo Win11 polish (modern menu, widgets back) | ביטול ליטוש Windows 11 |  |
| `sys-senior` | CHANGE | Senior / accessibility preset (bigger text, cursor, no transparency) | הגדרות לגיל השלישי ונגישות (טקסט וסמן גדולים) |  |
| `sys-special-folders` | READ | Where user folders really point (OneDrive, other drive, broken) | לאן תיקיות המשתמש באמת מפנות (OneDrive, כונן אחר, שבור) |  |
| `sys-special-folders-default` | CHANGE | Point user folders back to C:\Users\<you> (after OneDrive unlink) | החזרת תיקיות המשתמש ל-C:\Users (אחרי ניתוק OneDrive) |  |
| `sys-dead-shortcuts` | READ | Dead shortcuts and UNC links that freeze the desktop | קיצורי דרך מתים וקישורי רשת שמקפיאים את שולחן העבודה |  |
| `sys-dead-shortcuts-clean` | CHANGE | Move dead shortcuts to a backup folder | העברת קיצורי דרך מתים לתיקיית גיבוי |  |
| `sys-reg-bookmarks` | OPENS | Open Regedit at a key (bookmarks: Run, Uninstall, Policies, Services...) | פתיחת Regedit במפתח (סימניות: Run, ‏Uninstall, מדיניות, שירותים) | Key |
| `sys-reg-snapshot` | READ | Registry snapshot of a key (for before/after diff) | צילום מפתח רישום (להשוואה לפני/אחרי) | Key |
| `sys-hive-backup` | CHANGE | Raw hive backup before surgery (reg save SYSTEM/SOFTWARE/SAM/SECURITY/DEFAULT + NTUSER) | גיבוי Hives מלא לפני ניתוח (reg save) |  |
| `sys-safemode` | CHANGE | Boot into Safe Mode once (auto-returns to normal) | אתחול למצב בטוח פעם אחת (חוזר לרגיל לבד) | Network |
| `sys-safemode-clear` | CHANGE | Leave Safe Mode loop (clear safeboot flag) | יציאה מלולאת מצב בטוח |  |
| `sys-winre-boot` | CHANGE | Restart into Windows recovery (Advanced startup) now | אתחול מיידי לסביבת השחזור (הפעלה מתקדמת) |  |
| `sys-winre-menu` | CHANGE | Show a boot menu with Safe Mode entry for 10 s at every boot | תפריט אתחול עם מצב בטוח ל-10 שניות בכל הפעלה |  |
| `sys-wer-scrub` | CHANGE | Clear crash dumps and Windows Error Reporting queues (all users) | ניקוי Crash Dumps ותורי דיווח שגיאות (כל המשתמשים) |  |
| `sys-profiles` | READ | User profiles: size, last use, temp/.bak problems | פרופילי משתמש: גודל, שימוש אחרון, בעיות TEMP/.bak |  |
| `sys-profile-fix-bak` | CHANGE | Fix TEMP profile logon (.bak ProfileList key) | תיקון כניסה עם פרופיל זמני (מפתח .bak) | SID |
| `sys-profile-check-ntuser` | READ | Check a profile NTUSER.DAT (size, lock, loadable) | בדיקת NTUSER.DAT של פרופיל | ProfilePath |
| `sys-profile-remove-stale` | CHANGE | Delete user profiles not used for N days (Delprof-style) | מחיקת פרופילים שלא היו בשימוש N ימים | Days |
| `sys-hyperv` | READ | Hyper-V: VMs, checkpoints, AVHDX chains, integration services | Hyper-V: מכונות, נקודות ביקורת, שרשראות AVHDX |  |
| `sys-hyperv-merge` | CHANGE | Remove all checkpoints of a VM (merges AVHDX into the disk) | מחיקת כל נקודות הביקורת של מכונה (מיזוג AVHDX) | VMName |
| `sys-wsl` | READ | WSL2 doctor (distros, version, .wslconfig, DNS tunneling, LxssManager) | בדיקת WSL2 (הפצות, גרסה, ‏wslconfig, ‏DNS) |  |
| `sys-wslconfig` | CHANGE | Write a sane .wslconfig (memory cap, DNS tunneling, mirrored network, sparse VHD) | כתיבת ‏.wslconfig סביר (הגבלת זיכרון, ‏DNS, רשת mirrored) | MemoryGB |
| `sys-wsl-export` | CHANGE | Export (snapshot) a WSL distro to a .tar | ייצוא (צילום) הפצת WSL לקובץ tar | Distro |
| `sys-wsl-reset` | CHANGE | Restart WSL service stack (hung wsl.exe) | הפעלה מחדש של WSL (‏wsl.exe תקוע) |  |
| `sys-dev-setup` | CHANGE | Developer workstation: WSL + VM Platform + Developer Mode + Git/VS Code/Terminal via winget | עמדת מפתח: WSL, פלטפורמת VM, מצב מפתח, Git/VS Code/Terminal |  |
| `sys-terminal-setup` | CHANGE | Tech shell: PowerShell profile with useful aliases + Terminal default | מעטפת טכנאי: פרופיל PowerShell עם קיצורים |  |
| `sys-notes` | OPENS | Technician notes for this PC (Ctrl+N) | פתקי טכנאי למחשב הזה (Ctrl+N) |  |
| `sys-keep-awake-on` | CHANGE | Bench keep-awake: no sleep, no screen off, no lock (until undone) | מצב ספסל: בלי שינה, בלי כיבוי מסך, בלי נעילה |  |
| `sys-keep-awake-off` | CHANGE | Restore sleep / screen settings after bench work | החזרת הגדרות שינה ומסך אחרי עבודה |  |
| `sys-reboot-guard` | CHANGE | Block Windows Update auto-restart during bench work (active hours 8-2) | מניעת אתחול אוטומטי של Windows Update בזמן עבודה |  |
| `sys-file-lock` | READ | Which process locks this file (cannot delete / in use) | איזה תהליך נועל את הקובץ (לא ניתן למחוק) | Path |
| `sys-dumps` | READ | Analyze blue-screen dumps (stop code, faulting driver) | ניתוח קבצי מסך כחול (קוד עצירה, דרייבר אשם) | DumpFile |
| `sys-autologon` | CHANGE | Auto-logon for kiosk / lab PCs (password kept as an LSA secret, not in the registry) | כניסה אוטומטית לקיוסק או מחשב מעבדה (הסיסמה נשמרת כסוד LSA, לא ברג'יסטרי) | User,Password,Domain |
| `sys-autologon-off` | CHANGE | Turn auto-logon off and erase its saved password | כיבוי כניסה אוטומטית ומחיקת הסיסמה השמורה |  |
| `sys-delete-on-reboot` | CHANGE | Delete a locked file at the next restart | מחיקת קובץ נעול באתחול הבא | Path |

<a id="updates"></a>
## Updates & licensing / עדכונים ורישוי

| Id | Mode | English | עברית | Parameters |
|---|---|---|---|---|
| `upd-errors` | READ | Windows Update / upgrade error decoder (last failures + setuperr.log) | פענוח שגיאות Windows Update ושדרוג (כולל setuperr.log) |  |
| `upd-history` | READ | Update history (KBs installed, dates, failures) | היסטוריית עדכונים (KB, תאריכים, כשלונות) |  |
| `upd-uninstall-kb` | CHANGE | Uninstall an update by KB number | הסרת עדכון לפי מספר KB | KB |
| `upd-hide` | CHANGE | Hide an update so it does not reinstall | הסתרת עדכון כדי שלא יותקן שוב | KB |
| `upd-recent-drivers` | READ | Drivers installed in the last 30 days (rollback candidates) | דרייברים שהותקנו ב-30 הימים האחרונים (מועמדים להחזרה) |  |
| `upd-driver-rollback` | CHANGE | Roll back a recent driver (remove oemNN.inf package) | החזרת דרייבר אחרון (הסרת חבילת oemNN.inf) | PublishedName |
| `upd-block-driver-updates` | CHANGE | Stop Windows Update from installing drivers | מניעת התקנת דרייברים מ-Windows Update |  |
| `upd-ring` | READ | Update policy: target version, deferrals, paused, WSUS | מדיניות עדכונים: גרסת יעד, דחיות, השהיה, ‏WSUS |  |
| `upd-ring-pin` | CHANGE | Pin feature version (e.g. Windows 11 24H2) - stay until changed | נעילת גרסה (למשל Windows 11 24H2) עד שינוי | Product,Version |
| `upd-ring-clear` | CHANGE | Remove update pins, pauses and blocking policies (back to normal) | הסרת נעילות, השהיות וחסימות עדכון (חזרה לרגיל) |  |
| `upd-reset-deep` | CHANGE | Deep Windows Update reset (BITS queue, catroot2, SoftwareDistribution, DLLs) | איפוס עמוק של Windows Update (תור BITS, ‏catroot2, ‏SoftwareDistribution) |  |
| `upd-wsus-orphan` | READ | Dead WSUS server check (0x8024402c on home/ex-company PCs) | בדיקת שרת WSUS מת (0x8024402c) |  |
| `upd-wsus-remove` | CHANGE | Remove leftover WSUS settings (use Microsoft Update directly) | הסרת הגדרות WSUS שנשארו (עדכון ישיר מ-Microsoft) |  |
| `upd-susclientid` | READ | WSUS client ID (duplicates on cloned PCs) | מזהה לקוח WSUS (כפול במחשבים משוכפלים) |  |
| `upd-susclientid-reset` | CHANGE | Reset WSUS client ID (cloned PC) | איפוס מזהה לקוח WSUS (מחשב משוכפל) |  |
| `upd-scan-now` | CHANGE | Check for updates now (background) | בדיקת עדכונים עכשיו (ברקע) |  |
| `upd-do` | READ | Delivery Optimization: mode, cache, peers, bandwidth | אופטימיזציית מסירה: מצב, מטמון, עמיתים, רוחב פס |  |
| `upd-do-cap` | CHANGE | Cap update downloads (remote session saver) and LAN-only peers | הגבלת הורדות עדכונים (לחיבור מרוחק) ועמיתים ברשת בלבד | Percent |
| `upd-do-uncap` | CHANGE | Remove Delivery Optimization caps | הסרת הגבלות אופטימיזציית מסירה |  |
| `upd-bits-throttle` | CHANGE | Throttle BITS (all background downloads) during work hours | הגבלת BITS (כל ההורדות ברקע) בשעות עבודה | Kbps |
| `lic-status` | READ | Windows activation and license status (keys masked) | מצב הפעלה ורישיון Windows (מפתחות מוסתרים) |  |
| `lic-error` | READ | Explain an activation error code | הסבר קוד שגיאת הפעלה | Code |
| `lic-kms-clear` | CHANGE | Clear KMS host / leftover activators and re-activate | ניקוי שרת KMS / מפעילים לא חוקיים והפעלה מחדש |  |
| `lic-backup` | READ ⚠️ | License key harvester (Windows OA3/installed key, Office, apps) to a private file | איסוף מפתחות רישיון (Windows, ‏Office, תוכנות) לקובץ פרטי |  |
| `lic-upgrade-pro` | CHANGE | Upgrade Home to Pro (with your key, or generic key to switch then activate) | שדרוג Home ל-Pro (עם מפתח או מפתח גנרי) | Key |
| `upd-win11-ready` | READ | Windows 11 readiness (TPM, Secure Boot, CPU, RAM, disk, UEFI/GPT) | מוכנות ל-Windows 11 (‏TPM, ‏Secure Boot, מעבד, זיכרון, דיסק) |  |
| `upd-msu-install` | CHANGE | Install offline updates (.msu / .cab) from a folder in order | התקנת עדכונים לא מקוונים (.msu/.cab) מתיקייה לפי סדר | Folder |
| `upd-first-online` | CHANGE | Deferred first-time-online checklist (runs when internet appears) | רשימת משימות כשהאינטרנט חוזר (רץ אוטומטית) |  |
| `upd-defender-offline-sigs` | CHANGE | Update Defender from a staged mpam-fe.exe on the USB | עדכון Defender מקובץ mpam-fe.exe שעל ה-USB |  |
| `upd-m365-channel` | READ | Microsoft 365 / Office update channel and version | ערוץ ועדכון של Microsoft 365 / Office |  |
| `upd-m365-channel-set` | CHANGE | Switch Microsoft 365 channel (Current / MonthlyEnterprise / SemiAnnual) and update | החלפת ערוץ Microsoft 365 ועדכון | Channel |
| `upd-m365-rollback` | CHANGE | Roll back Microsoft 365 to a specific build | החזרת Microsoft 365 לגרסה מסוימת | Version |
| `upd-pending` | READ | Pending servicing locks: pending.xml, RebootPending, file renames, CBS sessions | נעילות שירות ממתינות: pending.xml, ‏RebootPending, שינויי שם ממתינים |  |

<a id="apps"></a>
## Apps & runtimes / תוכנות וסביבות ריצה

| Id | Mode | English | עברית | Parameters |
|---|---|---|---|---|
| `app-runtimes` | READ | Runtime doctor (VC++ 2005-2022, .NET Framework/Desktop, DirectX, Java, WebView2) | בדיקת רכיבי ריצה (VC++, ‏.NET, ‏DirectX, ‏Java, ‏WebView2) |  |
| `app-runtimes-install` | CHANGE | Install missing runtimes (VC++ AIO, .NET Desktop 8, DirectX, .NET 3.5) via winget / offline | התקנת רכיבי ריצה חסרים (VC++, ‏.NET, ‏DirectX) |  |
| `app-missing-dll` | READ | Why an app will not start: missing DLLs (PE import check) | למה תוכנה לא עולה: קבצי DLL חסרים (בדיקת ייבוא) | ExePath |
| `app-installer-type` | READ | Detect installer type and silent switches | זיהוי סוג מתקין ומתגים שקטים | File |
| `app-offline-checksums` | READ | Build / verify SHA-256 + signature manifest for OfflineApps and OfflineISOs | בניית ובדיקת מניפסט SHA-256 וחתימות ל-OfflineApps ו-OfflineISOs |  |
| `app-winget-pins` | READ | winget: upgrades available and pinned packages | winget: שדרוגים זמינים וחבילות נעולות |  |
| `app-winget-pin` | CHANGE | Pin a package (never auto-upgrade it) | נעילת חבילה (בלי שדרוג אוטומטי) | Id |
| `app-winget-unpin` | CHANGE | Unpin a package | ביטול נעילת חבילה | Id |
| `app-winget-upgrade-safe` | CHANGE | Upgrade all unpinned packages silently | שדרוג כל החבילות שלא נעולות בשקט |  |
| `app-winget-repair` | CHANGE | Repair winget (source index 0x8a15000f, reset sources, App Installer) | תיקון winget (מקור פגום, איפוס מקורות, App Installer) |  |
| `app-msi-busy` | READ | Windows Installer busy (1618), msiserver, pending installs | Windows Installer תפוס (1618) והתקנות ממתינות |  |
| `app-msi-unstick` | CHANGE | Unstick Windows Installer (kill msiexec, clear InProgress, re-register) | שחרור Windows Installer תקוע |  |
| `app-msi-sourcelist` | READ | MSI products whose install source is gone ("network resource unavailable") | מוצרי MSI שמקור ההתקנה שלהם נעלם |  |
| `app-msi-source-add` | CHANGE | Add a new source folder for an MSI product | הוספת תיקיית מקור למוצר MSI | ProductCode,Folder |
| `app-msi-orphans` | READ | Orphaned uninstall entries (program folder gone) | רשומות הסרה יתומות (תיקיית התוכנה נעלמה) |  |
| `app-deep-uninstall` | CHANGE | Deep uninstall: run uninstaller silently, then scrub leftovers | הסרה עמוקה: הסרה שקטה ואז ניקוי שאריות | Name |
| `app-teams-dupes` | READ | Teams: classic vs new, machine-wide installer, duplicates | Teams: קלאסי מול חדש, מתקין מכונה, כפילויות |  |
| `app-teams-classic-remove` | CHANGE | Remove classic Teams and machine-wide installer (keep new Teams) | הסרת Teams קלאסי ומתקין המכונה (משאיר את החדש) |  |
| `app-sysinternals` | OPENS | Launch a Sysinternals tool (from USB or live.sysinternals.com) | הפעלת כלי Sysinternals (מה-USB או מהאתר) | Tool |
| `app-rsat` | READ | RSAT and Features on Demand status | מצב RSAT ותכונות לפי דרישה |  |
| `app-rsat-install` | CHANGE | Install RSAT / Feature on Demand (online, or from FoD ISO on USB) | התקנת RSAT / תכונה לפי דרישה | Name |
| `app-optional-feature` | CHANGE | Enable a Windows optional feature (SMB1 client, Telnet, IIS, Hyper-V, Sandbox...) | הפעלת תכונת Windows אופציונלית | Feature |
| `app-edge-iemode` | READ | Edge IE mode policy and site list | מדיניות מצב IE ב-Edge ורשימת אתרים |  |
| `app-edge-iemode-set` | CHANGE | Configure Edge IE mode for legacy portals (site list) | הגדרת מצב IE ב-Edge לפורטלים ישנים | Sites |
| `app-webview2-repair` | CHANGE | Repair / reinstall WebView2 runtime (Teams, Outlook, widgets blank) | תיקון/התקנה מחדש של WebView2 |  |
| `app-intunewin` | CHANGE | Package an installer as .intunewin (IntuneWinAppUtil) | אריזת מתקין כ-.intunewin | SetupFile |
| `app-script-sign` | CHANGE | Sign a PowerShell script (self-signed code-signing cert, trusted on this PC) | חתימה על סקריפט PowerShell (תעודה עצמית) | ScriptPath |
| `app-ps-ast-check` | READ | Safety scan of a script before running it (dangerous commands) | בדיקת בטיחות לסקריפט לפני הרצה (פקודות מסוכנות) | ScriptPath |

<a id="office"></a>
## Office & mail / Office ודואר

| Id | Mode | English | עברית | Parameters |
|---|---|---|---|---|
| `off-pst` | READ | Outlook data files: PST/OST sizes, limits, signatures | קבצי Outlook: גודל PST/OST, מגבלות, חתימות |  |
| `off-pst-limit` | CHANGE | Raise PST/OST size limit | הגדלת מגבלת גודל PST/OST | GB |
| `off-pst-backup` | CHANGE | Back up PST files and signatures (Outlook closed) | גיבוי קבצי PST וחתימות (Outlook סגור) | Destination |
| `off-scanpst` | OPENS | Open the Inbox Repair Tool (scanpst.exe) | פתיחת כלי תיקון תיבת דואר (scanpst) |  |
| `off-outlook-switch` | CHANGE | Start Outlook with a repair switch (safe, resetnavpane, cleanviews, cleanrules...) | הפעלת Outlook עם מתג תיקון | Switch |
| `off-outlook-auth` | READ | Outlook connectivity: Autodiscover, modern auth keys, credential prompts | חיבור Outlook: ‏Autodiscover, אימות מודרני, בקשות סיסמה |  |
| `off-identity-reset` | CHANGE | Fix M365 sign-in loops (Office identity cache, WAM broker, stored creds) | תיקון לולאת כניסה ל-M365 (מטמון זהות, ‏WAM, פרטים שמורים) |  |
| `off-addins` | READ | Office COM add-ins (load behavior, slow/disabled) | תוספי COM של Office (טעינה, איטיים, מושבתים) |  |
| `off-addin-toggle` | CHANGE | Enable / disable an Office COM add-in | הפעלה/כיבוי תוסף COM של Office | App,AddIn,Enable |
| `off-c2r` | READ | Office Click-to-Run health (service, repair options, license) | בריאות Office Click-to-Run |  |
| `off-repair` | CHANGE | Repair Office (quick, or online full repair) | תיקון Office (מהיר או מקוון מלא) | Online |
| `off-teams-cache` | CHANGE | Clear Teams cache (new and classic) - keeps chats | ניקוי מטמון Teams (חדש וקלאסי) - צ'אטים נשמרים |  |
| `off-teams-reset` | CHANGE | Reset new Teams app (re-register MSTeams, WebView2 check) | איפוס Teams החדש |  |
| `off-onedrive` | READ | OneDrive status: accounts, Known Folder Move, size, errors | מצב OneDrive: חשבונות, העברת תיקיות, גודל, שגיאות |  |
| `off-onedrive-reset` | CHANGE | Reset OneDrive sync engine (keeps files) | איפוס מנוע הסנכרון של OneDrive (הקבצים נשמרים) |  |
| `off-onedrive-hydrate` | CHANGE | Download all online-only OneDrive files in a folder (before unlink) | הורדת כל קבצי OneDrive שבענן בלבד בתיקייה (לפני ניתוק) | Folder |
| `off-onedrive-unlink` | CHANGE | Safe OneDrive unlink: folders back to local (after hydrate) | ניתוק בטוח של OneDrive: החזרת תיקיות למחשב |  |
| `off-wfh` | READ | Video call readiness (Teams/Zoom ports, UDP/STUN, mic/cam, bandwidth) | מוכנות לשיחות וידאו (פורטים, UDP, מצלמה ומיקרופון) |  |
| `off-odbc` | READ | ODBC data sources (32 and 64 bit) and drivers | מקורות נתונים ODBC ‏(32 ו-64 ביט) ודרייברים |  |
| `off-odbc-export` | READ | Export all ODBC DSNs (.reg, both bitnesses) for migration | ייצוא כל מקורות ODBC לקובץ להעברה |  |
| `off-odbc-import` | CHANGE | Import ODBC DSNs exported from another PC | ייבוא מקורות ODBC ממחשב אחר | Folder |
| `off-sql` | READ | SQL Server / Express doctor (services, TCP 1433, Browser, firewall) | בדיקת SQL Server/Express (שירותים, ‏1433, ‏Browser, חומת אש) |  |
| `off-sql-network` | CHANGE | Open SQL Express to the LAN (TCP 1433, Browser, firewall) | פתיחת SQL Express לרשת המקומית | Instance |
| `off-speakerphone` | READ | Conference USB speakerphone: default device, sample rate, enhancements | רמקול ועידה USB: התקן ברירת מחדל, קצב דגימה, שיפורים |  |

<a id="print"></a>
## Printers & peripherals / מדפסות וציוד היקפי

| Id | Mode | English | עברית | Parameters |
|---|---|---|---|---|
| `prn-list` | READ | Printers, ports, IPs, drivers and stuck jobs | מדפסות, יציאות, כתובות, דרייברים ועבודות תקועות |  |
| `prn-spooler-reset` | CHANGE | Print spooler rescue (clear stuck jobs, restart) | חילוץ מנהל ההדפסה (ניקוי עבודות תקועות, הפעלה מחדש) |  |
| `prn-backup` | READ | Back up all printers, ports and drivers (printbrm) | גיבוי כל המדפסות, היציאות והדרייברים (printbrm) |  |
| `prn-restore` | CHANGE | Restore printers from a printbrm backup | שחזור מדפסות מגיבוי printbrm | File |
| `prn-share-errors` | READ | Shared printer errors 0x11b / 0x709 / 0xbc4 (policies and patches) | שגיאות מדפסת משותפת 0x11b / 0x709 / 0xbc4 |  |
| `prn-share-fix` | CHANGE | Client fix for 0x709/0xbc4: RPC over named pipes | תיקון לקוח ל-0x709/0xbc4: ‏RPC דרך Named Pipes |  |
| `prn-ghost-ports` | READ | Unused printer ports and drivers (ghosts) | יציאות ודרייברים של מדפסות שאינם בשימוש |  |
| `prn-ghost-clean` | CHANGE | Remove unused printer ports and third-party drivers | הסרת יציאות ודרייברים שאינם בשימוש |  |
| `prn-isolation` | CHANGE | Run a crashing printer driver isolated (spoolsv crash fix) | הרצת דרייבר מדפסת מבודד (תיקון קריסות spoolsv) | Driver |
| `prn-wsd-to-ip` | CHANGE | Switch a WSD printer to a fixed TCP/IP port | העברת מדפסת WSD ליציאת TCP/IP קבועה | Printer,IP |
| `prn-pdf-fix` | CHANGE | Repair Microsoft Print to PDF / XPS writer | תיקון Microsoft Print to PDF |  |
| `prn-audit` | READ | Who printed what (PrintService log; enables it if off) | מי הדפיס מה (יומן PrintService; מפעיל אם כבוי) |  |
| `prn-snmp` | READ | Printer SNMP: model, page counter, toner levels | SNMP של מדפסת: דגם, מונה דפים, רמות טונר | IP |
| `prn-raw9100` | CHANGE | Raw print test to port 9100 (bypasses Windows and drivers) | בדיקת הדפסה ישירה ליציאה 9100 (בלי Windows ודרייבר) | IP |
| `prn-scanner` | READ | Scanner / MFP doctor (WIA, WSD, scan-to-folder share) | בדיקת סורק ומדפסת משולבת (WIA, ‏WSD, סריקה לתיקייה) |  |
| `prn-scan-share` | CHANGE ⚠️ | Create a scan-to-folder share for an MFP | יצירת שיתוף סריקה לתיקייה עבור מכשיר משולב | Folder,User |
| `prn-label` | READ | Label / receipt printers and barcode scanners (Zebra, Dymo, Brother, Epson TM) | מדפסות מדבקות וקבלות וסורקי ברקוד |  |
| `prn-zpl-test` | CHANGE | Print a ZPL test label to a network Zebra (port 9100) | הדפסת מדבקת בדיקה ZPL למדפסת Zebra ברשת | IP |

<a id="enterprise"></a>
## Domain & enterprise / דומיין וארגון

| Id | Mode | English | עברית | Parameters |
|---|---|---|---|---|
| `ent-domain` | READ | Domain / workgroup membership, DC, site, time source | חברות בדומיין/קבוצת עבודה, בקר, אתר, מקור זמן |  |
| `ent-join` | CHANGE | Join a domain (optional rename / OU) | צירוף לדומיין (שינוי שם / OU אופציונלי) | Domain,NewName,OU |
| `ent-rename` | CHANGE | Rename this computer | שינוי שם המחשב | NewName |
| `ent-admin-shares` | READ | RMM / PDQ readiness: C$ / ADMIN$, RemoteRegistry, WMI, LocalAccountTokenFilterPolicy | מוכנות ל-RMM/PDQ: ‏C$/ADMIN$, ‏RemoteRegistry, ‏WMI |  |
| `ent-admin-shares-on` | CHANGE | Enable RMM / PDQ remote management (admin shares, WMI, RemoteRegistry) | הפעלת ניהול מרחוק ל-RMM/PDQ |  |
| `ent-share-access` | READ | SMB share + NTFS effective access for a user | הרשאות שיתוף ו-NTFS אפקטיביות למשתמש | Share,User |
| `ent-rds-grace` | READ | RDS licensing grace period / licensing mode (server) | תקופת חסד ורישוי RDS (שרת) |  |
| `ent-avma` | READ | Windows Server licensing: edition, AVMA, evaluation expiry | רישוי Windows Server: מהדורה, ‏AVMA, תפוגת ניסיון |  |
| `ent-wef` | CHANGE | Configure Windows Event Forwarding to a collector (source-initiated) | הגדרת העברת אירועים לשרת אוסף (WEF) | Collector |
| `ent-oem-branding` | CHANGE | MSP support branding (System > About: your name, phone, site) | מיתוג תמיכה (מערכת > אודות: שם, טלפון, אתר) | Company,Phone,Url,Hours |
| `ent-rustdesk-server` | CHANGE | Point RustDesk at your own server (ID/relay + public key) | הפניית RustDesk לשרת שלך (ID/Relay ומפתח) | IdServer,Key |
| `ent-remote-agent` | READ | Remote support agents status (AnyDesk / RustDesk services, IDs, start type) | מצב סוכני תמיכה מרחוק (AnyDesk/RustDesk) |  |
| `ent-baseline-fleet` | READ | Compare with a healthy reference PC baseline (from another machine) | השוואה לתמונת מצב של מחשב תקין (ממחשב אחר) | BaselineFile |
| `ent-bsod-webhook` | CHANGE | Alert a webhook (Teams/Slack/Discord) on blue screen or power loss | התראה ל-Webhook ‏(Teams/Slack/Discord) על מסך כחול או נפילת חשמל | WebhookUrl |
| `ent-rule` | CHANGE | If-this-then-fix: run a TechFlex fix when an event appears | אם-אז: הרצת תיקון של TechFlex כשאירוע מופיע | EventLog,EventId,ProTool |
| `ent-rules-list` | READ | List TechFlex rules, alerts and maintenance tasks | רשימת כללים, התראות ומשימות תחזוקה של TechFlex |  |
| `ent-maintenance-agent` | CHANGE | Monthly self-healing maintenance task (safe fixes + report) | משימת תחזוקה חודשית (תיקונים בטוחים ודוח) |  |
| `ent-sysprep-appx` | READ | Sysprep blockers: per-user AppX packages not provisioned | חוסמי Sysprep: חבילות AppX למשתמש בודד |  |
| `ent-sysprep-fix` | CHANGE | Remove per-user AppX that block Sysprep | הסרת חבילות AppX שחוסמות Sysprep |  |
| `ent-sysprep-run` | CHANGE | Generalize with Sysprep (OOBE, shutdown) for imaging | Sysprep להכנת תמונת מערכת (OOBE וכיבוי) | Unattend |
| `ent-capture-wim` | READ | How to capture install.wim (commands for WinPE) | איך ללכוד install.wim (פקודות ל-WinPE) |  |
| `ent-app-assoc-export` | READ | Export default app associations (AppAssoc.xml) | ייצוא שיוכי אפליקציות ברירת מחדל (AppAssoc.xml) |  |
| `ent-app-assoc-import` | CHANGE | Import default app associations for new users (+ policy) | ייבוא שיוכי אפליקציות למשתמשים חדשים | File |
| `ent-wifi-export` | READ ⚠️ | Export all Wi-Fi profiles (with keys) for migration | ייצוא כל פרופילי ה-Wi-Fi (עם סיסמאות) להעברה |  |
| `ent-wifi-import` | CHANGE | Import Wi-Fi profiles (WPA2/3-Enterprise XMLs too) for all users | ייבוא פרופילי Wi-Fi (גם Enterprise) לכל המשתמשים | Folder |
| `ent-kiosk` | READ | Kiosk / POS / signage audit (auto-logon, shell, assigned access, sleep) | בדיקת קיוסק / קופה / שילוט |  |
| `ent-kiosk-keys` | CHANGE | Kiosk key lockdown (no Task Manager, Win keys, lock/switch user) | נעילת מקשים לקיוסק (בלי מנהל משימות ומקשי Win) | OnOff |
| `ent-start-layout` | READ | Export Start layout and taskbar pins | ייצוא פריסת תפריט התחל והצמדות לשורת המשימות |  |
| `ent-start-layout-default` | CHANGE | Apply a Start layout to new users (Default profile) | החלת פריסת התחל למשתמשים חדשים (פרופיל ברירת מחדל) | Folder |
| `ent-unattend-gallery` | CHANGE | Write an autounattend.xml template (local account, skip OOBE, Hebrew, bypass TPM) | כתיבת תבנית autounattend.xml | Template,Folder |
| `ent-unattend-validate` | READ | Validate an autounattend.xml (XML, passes, risky settings) | בדיקת קובץ autounattend.xml | File |
| `ent-ventoy` | READ | Ventoy USB detection and ISO / autounattend sync status | זיהוי Ventoy וסנכרון ISO/autounattend |  |
| `ent-ventoy-sync` | CHANGE | Copy ISOs to Ventoy and attach autounattend.xml to Windows ISOs | העתקת ISO ל-Ventoy וחיבור autounattend.xml | Template |
| `ent-inject-drivers-iso` | CHANGE | Inject storage drivers (Intel VMD/RST, AMD RAID) into boot.wim / install.wim | הזרקת דרייברי אחסון (VMD/RST, ‏AMD RAID) ל-boot.wim/install.wim | WimFile,DriverFolder |
| `ent-inject-drivers-offline` | CHANGE | Add drivers to an offline Windows (from WinPE / another PC) | הוספת דרייברים ל-Windows לא פעיל (מ-WinPE או מחשב אחר) | WindowsDrive,DriverFolder |
| `ent-desired-state` | CHANGE | Apply a desired-state file (techflex.json: list of Pro tools to run) | החלת קובץ מצב רצוי (techflex.json) | File |
| `ent-desired-state-sample` | READ | Write sample desired-state / playbook files (office PC, gaming, senior, slow home PC) | כתיבת קבצי דוגמה של תוכניות עבודה (משרד, גיימינג, גיל שלישי, מחשב איטי) |  |
| `ent-san-cert` | CHANGE ⚠️ | Internal TLS certificate with SAN names (NAS / ERP / RDP), exported as PFX + CER | תעודת TLS פנימית עם שמות SAN ‏(NAS/ERP/RDP) | DnsNames,Years,Password |
| `ent-asset` | READ | Asset inventory: serials (system, board, RAM, disks), asset tag, warranty links | מלאי ציוד: מספרים סידוריים, תג נכס וקישורי אחריות |  |
| `ent-asset-tag` | CHANGE | Set an IT asset tag / owner / location on this PC | הגדרת תג נכס, בעלים ומיקום למחשב | Tag,Owner,Location |
| `ent-temp-admin` | CHANGE ⚠️ | Temporary technician admin that deletes itself after N hours (random password) | מנהל זמני לטכנאי שנמחק מעצמו אחרי N שעות (סיסמה אקראית) | Name,Hours |

<a id="backup"></a>
## Backup & migration / גיבוי והעברה

| Id | Mode | English | עברית | Parameters |
|---|---|---|---|---|
| `bak-browsers` | READ | Browser profiles: bookmarks, extensions count, sizes | פרופילי דפדפן: סימניות, הרחבות, גודל |  |
| `bak-browsers-export` | CHANGE | Back up browser bookmarks, extension lists and preferences | גיבוי סימניות, רשימת הרחבות והעדפות של הדפדפנים | Destination |
| `bak-browsers-import` | CHANGE | Restore browser bookmarks from a TechFlex backup | שחזור סימניות דפדפן מגיבוי TechFlex | Folder |
| `bak-preformat` | READ | Pre-format safety checklist (what would be lost) | רשימת בדיקה לפני פרמוט (מה ילך לאיבוד) |  |
| `bak-app-list` | READ | Installed apps list + winget reinstall script | רשימת תוכנות מותקנות וסקריפט התקנה מחדש ב-winget |  |
| `bak-rescue-bundle` | CHANGE | Pre-format rescue bundle (user folders + browsers + PST + Wi-Fi + printers + apps) | חבילת הצלה לפני פרמוט (תיקיות, דפדפנים, PST, ‏Wi-Fi, מדפסות, תוכנות) | Destination |
| `bak-migrate-to` | CHANGE | Copy this user's data straight to the new PC over the LAN | העברת נתוני המשתמש ישירות למחשב החדש ברשת | TargetShare |
| `bak-drivers-export` | READ | Export this model's drivers to the USB driver library | ייצוא דרייברים של הדגם הזה לספריית הדרייברים ב-USB | Destination |
| `bak-drivers-restore` | CHANGE | Install drivers from the USB library for this model | התקנת דרייברים מספריית ה-USB לדגם הזה | Folder |
| `bak-csc` | READ | Offline Files (CSC) status and sync conflicts | מצב קבצים לא מקוונים (CSC) והתנגשויות |  |
| `bak-csc-reset` | CHANGE | Reset the Offline Files cache (unsynced offline changes are LOST) | איפוס מטמון קבצים לא מקוונים (שינויים שלא סונכרנו יאבדו) |  |
| `bak-image` | CHANGE | Full system image to an external drive (wbadmin, live VSS) | גיבוי תמונת מערכת מלאה לכונן חיצוני (wbadmin) | Target |
| `bak-disk2vhd` | OPENS | Live disk to VHDX (Sysinternals Disk2vhd) | המרת דיסק חי ל-VHDX ‏(Disk2vhd) |  |
| `bak-rdp-ssh-pack` | CHANGE ⚠️ | Encrypted pack: RDP history/.rdp files, SSH keys, PuTTY/WinSCP sessions (AES-256) | חבילה מוצפנת: היסטוריית RDP, מפתחות SSH, ‏PuTTY/WinSCP ‏(AES-256) | Passphrase,Destination |
| `bak-rdp-ssh-unpack` | CHANGE ⚠️ | Restore an encrypted RDP/SSH pack on the new PC | שחזור חבילת RDP/SSH מוצפנת במחשב החדש | File,Passphrase |
| `bak-rdp-history` | READ | Saved RDP servers (mstsc history) and .rdp files | שרתי RDP שמורים (היסטוריית mstsc) וקבצי .rdp |  |
| `bak-vault-add` | CHANGE ⚠️ | Technician vault on USB: add a secret (AES-256, passphrase) | כספת טכנאי ב-USB: הוספת סוד (AES-256) | Passphrase,Name,Secret,Note |
| `bak-vault-show` | READ ⚠️ | Technician vault: show secrets (all or one) | כספת טכנאי: הצגת סודות | Passphrase,Name |
| `bak-vault-remove` | CHANGE ⚠️ | Technician vault: delete an item | כספת טכנאי: מחיקת פריט | Passphrase,Name |

<a id="lab"></a>
## Lab & reports / מעבדה ודוחות

| Id | Mode | English | עברית | Parameters |
|---|---|---|---|---|
| `lab-before` | READ | Before-repair snapshot (free space, startup, services, DNS, errors) | צילום מצב לפני תיקון (מקום, הפעלה, שירותים, DNS, שגיאות) |  |
| `lab-after` | READ | After-repair report (compare with the before snapshot, HTML) | דוח אחרי תיקון (השוואה לצילום הקודם, HTML) |  |
| `lab-ticket-open` | CHANGE | Open a service ticket (time tracking + action log + before snapshot) | פתיחת כרטיס שירות (מעקב זמן, יומן פעולות, צילום לפני) | Customer,Problem,Technician |
| `lab-ticket-close` | CHANGE | Close the ticket: branded HTML customer report (time, actions, before/after, notes) | סגירת כרטיס: דוח ללקוח (זמן, פעולות, לפני/אחרי, הערות) | Resolution,Company |
| `lab-qa-signoff` | READ | Ready-for-customer QA sign-off audit | בדיקת איכות לפני מסירה ללקוח |  |
| `lab-escalation` | READ | Escalation bundle (redacted logs, system info, events) as a zip | חבילת הסלמה (יומנים מוסתרים, מידע מערכת, אירועים) כ-zip |  |
| `lab-triage-script` | READ | Make a zero-install triage script to send to a customer | יצירת סקריפט אבחון ללא התקנה לשליחה ללקוח |  |
| `lab-field-manual` | READ | Field manual: boot menu / BIOS keys by maker + this PC | מדריך שטח: מקשי תפריט אתחול ו-BIOS לפי יצרן |  |
| `lab-uefi` | CHANGE | Restart straight into BIOS / UEFI setup | אתחול ישירות להגדרות BIOS/UEFI |  |
| `lab-flow-save` | CHANGE | Save a workflow (.tfxflow): list of Pro tool ids | שמירת תהליך עבודה (.tfxflow): רשימת כלים | Name,Steps |
| `lab-flow-run` | CHANGE | Run a saved workflow (continues after reboot) | הרצת תהליך עבודה שמור (ממשיך אחרי אתחול) | Name |
| `lab-flows` | READ | List saved workflows and sample playbooks | רשימת תהליכי עבודה ותוכניות שמורים |  |
| `lab-fix-my` | READ | Fix my X: suggest Pro tools for a plain-language problem | תקן לי את X: הצעת כלים לבעיה במילים פשוטות | Problem |
| `lab-file-analyze` | READ | Analyze a dropped file (.dmp, .evtx, .log, .exe/.msi, .xml) | ניתוח קובץ שנגרר (‏dmp, evtx, log, exe/msi, xml) | File |
| `lab-tray` | OPENS | Tray quick-actions + watchdog (low disk / hot CPU / Defender off alerts) | סמל במגש עם פעולות מהירות ושומר (דיסק מלא, חום, Defender) |  |
| `lab-status-web` | OPENS | Phone status page on the LAN (read-only, token-protected) | דף מצב לטלפון ברשת המקומית (קריאה בלבד, עם קוד) | Port |
| `lab-remote-run` | READ | Run a read-only Pro check on other PCs (WinRM) - mini fleet console | הרצת בדיקה לקריאה בלבד על מחשבים אחרים (WinRM) | Computers,Tool |
| `lab-bench-post` | CHANGE | Repair bench: post this PC status to the shared bench board (USB/share) | ספסל תיקונים: עדכון מצב המחשב בלוח המשותף | Stage |
| `lab-bench-board` | READ | Repair bench board: every PC that posted its status | לוח ספסל תיקונים: כל המחשבים שדיווחו |  |
| `lab-kb-add` | CHANGE | Add to the team fix knowledge base (local, on the USB) | הוספה למאגר התיקונים של הצוות (מקומי, ב-USB) | Symptom,Fix |
| `lab-kb-search` | READ | Search the team fix knowledge base | חיפוש במאגר התיקונים של הצוות | Query |
| `lab-sync-reports` | CHANGE | Sync TechFlex reports to a NAS / OneDrive / S3 (rclone) target | סנכרון דוחות TechFlex ל-NAS / OneDrive / S3 | Target |
| `lab-plugin-install` | CHANGE | Install a plugin (.ps1 or .tfxpack zip with plugin.json) | התקנת תוסף (.ps1 או חבילת tfxpack) | File |
| `lab-plugins` | READ | Installed plugins and catalog load errors | תוספים מותקנים ושגיאות טעינה |  |
| `lab-selftest` | READ | Self-test of the Pro catalog (ids, plans, parse, redaction) | בדיקה עצמית של קטלוג Pro |  |
| `lab-usb-guard` | READ | Technician USB health (free space, file system, write speed, missing folders) | בריאות ה-USB של הטכנאי (מקום, מערכת קבצים, מהירות) |  |
| `lab-usb-kit` | CHANGE | Build / update a master technician USB kit (copy TechFlex + offline folders) | בניית/עדכון ערכת USB של טכנאי (העתקת TechFlex ותיקיות) | TargetDrive |
| `lab-version` | READ | Check for a newer TechFlex release on GitHub | בדיקת גרסה חדשה של TechFlex ב-GitHub |  |
| `lab-redact` | READ | Redact text (mask names, IPs, MACs, emails, keys) for sharing | הסתרת מידע בטקסט (שמות, כתובות, מפתחות) לשיתוף | Text |
| `lab-local-ai` | READ | Local AI servers on this PC (Ollama, LM Studio, llama.cpp) for Pi offline | שרתי AI מקומיים במחשב (Ollama, ‏LM Studio, ‏llama.cpp) עבור Pi |  |
| `lab-local-ai-start` | OPENS | Start a portable llama.cpp server from the USB (OfflineApps\llama) | הפעלת שרת llama.cpp נייד מה-USB |  |
| `lab-pxe` | OPENS | PXE network boot server (starts iVentoy / Serva from OfflineApps) | שרת אתחול רשת PXE (מפעיל iVentoy/Serva מ-OfflineApps) |  |
| `lab-winpe-build` | CHANGE | Build a WinPE rescue USB that starts TechFlex (needs Windows ADK + WinPE add-on) | בניית USB חילוץ WinPE שמפעיל את TechFlex (דורש ADK) | TargetDrive |
| `lab-wtg` | CHANGE | Windows on an external SSD (To-Go style: apply image + boot files) | Windows על SSD חיצוני (בסגנון To-Go) | DiskNumber,ImageFile,Index |
| `lab-sam-offline` | CHANGE | Offline: enable + unlock built-in Administrator of another Windows (WinPE / other disk) | לא מקוון: הפעלה ושחרור של מנהל המערכת המובנה ב-Windows אחר | WindowsDrive |
| `lab-safe-change` | CHANGE | Safe change: snapshot, run a fix, verify, auto-rollback if worse | שינוי בטוח: צילום מצב, תיקון, בדיקה וחזרה אוטומטית אם החמיר | Tool,Check |
| `lab-explorer-menu` | CHANGE | Add "Analyze with TechFlex" to the Explorer right-click menu (.dmp .evtx .log .msi .exe .xml .ps1) | הוספת "ניתוח עם TechFlex" לתפריט הקליק הימני |  |
| `lab-explorer-menu-off` | CHANGE | Remove "Analyze with TechFlex" from the Explorer menu | הסרת "ניתוח עם TechFlex" מתפריט הקליק הימני |  |

<a id="ideas"></a>
## All 463 ideas: what was built

Built: **445**, partial: **17**, not built: **1**.

| # | Idea | Status | Where |
|---|---|---|---|
| 1 | Built-in Network Speedtest + Local IP Conflict Detection | Built | `net-arp-conflict`, `net-bufferbloat` |
| 2 | Customer-Type Technician Playbooks / Presets | Built | `ent-desired-state-sample`, `lab-flow-run` |
| 3 | Real-Time Temperature & Thermal Throttling Monitor | Built | `hw-temps` |
| 4 | "Before vs. After" Repair Diff Report | Built | `lab-before`, `lab-after`, `lab-ticket-close` |
| 5 | Signature & SHA-256 Integrity Verification for `OfflineApps` & `OfflineISOs` | Built | `app-offline-checksums` |
| 6 | Automatic BitLocker Key Backup + TPM Health Check Before Critical Actions | Built | `sec-bitlocker`, `sec-bitlocker-keys`, `sec-bitlocker-prebios`, `sec-tpm` |
| 7 | Printer & Print Spooler Rescue & Migration Suite | Built | `prn-list`, `prn-spooler-reset`, `prn-backup`, `prn-restore`, `prn-wsd-to-ip` |
| 8 | Correlated Incident Timeline | Built | `sys-timeline`, `sys-reliability` |
| 9 | Native Rust Diagnostic Engine for Instant Response Without PowerShell Overhead | Built | Rust UI tab "Fast native checks": system snapshot, disks, heaviest processes, port scan, SHA-256 and largest files run inside the Rust program, no PowerShell |
| 10 | Fast Browser Bookmark & Profile Backup/Restore (Chrome / Edge / Firefox) | Built | `off-pst-backup`, `ent-wifi-export`, `bak-browsers`, `bak-browsers-export`, `bak-browsers-import`, `bak-preformat` |
| 11 | Automatic Ventoy USB Sync + `autounattend.xml` Injection | Built | `ent-unattend-gallery`, `ent-ventoy`, `ent-ventoy-sync` |
| 12 | Local LAN Scanner + Wake-on-LAN (WoL) Sender | Built | `net-wol-send` |
| 13 | Persistence & Security Auditor (Scheduled Tasks, Services & WMI) | Built | `sec-persistence` |
| 14 | Windows Update Error Decoder + Targeted Fixer (Including WinRE `0x80070643`) | Built | `sto-winre` |
| 15 | Hidden Storage Bloat Analyzer & Cleaner (Hibernation, Shadow Copies, `Windows.old`) | Built | `sto-bloat`, `sto-reclaim`, `sto-hibernate-off` |
| 16 | Outlook `PST` / `OST` & Mail Signature Locator, Backup & Repair | Built | `off-pst`, `off-pst-backup`, `off-scanpst` |
| 17 | Portable Hardware-Model Driver Library | Built | `bak-drivers-export`, `bak-drivers-restore` |
| 18 | Laptop Quick Hardware QC Suite (Dead Pixel, Keyboard, Mic, Cam & Battery) | Built | `hw-qc-screen`, `hw-qc-keys`, `hw-qc-checklist` |
| 19 | `winget` Update Pinning & Selective Upgrade Manager | Built | `app-winget-pins`, `app-winget-pin`, `app-winget-unpin`, `app-winget-upgrade-safe` |
| 20 | Built-in PXE / Zero-Touch LAN Deployment Server | Partial | Partial: `lab-pxe` starts iVentoy or Serva from OfflineApps (not shipped). Tools: `lab-pxe` |
| 21 | Multi-PC Fleet Console over LAN / Tailscale | Partial | Partial: `lab-remote-run` runs read-only tools on other PCs over WinRM, plus a shared bench board. No central server. Tools: `lab-remote-run`, `lab-bench-board` |
| 22 | WinPE Rescue OS Builder Booting Directly Into TechFlex | Partial | Partial: `lab-winpe-build` needs the Windows ADK and WinPE add-on installed. Tools: `lab-winpe-build` |
| 23 | True Offline Local SLM / AI Integration on USB (`llama.cpp`) | Partial | Partial: Pi uses a local Ollama / LM Studio / llama.cpp / Jan server; no model ships with TechFlex. Tools: `lab-local-ai`, `lab-local-ai-start` |
| 24 | Live Disk Cloning & Full Image Backup Engine (Live VSS to `.vhdx` / `.wim`) | Partial | Partial: wbadmin image and Disk2vhd; no sector-by-sector clone. Tools: `ent-capture-wim`, `bak-image`, `bak-disk2vhd` |
| 25 | Enterprise Onboarding & Diagnostics Suite (AD / Entra ID / Intune Autopilot) | Built | `net-dc-health`, `sec-dsreg`, `sec-autopilot-hash` |
| 26 | Open Plugin System Driven by `plugin.json` | Built | `lab-plugin-install`, `lab-plugins` |
| 27 | Job Ticket, Time Tracking & Branded Customer Delivery Report | Built | `lab-after`, `lab-ticket-open`, `lab-ticket-close` |
| 28 | Rapid Malware & Ransomware Incident Response Mode | Built | `sec-incident-snapshot`, `sec-isolate`, `sec-isolate-off`, `lab-escalation` |
| 29 | Automated OEM BIOS/Firmware Update Bridge | Partial | Partial: drives the OEM tool (Dell / Lenovo / HP) if it is installed. Tools: `hw-oem-tools`, `hw-oem-scan` |
| 30 | Mobile Companion Web Dashboard & QR Control | Partial | Partial: `lab-status-web` is a read-only status page on the LAN. Tools: `hw-pagefile`, `hw-dumps-on`, `lab-status-web` |
| 31 | Golden Image & Sysprep Capture Studio (`install.wim` / `.esd`) | Built | `ent-sysprep-appx`, `ent-sysprep-fix`, `ent-sysprep-run`, `ent-capture-wim` |
| 32 | Native Hardware Burn-In & Stability Torture Suite | Built | `hw-thermal-test` |
| 33 | Isolated Windows Sandbox Launcher for Suspicious Files (`.wsb`) | Built | `sec-sandbox` |
| 34 | Direct Peer-to-Peer PC-to-PC Migration Wizard | Partial | Partial: copies to the new PC over a share; no automatic peer discovery. Tools: `bak-rescue-bundle`, `bak-migrate-to` |
| 35 | Standalone Minidump (`.dmp`) Stacktrace & Faulting Driver Analyzer | Built | `sys-dumps` |
| 36 | Windows Boot Performance Profiler | Built | `sys-boot-perf` |
| 37 | Automated In-Place Repair Upgrade Assistant from ISO | Built | `sto-dism-source` |
| 38 | Encrypted Technician Vault on USB (`AES-256`) | Built | `bak-vault-add`, `bak-vault-show`, `bak-vault-remove` |
| 39 | Full Headless CLI Mode for RMM & Intune Integration (`--headless --json`) | Built | Headless mode: `TechFlex-Toolkit.ps1 -Pro id[,id] -ProArgs "A=1;B=2" -DryRun -Json`, and `-ProList` |
| 40 | Built-in Registry & Filesystem Snapshot & Diff (RegShot-Style) | Built | `sec-baseline-save`, `sec-baseline-diff`, `sys-reg-snapshot`, `lab-before` |
| 41 | Driverless Live Network Packet & DNS Inspector (`pktmon.exe`) | Built | `net-pktmon` |
| 42 | Deep NVMe/SSD SMART Forensics + Dying-Drive Rescue Mode | Built | `sto-smart`, `sto-pcie-link`, `sto-robocopy` |
| 43 | Instant Portable Remote Support Launcher | Built | `hw-snapshot`, `hw-snapshot-diff` |
| 44 | CIS / Microsoft Security Baseline Compliance Auditor | Built | `sec-compliance` |
| 45 | Smart Self-Updating Portable USB Delta Sync | Built | `lab-usb-guard`, `lab-usb-kit`, `lab-version` |
| 46 | Modern Standby & Power Drain Detective (`SleepStudy Analyzer`) | Built | `hw-sleep`, `hw-wake-off`, `hw-waketimers-off`, `hw-power-plans`, `hw-faststartup` |
| 47 | Boot / EFI Repair Studio & Non-Destructive MBR-to-GPT Converter | Built | `sto-partitions`, `sto-bcd`, `sto-bcd-backup`, `sto-bcdboot`, `sto-mbr2gpt`, `sto-mbr2gpt-convert` |
| 48 | Wi-Fi Spectrum Analyzer, Channel Congestion & Roaming Tuner | Built | `net-wifi-scan`, `net-wifi-nic` |
| 49 | Windows & Office License & Activation Doctor | Built | `lic-status`, `lic-error`, `lic-kms-clear` |
| 50 | Workflow & Macro Recorder (`.tfxflow`) | Built | `lab-flow-save`, `lab-flow-run`, `lab-flows` |
| 51 | GPU & Display Troubleshooting Lab (MPO / TDR / EDID / DDU Pipeline) | Built | `hw-pnp-errors`, `hw-display`, `hw-mpo-off`, `hw-mpo-on`, `hw-tdr`, `hw-ddu-pipeline` |
| 52 | Unified Package Engine (`Winget` + `Scoop` + `GitHub Releases`) + Auto `winget` Repair | Built | `app-winget-pins`, `app-winget-upgrade-safe`, `app-sysinternals`, `bak-app-list` |
| 53 | Audio & Bluetooth Rescue Lab | Built | `hw-audio`, `hw-bt-reset` |
| 54 | Full Dev Workstation Provisioner (`WSL2 + Docker + .wslconfig Tuner`) | Built | `sys-wsl`, `sys-wslconfig`, `sys-dev-setup` |
| 55 | Safe OneDrive Unlink & Local Folder Restore | Built | `sys-special-folders`, `sys-special-folders-default`, `off-onedrive`, `off-onedrive-hydrate`, `off-onedrive-unlink` |
| 56 | Windows Server & Hyper-V Diagnostics & VM Lab | Built | `sys-hyperv` |
| 57 | Gaming & Low-Latency Sanity Check (`BIOS / RAM / ReBAR`) | Built | `hw-gaming` |
| 58 | Smart Firewall Rule Manager & App Internet Blocker (`App Net-Blocker`) | Built | `net-port-owner`, `sec-listeners`, `sec-block-app`, `sys-file-lock` |
| 59 | Hebrew/Encoding Fixer & Offline Language Pack Installer (`Locale Doctor`) | Built | `sys-locale`, `sys-locale-hebrew` |
| 60 | Full Automated Test & CI Suite (`Pester` + `Cargo Test` + VM Smoke CI) | Built | `lab-selftest` |
| 61 | Linux Live-USB Rescue Edition of Rust UI (`TechFlex-Linux-Rescue`) | Not built | Not built: no Linux edition of the Rust UI. |
| 62 | Anonymized Community Fix Knowledge Base Sync | Partial | Partial: team fix notes are a JSON file on the USB, not a shared server. Tools: `lab-kb-add`, `lab-kb-search` |
| 63 | VPN, MTU Blackhole & DNS Leak Diagnostic Lab (`VPN & Tunnel Doctor`) | Built | `net-mtu`, `net-vpn-adapters` |
| 64 | Lightweight Monthly Self-Healing Maintenance Agent (`TechFlex Auto-Care`) | Built | `ent-rules-list`, `ent-maintenance-agent` |
| 65 | NIST SP 800-88 Secure Disk Wipe & Destruction Certificate | Built | `sto-wipe-free` |
| 66 | Live Memory, Handle & GDI Leak Watcher | Built | `hw-leaks` |
| 67 | SMB, NAS & Mapped Network Drive Doctor | Built | `net-smb-doctor` |
| 68 | USB / Thunderbolt Controller Tree & Speed Bottleneck Analyzer | Built | `hw-usb-tree`, `hw-usb-reset` |
| 69 | System-Wide Root CA, SSL & Enterprise Certificate Studio | Built | `sec-cert-root-sync`, `sec-cert-import`, `sec-schannel` |
| 70 | File Explorer & Right-Click Context Menu Unfreezer (`Shell Unfreezer`) | Built | `sys-shell-reset`, `sys-shellex`, `sys-shellex-block`, `sys-shellex-unblock` |
| 71 | Windows Search & Indexer Doctor | Built | `sys-search`, `sys-search-rebuild` |
| 72 | Microsoft Store, UWP/AppX & Codec Repair Studio | Built | `sys-store`, `sys-store-reset`, `sys-codecs` |
| 73 | Multi-Monitor Layout Backup & HiDPI Blurry-App Fixer | Built | `hw-display`, `hw-display-reset`, `hw-display-backup`, `hw-display-restore`, `hw-dpi-app` |
| 74 | Multi-Engine Malware Cleanup Pipeline | Built | `sec-defender-offline`, `sec-defender-full` |
| 75 | Dynamic Privacy DNS (DoH) & Telemetry Firewall with Safe Rollback | Built | `net-privacy-dns`, `net-privacy-on`, `net-privacy-off` |
| 76 | Native Rust Parallel Disk Treemap & Duplicate File Hunter | Built | `sto-treemap`, `sto-dupes` |
| 77 | Broken User Profile & `NTUSER.DAT` Corruption Doctor | Built | `sys-profiles`, `sys-profile-fix-bak`, `sys-profile-check-ntuser` |
| 78 | Built-in Deep App Uninstaller & Remnant Scrubber | Built | `app-msi-orphans`, `app-deep-uninstall` |
| 79 | IT Asset Tagging, Serial Extraction & OEM Warranty Lookup | Partial | Partial: serials and asset tags are read; warranty is a link to the maker site (no scraping). Tools: `hw-sticker`, `ent-asset`, `ent-asset-tag` |
| 80 | Windows Service Dependency Graph & Safe Default Restorer | Built | `sys-services`, `sys-services-defaults`, `sys-service-deps` |
| 81 | Pro Tech Shell & Windows Terminal Customizer | Built | `sys-terminal-setup` |
| 82 | Volume Shadow Copy Browser & File Time-Machine (`VSS Recovery`) | Built | `sto-vss`, `sto-vss-mount` |
| 83 | Smart Defender Exclusions Auditor & Temporary Dev Mode | Built | `sec-defender` |
| 84 | File Association (`.exe`/`.lnk`) & System Font Doctor | Built | `sys-assoc`, `sys-assoc-fix`, `sys-fonts`, `sys-fontcache-reset` |
| 85 | Automated Windows Event & Performance Counter Live Telemetry Streamer (OpenTelemetry / CSV) | Built | `sys-timeline`, `lab-status-web` |
| 86 | Vulnerable Kernel Driver (BYOVD) Scanner & Safe Driver Verifier Manager | Built | `sec-drivers-byovd`, `sec-verifier-on`, `sec-verifier-off` |
| 87 | 2.5GbE / 10GbE SMB Multichannel & NAS Throughput Benchmark | Built | `net-link-speed` |
| 88 | Local Group Policy (`GPO` / `LGPO`) Template & Diff Studio | Built | `sec-gpresult`, `sec-policy-export` |
| 89 | Virtualization, Hyper-V & VBS Performance Conflict Analyzer | Built | `sec-dma`, `hw-vbs`, `hw-hvci` |
| 90 | Technician Registry Bookmarks & Safe Auto-Backup Editor | Built | `sys-reg-bookmarks`, `sys-reg-snapshot` |
| 91 | NTP Time Sync, Kerberos Clock-Skew & CMOS Battery Doctor | Built | `net-time`, `net-time-resync`, `hw-cmos` |
| 92 | Visual `PATH` & Environment Variable Doctor + Runtime Switcher | Built | `sys-path`, `sys-path-clean` |
| 93 | All-in-One Runtime Doctor (`VC++` / `.NET` / `DirectX` Offline & Online) | Built | `app-runtimes`, `app-runtimes-install`, `app-webview2-repair` |
| 94 | WinRE Recovery Partition Health & Auto-Resize Studio | Built | `sto-winre`, `sto-winre-enable`, `sto-winre-resize` |
| 95 | WinHTTP / WinINET Proxy, PAC & Hijack Cleaner | Built | `net-proxy`, `net-proxy-reset` |
| 96 | Native Process Tree, Unsigned DLL Inspector & File Handle Unlocker | Built | `hw-sticker`, `hw-spec-cert`, `hw-qc-checklist`, `ent-rename`, `ent-asset` |
| 97 | SSH / RDP / Credential Manager Encrypted Migration Pack | Built | `bak-rdp-ssh-pack`, `bak-rdp-ssh-unpack` |
| 98 | Start Menu, Taskbar & Default User Profile Layout Cloner | Built | `ent-start-layout`, `ent-start-layout-default` |
| 99 | Windows 11 Readiness Simulator & Legacy Upgrade Advisor | Built | `sec-compliance`, `sto-mbr2gpt`, `upd-win11-ready` |
| 100 | Self-Hosted / S3 Technician Sync Hub (`TechFlex Cloud Sync`) | Partial | Partial: reports copy to a folder, NAS or an rclone remote. Tools: `lab-sync-reports` |
| 101 | Router UPnP & Exposed WAN Port Auditor (`Gateway Security Check`) | Built | `net-upnp`, `net-upnp-remove` |
| 102 | Video Conferencing & WFH Readiness Suite (`Teams / Zoom / WebRTC Doctor`) | Built | `off-wfh` |
| 103 | Multi-Reboot Resume State Machine (`RunOnce Pipeline Continuation`) | Built | `sys-safemode`, `sys-safemode-clear`, `lab-flow-save`, `lab-flow-run` |
| 104 | Clean-OS Baseline Diff (`IFEO` / `Policies` / `Winlogon` Hijack Detector) | Built | `sec-persistence` |
| 105 | Auto-Inject Intel VMD / RST & AMD RAID Drivers Into Windows USB/ISO | Built | `ent-inject-drivers-iso` |
| 106 | TechFlex Digital Twin & Autonomous Self-Healing Engine (`Hyper-Doctor`) | Partial | Partial: `lab-safe-change` takes a restore point and registry snapshot, runs a fix, re-checks and rolls back if worse. No virtual clone of the live PC. Tools: `lab-safe-change` |
| 107 | Interactive PCIe, Thunderbolt & USB4 Topology Map | Built | `sto-pcie-link` |
| 108 | One-Click `.intunewin` & Silent Package Builder + Sandbox Verifier | Built | `app-intunewin` |
| 109 | 24-Hour Task Scheduler Timeline & Overlap Optimizer | Built | `sys-tasks-timeline`, `sys-startup-stagger` |
| 110 | Event-Driven Auto-Remediation Rules ("If-This-Then-Fix") | Built | `ent-rule`, `ent-rules-list` |
| 111 | UEFI Secure Boot (`KEK` / `db` / `dbx`) & Bootloader Vulnerability Auditor | Built | `sec-secureboot` |
| 112 | Automated Code-Signing Pipeline & Enterprise `AllSigned` Trust Studio | Built | `app-script-sign` |
| 113 | Offline Windows Update (`.msu`/`.cab`) Repository & ISO Slipstreamer | Built | `upd-msu-install` |
| 114 | Zero-Bloat Modular UX (`Ctrl+K` Command Palette + Lazy-Loaded Pro Drawer) | Built | Ctrl+K opens the Pro Tools page and search in any mode; advanced tools live only there |
| 115 | Context-Aware Smart Action Pills (Zero Extra Menu Items) | Built | "Suggested for this PC" buttons, from a quick read-only scan |
| 116 | Lightweight Core + On-Demand `.tfxpack` Add-On Architecture | Partial | Partial: local plugin install (.ps1 or zip with plugin.json); no online store. Tools: `lab-plugin-install`, `lab-plugins` |
| 117 | Unified Global Omni-Search Across All Modules (`Ctrl+K`) | Built | `lab-fix-my` |
| 118 | Explorer Right-Click Smart Handler ("Analyze with TechFlex") | Built | `lab-explorer-menu` adds "Analyze with TechFlex" to the right-click menu. `lab-explorer-menu`, `lab-explorer-menu-off` |
| 119 | Role-Based UI Simplifier ("Field Tech" vs "Enterprise" vs "Lab Mode") | Built | Profile picker on the Pro page: field tech / enterprise / lab / all |
| 120 | Ultra-Light System Tray Quick-Actions (`TechFlex Tray`) | Built | `lab-tray` |
| 121 | Customizable "Favorites & Recent Actions" Quick-Strip | Built | Favorites and recent tools strip (saved in ui.json) |
| 122 | Recent Driver Update Rollback Wizard (Modal Inside Drivers Tab) | Built | `upd-uninstall-kb`, `upd-recent-drivers`, `upd-driver-rollback`, `upd-block-driver-updates` |
| 123 | Office COM Add-in, `WAM` Token & Click-to-Run Doctor (Accordion Inside Office Tab) | Built | `off-identity-reset`, `off-addins`, `off-addin-toggle`, `off-c2r`, `off-repair` |
| 124 | Global "Dry-Run / Preview Changes" Toggle Switch | Built | Dry-run checkbox on the Pro page; every change tool also has "Preview plan" |
| 125 | "Lab Lock Mode" Status-Bar Shield (Anti-Reboot / Anti-Sleep Guard) | Built | `sys-keep-awake-on`, `sys-keep-awake-off`, `sys-reboot-guard` |
| 126 | One-Click "Copy Redacted Log" (Auto-Mask PII / Keys / IPs) | Built | `lab-escalation`, `lab-redact` |
| 127 | Drag-and-Drop Log & Dump Analyzer (`.dmp` / `.evtx` / `CBS.log`) | Built | `sys-dumps`, `lab-file-analyze`, `lab-explorer-menu` |
| 128 | Instant RSAT & Windows Optional Features Provisioner (via `Ctrl+K` / `CmdHub`) | Built | `app-rsat`, `app-rsat-install`, `app-optional-feature` |
| 129 | Pluggable Community Language Packs (`languages/*.json` + RTL Auto-Layout) | Built | Any `languages/<code>.json` is picked up by the language button; missing keys fall back to English; RTL by language code or `"_rtl": true` |
| 130 | Inline Event ID Human Translator ("Ignore vs Critical" Badge) | Built | `sys-event-explain` |
| 131 | Async Background Telemetry Cache (`0ms` Instant Tab Switching) | Partial | Partial: suggestions are pre-fetched; the other pages are unchanged. |
| 132 | Natural-Language "Fix My X" Micro-Playbooks (Inside `Ctrl+K` & AI Agent) | Built | `lab-fix-my` |
| 133 | Windows Update Ring & Release Pinning Selector (Compact Dropdown) | Built | `upd-block-driver-updates`, `upd-ring`, `upd-ring-pin`, `upd-ring-clear`, `upd-scan-now` |
| 134 | Passive Anomaly Toast Alerts (Zero-UI Background Watchdog) | Built | `hw-temps`, `lab-tray` |
| 135 | Full Keyboard-First Technician Workflow (`Ctrl+R`, `Esc`, `Ctrl+1..9`) | Built | Ctrl+K search, Enter run, Ctrl+R repeat last, Esc cancel, Ctrl+1..9 pages, F5 refresh |
| 136 | Technician USB Drive Speed & Space Guard (Status Bar Indicator) | Built | `hw-usb-tree`, `hw-dock` |
| 137 | "Senior / Low-Vision Friendly" Windows Preset (via `Ctrl+K` / Tweaks Drawer) | Built | `hw-pagefile`, `hw-dumps-on` |
| 138 | Security Center & WMI Repository Doctor (Post-AV Removal Fixer) | Built | `sec-defender`, `sec-wmi-repo`, `sec-wmi-salvage` |
| 139 | Slide-Out Technician Scratchpad (`Ctrl+N`, Auto-Included in Reports) | Built | `sys-notes`, `lab-ticket-close` |
| 140 | Reusable Runspace Pool & Instant "Abort Task" Cancellation Engine | Partial | Partial: native programs started by a tool may keep running after Cancel. |
| 141 | Auto-Bundle Runtime Prerequisites in "Download for Offline" | Built | `app-runtimes`, `app-runtimes-install` |
| 142 | Pre-Burn `autounattend.xml` & Custom ISO VM Smoke-Tester | Built | `hw-dpc` |
| 143 | Automatic Installer-Type & Silent-Switch Detector for `./OfflineApps/` | Built | `app-installer-type` |
| 144 | Built-in WinMTR-Style Hop-by-Hop Packet Loss & Jitter Tracer | Built | `net-mtr` |
| 145 | Pre-Execution PowerShell AST Safety Guard (Inside `CmdHub`) | Built | `app-ps-ast-check` |
| 146 | "Windows To Go" Bootable Tech SSD Mode (Inside ISO Tab Dropdown) | Partial | Partial: Microsoft no longer supports Windows To Go. Tools: `lab-wtg` |
| 147 | Delivery Optimization & BITS Bandwidth Cap (Remote-Session Saver) | Built | `upd-do`, `upd-do-cap`, `upd-do-uncap`, `upd-bits-throttle` |
| 148 | 10-Second "Used Laptop Pre-Purchase Inspector" (via `Ctrl+K`) | Built | `sec-mdm-presale`, `hw-battery`, `hw-spec-cert` |
| 149 | WSL2 / Docker / Hyper-V `.vhdx` Compact & Slack-Space Reclaimer (via `Ctrl+K`) | Built | `sto-vhdx-compact` |
| 150 | Declarative `techflex.toml` Desired-State PC Configurator | Built | `ent-desired-state`, `ent-desired-state-sample` |
| 151 | Fast-Startup (`Hiberboot`) Bug Detector & Toggle (via `Ctrl+K` / SysTools) | Built | `hw-faststartup` |
| 152 | 15-Second Native Rust Micro-Benchmark (CPU / RAM / NVMe IOPS) | Built | `hw-bench` |
| 153 | Phantom / Ghost PnP Device Scrubber (Inside Drivers Tab) | Built | `hw-ghost`, `hw-ghost-remove` |
| 154 | "Reboot to Safe Mode + Auto-Launch TechFlex" (In Power Actions Menu) | Built | `hw-qc-screen`, `hw-qc-keys`, `hw-qc-checklist`, `lab-qa-signoff` |
| 155 | Automatic Digital License & Activation Ticket Backup (Inside Rescue Bundle) | Built | `sec-bitlocker-keys` |
| 156 | Font Cache & ClearType Subpixel Sharpness Tuner (via `Ctrl+K`) | Built | `sys-fonts`, `sys-fontcache-reset` |
| 157 | NIC Power-Drop & "Wi-Fi Dead After Sleep" Fixer (Inline Network Action) | Built | `net-nic-power`, `net-nic-power-off`, `hw-usb-suspend-off` |
| 158 | Non-Destructive Shell & DWM Soft-Reset (via `Ctrl+K`) | Built | `sys-shell-reset`, `sys-icon-cache` |
| 159 | Browser Policy Hijack ("Managed by Your Organization") & `WebView2` Doctor (via `Ctrl+K`) | Built | `sec-browser-policies`, `sec-browser-policies-clear` |
| 160 | One-Click Tier-3 Escalation `.zip` Support Bundle (In Export Menu) | Built | `sec-incident-snapshot` |
| 161 | Network Category (`Public <-> Private`) & Stale Profile Cleaner (Inline Network Action) | Built | `net-category`, `net-set-private`, `net-profiles-purge` |
| 162 | I2C HID Touchpad, Touchscreen & Pen Driver Doctor (via `Ctrl+K`) | Built | `hw-touchpad` |
| 163 | Safe `C:`-to-`D:` User Folder Relocator (via `Ctrl+K` / Backup Drawer) | Built | `sto-treemap`, `sto-move-userfolders`, `sys-special-folders` |
| 164 | Hyper-V / WinNAT Excluded Port Conflict Fixer (via `Ctrl+K`) | Built | `net-excluded-ports`, `net-winnat-restart` |
| 165 | Dual-Mode UI Switcher ("Standard Mode" vs. "Extended Pro Mode") | Built | Standard / Extended switch in the title bar (saved) |
| 166 | Last-10 Reboots & Unexpected Shutdown Cause Tracker (Extended Diagnostics) | Built | `sys-reboots` |
| 167 | Smart App Control, AppLocker & WDAC Blocker Auditor (Extended Security) | Built | `sec-applocker` |
| 168 | Granular Win11 UI Polish & Ad-Stripper Preset (Extended Debloat) | Built | `sys-win11-polish`, `sys-win11-polish-undo`, `sys-senior` |
| 169 | Storage Spaces, Software RAID & BitLocker-to-Go Monitor (Extended Storage) | Built | `sto-bitlocker-to-go`, `sto-storage-spaces` |
| 170 | USB Device History & Forensics Timeline (Extended Forensics) | Built | `sec-usb-history` |
| 171 | Local Account Lockout & Password-Expiry Policy Manager (Extended Security) | Built | `sec-local-admins`, `sec-user-unlock` |
| 172 | Notification Flood & Stale Tray Icon Cache Cleaner (Extended Tweaks) | Built | `sys-icon-cache`, `sys-tray-reset`, `sys-notifications` |
| 173 | Rogue Wake-Timer Killer (`powercfg /waketimers`, Extended Power) | Built | `hw-sleep`, `hw-wake-off`, `hw-waketimers-off` |
| 174 | Reversible Kiosk / Exam Firewall Lockdown Mode (Extended Security) | Built | `sec-lockdown-on`, `sec-lockdown-off`, `ent-kiosk-keys` |
| 175 | "Microsoft Print to PDF" & Virtual Printer Repairer (Extended SysUtils) | Built | `prn-pdf-fix` |
| 176 | Malware Policy Unlocker (`TaskMgr` / `Regedit` / `CMD` Restorer, Extended Security) | Built | `sec-persistence`, `sec-policy-locks`, `sec-policy-unlock` |
| 177 | Endless Boot-Time `CHKDSK` Loop & NTFS Dirty-Bit Doctor (Extended SysUtils) | Built | `sto-dirty`, `sto-chkdsk-loop-fix` |
| 178 | "Red-X" Mapped Drive Reconnect-on-Wi-Fi Fixer (Extended Network) | Built | `net-mapped-drives`, `net-mapped-reconnect` |
| 179 | `ctfmon.exe` / Language Switcher (`Alt+Shift`) & `Win+V` Clipboard Doctor (Extended Tweaks) | Built | `sys-locale`, `sys-ctfmon-fix` |
| 180 | Virtual Memory (`pagefile.sys`) & Commit-Limit Crash Doctor (Extended Diagnostics) | Built | `hw-pagefile` |
| 181 | IPv6 Dual-Stack Timeout & Prefix-Policy Optimizer (Extended Network) | Built | `net-ipv6`, `net-ipv4-prefer` |
| 182 | Ethernet Link-Speed Drop (`1Gbps -> 100Mbps`) & Cable Fault Detector (Extended Network) | Built | `net-link-speed` |
| 183 | Suspended BitLocker & Secondary-Drive Auto-Unlock Doctor (Extended Security) | Built | `sec-bitlocker`, `sec-bitlocker-resume` |
| 184 | Windows Hello PIN & Biometric (`NGC` `0x80090016`) Doctor (Extended Security) | Built | `sec-hello`, `sec-hello-reset` |
| 185 | Start Menu & `ms-settings:` System-AppX Re-Registrar (Extended SysUtils) | Built | `sys-start-reregister` |
| 186 | Broken Special Folders (`Desktop` / `Downloads` / `Desktop.ini`) Restorer (Extended SysUtils) | Built | `hw-com`, `hw-com-renumber` |
| 187 | Remote-Support UAC Black-Screen & Elevation Doctor (Extended Security) | Built | `sec-uac`, `sec-uac-remote`, `sec-uac-default` |
| 188 | RDP (`3389`) Connection, UDP Freeze & NLA Hardener (Extended Network) | Built | `net-rdp-check`, `net-rdp-udp-off` |
| 189 | Kernel Non-Paged Pool Leak & RAM Breakdown Analyzer (Extended Diagnostics) | Built | `hw-leaks` |
| 190 | DPC/ISR Latency & Audio Stutter Driver Profiler (Extended Diagnostics) | Built | `hw-dpc` |
| 191 | Stuck MSI Installer (`Error 1618`) & `msiserver` Doctor (Extended Apps) | Built | `hw-audio`, `hw-hfp-off`, `hw-hfp-on`, `hw-bt-reset` |
| 192 | HAGS, VRR & Frame-Time Stutter Tuner (Extended Graphics Tweaks) | Built | `hw-gaming`, `hw-display`, `hw-mpo-off`, `hw-mpo-on`, `hw-hags` |
| 193 | USB-C PD Charger Wattage & Battery Wear Forensics (Extended Hardware) | Built | `hw-battery` |
| 194 | Small-Office File & Printer Sharing Quick-Wizard (Extended Network) | Built | `net-sharing-wizard` |
| 195 | Refurbished PC Decommission & MDM/TPM Pre-Sale Check (Extended Security) | Built | `sec-mdm-presale`, `hw-spec-cert` |
| 196 | Non-Intrusive Post-Power-Outage Integrity Audit (Extended Diagnostics) | Built | `sto-dirty`, `sto-chkdsk-scan`, `sto-sfc-verify` |
| 197 | Printable 1-Page PC Spec & Health Certificate (Extended SysInfo) | Built | `hw-spec-cert` |
| 198 | Personal Windows Preferences & Ergonomics Profile Sync (Extended Tweaks) | Built | `hw-bios`, `hw-oem-tools`, `hw-oem-scan` |
| 199 | `netsh portproxy` & `hosts` File Visual Toggle Manager (Extended Network) | Built | `net-hosts-portproxy` |
| 200 | Milestone Feature: Central Feature-Flag & Mode Registry (`config/features.json`) | Built | `hw-audio`, `hw-audio-reset` |
| 201 | Office Scanner / MFP (`WIA` / `WSD` / Scan-to-Folder) Doctor (Extended Peripherals) | Built | `prn-scanner`, `prn-scan-share` |
| 202 | Teams, OneDrive & SharePoint Sync-Cache Doctor (Extended Office) | Built | `off-teams-cache`, `off-onedrive`, `off-onedrive-reset` |
| 203 | Outlook Autodiscover, Modern Auth & Profile Rebuilder (Extended Office) | Built | `net-mail-dns` |
| 204 | WSL2 Distro Snapshot, DNS-Tunneling & `LxssManager` Doctor (Extended DevTools) | Built | `sys-wsl`, `sys-wslconfig`, `sys-wsl-export`, `sys-wsl-reset` |
| 205 | Technician Repair-Bench Multi-PC Status Board (Extended Lab Mode) | Built | `lab-remote-run`, `lab-bench-post`, `lab-bench-board` |
| 206 | AD Domain Join / Rename / DC-SRV Pre-Flight Wizard (Extended Enterprise) | Built | `net-dc-health` |
| 207 | Field-Tech Static IP & Subnet Profile Switcher (Extended Network) | Built | `net-static-apply` |
| 208 | USB-to-Serial (`COM` Port) & Switch Console Cable Doctor (Extended Hardware) | Built | `hw-com` |
| 209 | Rogue DHCP Server & Backwards-Router Detector (Extended Network) | Built | `net-rogue-dhcp` |
| 210 | Local Admin Audit & IT "Break-Glass" Account Manager (Extended Enterprise) | Built | `sec-local-admins`, `sec-break-glass` |
| 211 | Switch Port, VLAN & Wall-Jack `LLDP` / `CDP` Discovery (Extended Network) | Built | `net-lldp` |
| 212 | Shared Printer Error (`0x0000011b` / `0x00000709` / `0x00000bc4`) Doctor (Extended Peripherals) | Built | `prn-share-errors`, `prn-share-fix` |
| 213 | Enterprise GPO Result (`gpresult`) & Failed Policy Analyzer (Extended Enterprise) | Built | `sec-gpresult`, `sec-gpupdate` |
| 214 | UEFI / BIOS Age, TPM Spec & CSM Mode Auditor (Extended Hardware) | Built | `sec-tpm`, `sec-secureboot`, `hw-bios`, `upd-win11-ready` |
| 215 | Home-to-Pro Edition Switcher & KMS Override Cleaner (Extended Licensing) | Built | `lic-kms-clear`, `lic-upgrade-pro` |
| 216 | Agentless WinRM / CIM Remote PC Diagnostic Puller (Extended Enterprise) | Built | `net-winrm`, `net-remote-pull`, `lab-remote-run` |
| 217 | Loaner / Conference-Room Laptop "Between-Users Sanitizer" (Extended Lab) | Built | `sec-tech-footprints`, `sec-loaner-clean` |
| 218 | Multi-AV Conflict Detector & Vendor Removal Launcher (Extended Security) | Built | `sec-defender` |
| 219 | Network Printer SNMP Toner, Jam & Page-Counter Inspector (Extended Peripherals) | Built | `prn-snmp` |
| 220 | RDP / SMB Brute-Force (`Event 4625`) Detector & Auto-Blocker (Extended Security) | Built | `sec-brute-force`, `sec-block-ip` |
| 221 | Agentless AD User Password-Expiry & Lockout Lookup (Extended Enterprise) | Built | `sec-ad-user` |
| 222 | Printer Driver Isolation & `spoolsv.exe` Crash Preventer (Extended Peripherals) | Built | `prn-isolation` |
| 223 | SSD `TRIM` (`DisableDeleteNotify`) & Volume ReTrim Doctor (Extended Storage) | Built | `sto-trim`, `sto-trim-fix` |
| 224 | WinRM / PowerShell Remoting Quick-Enable & Hardener (Extended Enterprise) | Built | `net-winrm`, `net-winrm-on` |
| 225 | Built-in Windows `OpenSSH Server` & SFTP Quick-Setup (Extended Enterprise) | Built | `net-openssh`, `net-openssh-on` |
| 226 | Live Event-Log Tail (`System` / `Application` / `Security` Stream, Extended Diagnostics) | Built | `sys-event-tail` |
| 227 | RMM / Zabbix / SNMP Monitoring Connectivity Tester (Extended Enterprise) | Built | `net-port-matrix` |
| 228 | Multi-Protocol Name Resolution Matrix (`DNS` / `hosts` / `mDNS` / `NetBIOS`, Extended Network) | Built | `net-name-matrix`, `net-llmnr-off` |
| 229 | GPT/MBR Partition Table, 4K Alignment & EFI Map Inspector (Extended Storage) | Built | `sto-partitions` |
| 230 | SMB Open-File Lock Inspector & Stale Session Closer (Extended Enterprise) | Built | `net-smb-sessions`, `net-smb-close` |
| 231 | DHCP Lease Timer & Forward/Reverse (`A`/`PTR`) DNS Verifier (Extended Network) | Built | `net-dhcp-lease` |
| 232 | Recent KB Patch History & Broken-Update Rollback (`wusa` / `DISM`, Extended Updates) | Built | `upd-errors`, `upd-history`, `upd-uninstall-kb`, `upd-hide` |
| 233 | `CBS.log` Unrepairable File Extractor + ISO Source Repair (Extended Diagnostics) | Built | `sto-sfc-verify`, `sto-dism-source` |
| 234 | Rescued-Drive Ownership Takeover & ACL Reset (`takeown` / `icacls`, Extended SysUtils) | Built | `sto-takeown` |
| 235 | NTFS Long-Path (`>260` Chars) & Broken Junction Pre-Migration Auditor (Extended SysUtils) | Built | `sto-longpaths`, `sto-longpaths-on` |
| 236 | Staggered Startup App Delay Optimizer (Instant Login Responsiveness, Extended SysUtils) | Built | `sec-autoruns-signed` |
| 237 | 30-Day Windows Reliability Stability Trend (`Win32_ReliabilityRecords`, Extended Diagnostics) | Built | `hw-leaks` |
| 238 | USB / Disk "Write-Protected" & `ReadOnly` Unlocker (Extended Storage) | Built | `sto-write-protect`, `sto-write-protect-clear` |
| 239 | IT Infrastructure Port-Reachability Matrix (`AD`/`RDP`/`Mail`/`SMB`, Extended Network) | Built | `net-port-matrix` |
| 240 | Top Disk-I/O & Bandwidth-Hog Spotter (Extended Diagnostics) | Built | `sto-io-hogs`, `sto-lower-priority` |
| 241 | MSP Unattended Remote-Agent Quick-Provisioner (Extended Support) | Built | `ent-rustdesk-server`, `ent-remote-agent` |
| 242 | Expiring 802.1X / VPN / Machine Certificate Auditor (Extended Enterprise) | Built | `sec-certs` |
| 243 | Deep `BITS` Queue, `qmgr` & `CryptSvc` Update Engine Resetter (Extended Repair) | Built | `upd-reset-deep` |
| 244 | RDS / Multi-User Session List & `mstsc /shadow` Support Helper (Extended Support) | Built | `net-rds-sessions`, `net-rdp-shadow` |
| 245 | Live Windows Firewall Packet-Drop Watcher (`Event 5157`, Extended Security) | Built | `net-firewall-drops` |
| 246 | Kerberos Ticket (`klist`) & Entra PRT Token Refresher (Extended Enterprise) | Built | `sec-kerberos`, `sec-kerberos-purge` |
| 247 | Bufferbloat & Latency-Under-Load Network Test (Extended Network) | Built | `net-bufferbloat` |
| 248 | Webcam & Microphone Privacy-Lock & `ConsentStore` Doctor (Extended Hardware) | Built | `hw-webcam`, `hw-camera-allow` |
| 249 | VSS Shadow-Storage Limit & Restore-Point Space Doctor (Extended Backup) | Built | `sto-vss`, `sto-vss-size` |
| 250 | Milestone Feature: One-Click "Master Technician USB Kit" Builder (Extended Lab) | Built | `lab-usb-guard`, `lab-usb-kit` |
| 251 | "Compare Against Healthy Office PC" Baseline Diff (Extended Diagnostics) | Built | `sec-baseline-diff`, `hw-snapshot`, `hw-snapshot-diff`, `ent-baseline-fleet` |
| 252 | Mandatory Pre-Format Technician Safety Checklist (Extended Backup) | Built | `bak-preformat`, `bak-app-list`, `bak-rescue-bundle` |
| 253 | Enterprise VPN Virtual Adapter (`FortiClient` / `CheckPoint` / `AnyConnect`) Cleaner (Extended Network) | Built | `net-vpn-adapters` |
| 254 | Business-Critical Service Auto-Restart Policy (`sc failure`, Extended Enterprise) | Built | `sys-service-recovery` |
| 255 | WHEA ECC / RAM & CPU Cache Hardware-Error Analyzer (Extended Hardware) | Built | `hw-whea`, `hw-memtest` |
| 256 | Current Wi-Fi Password Reveal & Scannable QR Code Generator (Extended Field Tech) | Built | `sec-wifi-key` |
| 257 | Outlook 50GB `PST`/`OST` Limit & `MaxLargeFileSize` Tuner (Extended Office) | Built | `off-pst`, `off-pst-limit` |
| 258 | Client-Delivery Encrypted USB Formatter (`FAT32` >32GB / `exFAT` / BitLocker-to-Go, Extended Storage) | Built | `sto-format-usb`, `sto-bitlocker-to-go` |
| 259 | `HTTP.sys` & Port `80`/`443` Service Conflict Resolver (Extended Server) | Built | `net-port-owner` |
| 260 | Orphaned Corporate WSUS Server Cleaner (`0x8024402c`, Extended Updates) | Built | `upd-wsus-orphan`, `upd-wsus-remove` |
| 261 | Domain Trust-Relationship Repair (`Test-ComputerSecureChannel`, Extended Enterprise) | Built | `sec-trust`, `sec-trust-repair`, `ent-domain`, `ent-join`, `ent-rename` |
| 262 | Microsoft 365 Update Channel Switcher & Version Pinning (Extended Office) | Built | `upd-m365-channel`, `upd-m365-channel-set`, `upd-m365-rollback` |
| 263 | 32-bit & 64-bit ODBC Data Source (`DSN`) Migrator for ERP/Accounting PCs (Extended Enterprise) | Built | `off-odbc`, `off-odbc-export`, `off-odbc-import` |
| 264 | CPU Thermal Cooling Policy & Turbo-Boost Throttling Tuner (Extended Hardware) | Built | `hw-thermal-test`, `hw-qc-screen`, `hw-qc-checklist` |
| 265 | SmartCard / USB e-Token (`SCardSvr` & `certutil -scinfo`) Doctor (Extended Security) | Built | `sec-smartcard` |
| 266 | Disk Queue Length & Latency (`ms/Read`) Bottleneck Prover (Extended Diagnostics) | Built | `sto-latency` |
| 267 | Captive Portal & `NCSI` "No Internet" False-Offline Doctor (Extended Network) | Built | `net-ncsi` |
| 268 | Corporate Default App Associations (`AppAssoc.xml`) Exporter & Deployer (Extended Enterprise) | Built | `ent-app-assoc-export`, `ent-app-assoc-import` |
| 269 | Closed-Lid Docked Laptop Power Configurator (`powercfg`, Extended Field Tech) | Built | `hw-lid` |
| 270 | POS / Kiosk / Digital-Signage Lockdown & Shell Auditor (Extended Enterprise) | Built | `ent-kiosk`, `ent-kiosk-keys` |
| 271 | Retail / Warehouse Barcode Scanner & Label Printer (`Zebra`/`Dymo`) Doctor (Extended Peripherals) | Built | `prn-label`, `prn-zpl-test` |
| 272 | Live Customer Infrastructure Watchlist (Router / NAS / DC / Printer, Extended Network) | Built | `net-watchlist` |
| 273 | Corporate `WPAD` / `proxy.pac` Auto-Discovery & Route Tester (Extended Network) | Built | `net-proxy` |
| 274 | Offline Defender Signature (`mpam-fe.exe`) Pre-Stager & Updater (Extended Security) | Built | `upd-defender-offline-sigs` |
| 275 | High-Security BitLocker `TPM + Pre-Boot PIN` Configurator (Extended Security) | Built | `sec-bitlocker-pin` |
| 276 | Multi-Threaded `robocopy` Backup & Mirror Job Builder (Extended Backup) | Built | `sto-robocopy` |
| 277 | Corporate Wi-Fi (`WPA2/3-Enterprise` & RADIUS XML) Bulk Deployer (Extended Enterprise) | Built | `ent-wifi-export`, `ent-wifi-import` |
| 278 | Offline `.inf` Driver Pack Injector (`DISM /Image:C:\ /Add-Driver`, Extended Drivers) | Built | `ent-inject-drivers-iso`, `ent-inject-drivers-offline`, `bak-drivers-restore` |
| 279 | Duplicate `DriverStore\FileRepository` Bloat Pruner (Extended Drivers) | Built | `sto-driverstore`, `sto-driverstore-prune` |
| 280 | Smart `WinSxS` Hardlink vs Reclaimable Space Analyzer (`DISM`, Extended SysUtils) | Built | `sto-bloat`, `sto-winsxs`, `sto-winsxs-resetbase` |
| 281 | Email & Domain DNS Doctor (`MX` / `SPF` / `DKIM` / `SMTP 587` / `IMAP 993`, Extended Network) | Built | `net-mail-dns` |
| 282 | USB Selective-Suspend & External-Device Idle-Drop Fixer (Extended Hardware) | Built | `hw-dpc`, `hw-leaks` |
| 283 | Intune MDM Sync Forcer & `IntuneManagementExtension.log` Parser (Extended Enterprise) | Built | `sec-intune`, `sec-intune-sync` |
| 284 | Feature-Update Rollback (`0xC1900101` / `setuperr.log`) Analyzer (Extended Updates) | Built | `upd-errors` |
| 285 | Offline Files (`CSC`) Sync-Conflict & Cache Resetter (Extended Enterprise) | Built | `bak-csc`, `bak-csc-reset` |
| 286 | BitLocker Recovery-Key Rotator (`manage-bde`, Extended Security) | Built | `sec-bitlocker-rotate` |
| 287 | 60-Second Thermal Paste & Heatsink Repair Verification Test (Extended Lab) | Built | `hw-thermal-test`, `hw-cooling`, `hw-power-plans`, `hw-ultimate-plan` |
| 288 | Post-Install "Ready-for-Customer" QA Signoff Audit (Extended Lab) | Built | `lab-qa-signoff` |
| 289 | Explorer "Network Neighborhood" (`FDResPub` / `SSDP`) Discovery Fixer (Extended Network) | Built | `net-sharing-wizard`, `net-discovery` |
| 290 | VPN Split-DNS & `NRPT` Policy Troubleshooter (Extended Network) | Built | `net-nrpt` |
| 291 | Offline Feature-on-Demand (`FoD`) & RSAT CAB Installer (Extended Enterprise) | Built | `app-rsat`, `app-rsat-install` |
| 292 | OEM WMI BIOS Settings Tuner (`Wake-on-LAN` / `AC Power Recovery`, Extended Enterprise) | Built | `hw-oem-bios-settings` |
| 293 | One-Click "Standard IT Locale & Welcome-Screen" Configurator (Extended Field Tech) | Built | `sys-locale`, `sys-locale-hebrew`, `sys-locale-copy-welcome` |
| 294 | Direct Port-`9100` Raw Print Test (Bypass Spooler, Extended Peripherals) | Built | `prn-raw9100` |
| 295 | `Windows.old` Rollback-Window Extender (`30 Days`) & Safe Purger (Extended SysUtils) | Built | `sto-windows-old`, `sto-windows-old-extend`, `sto-windows-old-remove` |
| 296 | 4-Layer Wake-on-LAN (`WoL`) Readiness Fixer (NIC + Power + FastBoot + BIOS, Extended Network) | Built | `net-wol-ready` |
| 297 | PDQ / RMM Admin-Share (`C$` / `ADMIN$`) & `RemoteRegistry` Readiness (Extended Enterprise) | Built | `ent-admin-shares`, `ent-admin-shares-on` |
| 298 | Dying `CR2032` CMOS Battery & RTC Drift Detector (Extended Hardware) | Built | `net-time`, `hw-cmos` |
| 299 | Unified Software & OS License Key Harvester (Extended Backup) | Built | `lic-backup`, `bak-preformat` |
| 300 | Milestone Feature: Unified "TechFlex Pro Suite" Architecture (`Standard` + `Extended` + `Ctrl+K` Lazy-Loader) | Built | `hw-sticker` |
| 301 | USB-C Dock & `DisplayLink` Dual-Monitor Detection Doctor (Extended Hardware) | Built | `hw-display-reset`, `hw-dock` |
| 302 | Accounting / POS `SQL Express` Service & Port `1433` Doctor (Extended Enterprise) | Built | `off-sql`, `off-sql-network` |
| 303 | Zero-Prompt Sysinternals Suite Launcher (`-accepteula`, Extended Lab) | Built | `hw-lid` |
| 304 | One-Click MAC + Serial Copy for Firewall/DHCP Reservations (Extended Network) | Built | `net-macs-copy` |
| 305 | LAN RDP Reachability, `TermService` & Quick-Connect Launcher (Extended Network) | Built | `net-rdp-check`, `net-rdp-connect` |
| 306 | Inline `powercfg /batteryreport` & Energy-Error Summarizer (Extended Hardware) | Built | `hw-battery`, `hw-energy` |
| 307 | Defender `ASR` & Controlled-Folder-Access Block Auditor (Extended Security) | Built | `sec-defender` |
| 308 | Pre-Surgery Raw Registry Hive Backup (`reg save SYSTEM/SOFTWARE`, Extended Backup) | Built | `sys-hive-backup` |
| 309 | RDP / WinRM / IIS TLS Certificate Binding & Expiry Doctor (Extended Enterprise) | Built | `sec-certs` |
| 310 | Cracked-Screen "Ghost Touch" (`HID Touch Screen`) Quick-Disabler (Extended Hardware) | Built | `hw-touch-off`, `hw-touch-on` |
| 311 | `sethc.exe` / `utilman.exe` Accessibility-Backdoor Integrity Check (Extended Security) | Built | `sec-persistence` |
| 312 | Pre-Sysprep Store AppX Blocker (`0x80073cf2`) Cleaner (Extended Deployment) | Built | `hw-faststartup`, `hw-faststartup-off` |
| 313 | RDP Clipboard (`rdpclip.exe`) & Printer-Redirection Doctor (Extended Support) | Built | `net-rdp-clip` |
| 314 | Safe `RAID/IRST <-> AHCI` Storage-Mode Switcher (No `0x7B` BSOD, Extended Storage) | Built | `sto-raid-ahci` |
| 315 | Delivery Optimization (`DoSvc`) LAN Peer-Cache Inspector & Cleaner (Extended Updates) | Built | `upd-do`, `upd-do-cap` |
| 316 | Corporate Firewall `Winget` / `Windows Update` Endpoint Tester (Extended Network) | Built | `net-port-matrix`, `net-ms-endpoints` |
| 317 | Windows Server RDS Grace-Period & Session-Timeout Auditor (Extended Server) | Built | `net-rds-sessions` |
| 318 | TPM 2.0 Attestation & Autopilot Pre-Provisioning Checker (Extended Enterprise) | Built | `sec-tpm` |
| 319 | Cyber-Insurance & MSP Endpoint Compliance Proof Exporter (Extended Security) | Built | `sec-compliance` |
| 320 | Office USB UPS (`APC` / `Eaton` / `CyberPower`) Battery & Shutdown Tester (Extended Server) | Built | `hw-ups` |
| 321 | Twice-Daily "Previous Versions" VSS Snapshot Scheduler (Extended Backup) | Built | `sto-vss-schedule` |
| 322 | Targeted 3rd-Party Driver Verifier with 2-Boot Safety Reset (Extended Diagnostics) | Built | `sec-verifier-on`, `sec-verifier-off` |
| 323 | Scheduled `./OfflineApps/` USB Mirror & Old-Version Pruner (Extended Apps) | Built | `hw-bios`, `hw-oem-bios-settings` |
| 324 | Safe "Nuclear Network Rescue" with Static-IP Auto-Restore (Extended Network) | Built | `net-reset-safe` |
| 325 | Forensic Event-Log Retention & Size Tuner (`wevtutil`, Extended Security) | Built | `sec-eventlog-size`, `sec-eventlog-grow` |
| 326 | Multi-User Profile Bloat & `CrashDumps`/`WER` Scrubber (Extended SysUtils) | Built | `sys-wer-scrub`, `sys-profiles` |
| 327 | Stale User-Profile Cleaner (`Delprof2`-Style `Win32_UserProfile`, Extended Enterprise) | Built | `sys-profiles`, `sys-profile-remove-stale` |
| 328 | Public IP, ISP/ASN & Active DNS Resolver Inspector (Extended Network) | Built | `net-public-ip` |
| 329 | MSP / Repair-Shop `OEMInformation` Support Brander (Extended Enterprise) | Built | `ent-oem-branding` |
| 330 | Active Directory `w32tm` Stratum & NTP Stripchart Checker (Extended Enterprise) | Built | `net-time`, `net-time-resync` |
| 331 | Local IIS App-Pool & POS/ERP Web Portal Doctor (Extended Server) | Built | `net-port-owner` |
| 332 | Stuck Airplane Mode & Grayed-Out Wi-Fi Radio Doctor (Extended Network) | Built | `net-airplane`, `net-airplane-fix` |
| 333 | "Clean Technician Footprints" Post-Repair Sweeper (Extended Privacy) | Built | `sec-tech-footprints`, `sec-cmdkey-delete` |
| 334 | DHCP `DORA` & 802.1X Auth Handshake Tracer (`pktmon`, Extended Network) | Built | `net-pktmon`, `net-dhcp-trace` |
| 335 | Hyper-V `AVMA` & Windows Server Licensing Inspector (Extended Server) | Built | `sys-hyperv`, `ent-rds-grace`, `ent-avma` |
| 336 | Conference-Room USB Speakerphone & Audio-Crackle Fixer (Extended Peripherals) | Built | `off-speakerphone` |
| 337 | Side-by-Side SMB Share + NTFS Effective-Access Checker (Extended Enterprise) | Built | `ent-share-access` |
| 338 | Deferred "First-Time-Online" Auto-Checklist (Extended Workflow) | Built | `upd-first-online` |
| 339 | User Logon, RDP & Unlock Forensic Timeline (`4624`/`4778`, Extended Security) | Built | `sec-logon-timeline` |
| 340 | SChannel TLS 1.2/1.3 & `.NET StrongCrypto` Legacy-Portal Doctor (Extended Security) | Built | `sec-schannel`, `sec-tls12-fix` |
| 341 | Split-Horizon DNS Comparator (`Local DC` vs `Gateway` vs `1.1.1.1`, Extended Network) | Built | `net-split-dns` |
| 342 | Dead `.lnk` Shortcut & UNC-Stall Desktop Cleaner (Extended SysUtils) | Built | `sys-dead-shortcuts`, `sys-dead-shortcuts-clean` |
| 343 | Returning-PC Hardware-Swap & Missing-DIMM Detector (`AiMemory`, Extended Lab) | Built | `hw-snapshot` |
| 344 | Wi-Fi 6/6E/7 Channel-Width & Band-Preference Tuner (Extended Network) | Built | `net-wifi-nic` |
| 345 | Offline `SAM` Local-Admin Enable & Password-Reset Tool (WinPE Mode, Extended Security) | Partial | Partial: enables and unlocks the offline Administrator; does not reset passwords. Tools: `lab-sam-offline` |
| 346 | Live DNS Cache & Negative-NXDOMAIN Inspector (`Get-DnsClientCache`, Extended Network) | Built | `net-dns-cache`, `net-dns-flush` |
| 347 | OEM Warranty / RMA Hardware-Fault Evidence Packager (Extended Diagnostics) | Built | `hw-whea`, `hw-rma` |
| 348 | Duplicate `SusClientId` Fixer for Cloned Enterprise PCs (Extended Updates) | Built | `upd-susclientid`, `upd-susclientid-reset` |
| 349 | Cloned-Image Duplicate Machine-SID Detector (Extended Enterprise) | Built | `sec-sid` |
| 350 | Milestone Feature: Offline IT Field-Manual & OEM Boot/BIOS Key Matrix (`AiMemory`, Extended Mode) | Built | `lab-field-manual`, `lab-uefi` |
| 351 | Locked Timezone & `tzautoupdate` DST Mismatch Fixer (Extended SysUtils) | Built | `net-time`, `net-tz-auto` |
| 352 | Hyper-V `vEthernet` Virtual Switch & Bridged-NIC Doctor (Extended Network) | Built | `net-vswitch` |
| 353 | "Prepare PC for BIOS Update" Safety Guard (BitLocker + Key + AC Check, Extended Drivers) | Built | `sec-bitlocker-prebios`, `hw-bios`, `hw-oem-tools` |
| 354 | Internal LAN `SAN` TLS Certificate Generator (NAS / ERP / RDP, Extended Enterprise) | Built | `ent-san-cert` |
| 355 | Ambiguity-Free Technician Password Generator & QR Handoff (Extended Security) | Built | `sec-password-gen` |
| 356 | Browser `DoH` Bypass Detector (Enforce Office DNS / Filter, Extended Network) | Built | `net-doh-bypass`, `net-doh-off` |
| 357 | `0x80070035` ("Network Path Not Found") Dedicated Troubleshooter (Extended Network) | Built | `net-smb-doctor` |
| 358 | M365 Sign-In Loop & `AAD.BrokerPlugin` (`WAM`) Repairer (Extended Office) | Built | `off-outlook-auth`, `off-identity-reset` |
| 359 | MSP `BugCheck 1001` / `Kernel-Power 41` Webhook Alerter (Extended Enterprise) | Built | `ent-bsod-webhook` |
| 360 | Multi-NIC Routing Table (`Get-NetRoute`) & Metric Conflict Doctor (Extended Network) | Built | `net-routes` |
| 361 | Stuck HDMI / Projector `GraphicsDrivers\Configuration` Resetter (Extended Hardware) | Built | `hw-display`, `hw-display-reset` |
| 362 | Firewall Profile Mismatch (`Domain` vs `Private`/`Public`) Auditor (Extended Security) | Built | `sec-fw-profiles` |
| 363 | Explorer PDF/Office Preview-Handler Crash Fixer (Extended SysUtils) | Built | `sys-shellex`, `sys-shellex-block`, `sys-preview-fix` |
| 364 | Employee Offboarding & Reassignment PC Prep (Extended Enterprise) | Built | `sec-bitlocker-rotate`, `sec-loaner-clean` |
| 365 | SharePoint / WebDAV `WebClient` 50MB Limit & Auth Fixer (Extended Network) | Built | `net-webdav`, `net-webdav-fix` |
| 366 | ARP Duplicate-MAC & Dock MAC-Passthrough Collision Detector (Extended Network) | Built | `net-arp-conflict` |
| 367 | BSOD Minidump-Capture Enforcer (`CrashControl` Audit, Extended Diagnostics) | Built | `sys-dumps` |
| 368 | Defender Corrupted-Signatures Resetter (`MpCmdRun -RemoveDefinitions`, Extended Security) | Built | `sec-defender-sigs-reset` |
| 369 | Multi-Volume BitLocker Cipher (`XTS-AES 256`) & Lock/Unlock Console (Extended Security) | Built | `sec-bitlocker` |
| 370 | Office Print-Job Audit & `PrintService/Operational` Tracker (Extended Peripherals) | Built | `prn-audit` |
| 371 | Curated Technician `autounattend.xml` Template Gallery (Inside ISO Tab, Extended Deployment) | Built | `ent-unattend-gallery`, `ent-unattend-validate` |
| 372 | Agentless Domain-Controller Reachability & `SYSVOL` Check (Extended Enterprise) | Built | `net-dc-health`, `ent-domain` |
| 373 | UEFI Firmware Boot-Order & One-Time `BootNext` Setter (`bcdedit /enum firmware`, Extended SysUtils) | Built | `sto-bcd`, `sto-bootnext` |
| 374 | LSA Protection (`RunAsPPL`), WDigest & Credential Guard Auditor (Extended Security) | Built | `sec-lsa`, `sec-lsa-harden` |
| 375 | Kernel DMA Protection & Thunderbolt Security Auditor (Extended Security) | Built | `sec-dma`, `hw-vbs` |
| 376 | Clean-Handover Autoruns & Services Baseline (`baseline.tfx`, Extended Security) | Built | `sec-baseline-save`, `sec-baseline-diff`, `ent-baseline-fleet` |
| 377 | IT Asset & Support-QR Thermal Sticker Generator (`Zebra` / `Dymo`, Extended Lab) | Built | `prn-label`, `prn-zpl-test` |
| 378 | Broken `.msi` `SourceList` ("Network Resource Unavailable") Fixer (Extended Apps) | Built | `app-msi-sourcelist`, `app-msi-source-add` |
| 379 | PnP `Code 10` / `Code 43` / `Code 52` Decoder & Device Bouncer (Extended Drivers) | Built | `hw-pnp-errors`, `hw-pnp-bounce` |
| 380 | RDP `CredSSP` Encryption-Oracle Remediation Fixer (Extended Enterprise) | Built | `net-credssp`, `net-credssp-allow`, `net-credssp-restore` |
| 381 | Native Rust PE Import-Table Missing-DLL Checker (Extended Diagnostics) | Built | `app-missing-dll` |
| 382 | LAN `ICMP Ping` (`Echo Request`) Firewall Enabler (Extended Network) | Built | `net-icmp-on` |
| 383 | Phishing Script Hardener (Block `.vbs`/`.js`/`.hta` Double-Click, Extended Security) | Built | `sec-wsh-off` |
| 384 | Emergency `<10GB Free` `C:` Drive Space Rescue Pipeline (Extended SysUtils) | Built | `sto-reclaim` |
| 385 | Authenticode-Verified Startup & Service Colorizer (Extended Security) | Built | `sec-autoruns-signed` |
| 386 | Outlook Quick-Fix Switches (`/resetnavpane` / `/cleanviews` / `/safe`, Extended Office) | Built | `off-outlook-switch` |
| 387 | Classic Teams vs. New Teams Duplicate Remover (Extended Office) | Built | `app-teams-dupes`, `app-teams-classic-remove` |
| 388 | Local Boot-Menu "TechFlex WinRE Rescue" Entry Installer (`bcdedit`, Extended Lab) | Built | `sys-winre-boot`, `sys-winre-menu` |
| 389 | Anti-Debloater Windows Update (`wuauserv` / `BITS` / `UsoSvc`) Restorer (Extended Updates) | Built | `sys-services-defaults`, `upd-ring-clear`, `upd-reset-deep` |
| 390 | Corporate `Storage Sense` Policy Configurator (Extended SysUtils) | Built | `sto-storage-sense` |
| 391 | Multi-Visit Battery Degradation Trend Tracker (`AiMemory`, Extended Diagnostics) | Built | `hw-battery` |
| 392 | Technician CIDR Subnet Calculator & Free-Static-IP Finder (Extended Network) | Built | `net-subnet` |
| 393 | Boot `chkdsk /f` Scheduler & Post-Reboot `Wininit 1001` Log Reader (Extended SysUtils) | Built | `sto-dirty`, `sto-chkdsk-scan`, `sto-chkdsk-boot` |
| 394 | Enterprise Windows Event Forwarding (`WEF` / `wecutil`) Quick-Config (Extended Enterprise) | Built | `ent-wef` |
| 395 | Orphaned Service & Scheduled-Task Missing-Binary Scrubber (Extended SysUtils) | Built | `sys-services`, `sys-orphans`, `sys-orphans-remove` |
| 396 | Emergency Tech-Laptop Internet Sharing (`ICS` / `NetNat`) Bridge (Extended Network) | Built | `net-ics`, `net-ics-off` |
| 397 | Bench "Keep-Awake & No-Lockscreen" Guard (`SetThreadExecutionState`, Extended Lab) | Built | `sys-keep-awake-on`, `sys-keep-awake-off` |
| 398 | `winget` Source-Index (`0x8a15000f`) & Proxy Repairer (Extended Apps) | Built | `app-winget-repair` |
| 399 | Tech-Support Scam & Rogue Remote-Tool Detector (Extended Security) | Built | `sec-remote-tools` |
| 400 | Milestone Feature: Zero-Install Customer Pre-Triage Generator (`TechFlex-Triage.exe`, Extended Enterprise) | Built | `lab-escalation`, `lab-triage-script` |
| 401 | PowerShell `ExecutionPolicy` & `ConstrainedLanguage` Auditor (Extended Enterprise) | Built | `sec-ps-policy` |
| 402 | `Intel SST` & `Realtek UAD` Laptop Speaker/Jack-Detection Fixer (Extended Drivers) | Built | `hw-webcam`, `hw-camera-allow` |
| 403 | Frozen Lock-Screen & `ContentDeliveryManager` Resetter (Extended SysUtils) | Built | `sys-lockscreen-reset` |
| 404 | `Zone.Identifier` Mark-of-the-Web Batch Unblocker (`Unblock-File`, Extended SysUtils) | Built | `sec-motw`, `sec-motw-unblock` |
| 405 | Microsoft Edge `IE Mode` Legacy-Portal Site-List Configurator (Extended Enterprise) | Built | `app-edge-iemode`, `app-edge-iemode-set` |
| 406 | Read-Only `.vhdx` / `.vhd` / `.iso` Backup Image Mounter (Extended Backup) | Built | `sto-image-mount`, `sto-image-unmount` |
| 407 | VSS Writers Health Checker (`vssadmin list writers`, Extended Backup) | Built | `sto-vss`, `sto-vss-fix` |
| 408 | Built-in Windows VPN Error (`809` / `789` / `619`) Doctor (Extended Network) | Built | `net-vpn-native`, `net-vpn-natt` |
| 409 | One-Click "Copy Command" for RMM/SSH Inside `CmdHub` (Extended CmdHub) | Built | The CMD & PowerShell hub already has a Copy button on every command |
| 410 | Stuck Default-Browser / PDF `UserChoice` Hash-Lock Resetter (Extended SysUtils) | Built | `sys-assoc`, `sys-userchoice-reset` |
| 411 | Saved `mstsc` RDP Server History & `.rdp` Profile Migrator (Extended Backup) | Built | `bak-rdp-ssh-pack`, `bak-rdp-ssh-unpack`, `bak-rdp-history` |
| 412 | WinHTTP vs. WinINet System Proxy, PAC Script & WPAD Diagnostics (Extended Network) | Built | `net-proxy`, `net-proxy-reset` |
| 413 | Hyper-V Checkpoint Bloat & Orphaned AVHDX Chain Merger (Extended Virtualization / Backup) | Built | `sys-hyperv`, `sys-hyperv-merge` |
| 414 | Kernel & Non-Paged Pool Driver Memory Leak Tracer (Extended Diagnostics) | Built | `hw-leaks` |
| 415 | OneDrive & SharePoint Stuck Sync Engine & Known Folder Move Recovery (Extended Office / Cloud) | Built | `sys-special-folders-default`, `off-onedrive`, `off-onedrive-reset`, `off-onedrive-hydrate` |
| 416 | USB-C / Thunderbolt Dock Power Delivery, DisplayLink & Sleep-Disconnect Fixer (Extended Hardware / Drivers) | Built | `net-nic-power`, `net-nic-power-off`, `hw-usb-suspend-off` |
| 417 | Windows Hello, Biometric (`WbioSrvc`) & PIN/NGC Vault Repair Engine (Extended Security / Identity) | Built | `sec-hello`, `sec-hello-reset` |
| 418 | Windows Time (`W32Time`) NTP Drift & Kerberos Skew Resyncer (Extended Active Directory / Network) | Built | `net-time`, `net-time-resync` |
| 419 | New Microsoft Teams (MSIX) Cache, WebView2 & Audio/Camera Repair Tool (Extended Office / Collab) | Built | `app-teams-dupes`, `app-webview2-repair`, `off-teams-cache`, `off-teams-reset` |
| 420 | Event Log Forensic Timeline Correlator (`Kernel-Power` 41 / `Disk` 7 / `WHEA` 18) (Extended Diagnostics) | Built | `sys-reboots`, `sys-timeline` |
| 421 | Windows 11 Upgrade Readiness, MBR2GPT & Secure Boot/TPM 2.0 Pre-Flight Engine (Extended Updates / Imaging) | Built | `sto-mbr2gpt`, `sto-mbr2gpt-convert` |
| 422 | Scheduled Tasks, Services & WMI Persistence Auditor (Extended Security / SysUtils) | Built | `sec-persistence` |
| 423 | Explorer Shell, Taskbar & Windows Search (`SearchHost`) Repair Suite (Extended AutoRepair) | Built | `sys-shell-reset`, `sys-search`, `sys-search-rebuild`, `sys-start-reregister` |
| 424 | Credential Manager, Kerberos Ticket (`klist`) & Entra/M365 SSO Token Cleaner (Extended Security / Network) | Built | `sec-kerberos`, `sec-kerberos-purge`, `sec-cmdkey`, `sec-cmdkey-delete` |
| 425 | Windows Defender, WSC & Third-Party AV Remnant Conflict Cleaner (Extended Security) | Built | `sec-defender` |
| 426 | Multi-Monitor DPI Scaling, Font Cache & Citrix/RDP Blurry App Fixer (Extended SysUtils / Display) | Built | `hw-display`, `hw-dpi-app` |
| 427 | KMS/MAK/OEM OA3 Licensing & `slmgr` Error Decoder (Extended SysInfo / AutoRepair) | Built | `lic-status`, `lic-error` |
| 428 | Windows Audio Endpoint, Bluetooth HFP & Intel SST / Realtek Mute Repair (Extended Drivers / AutoRepair) | Built | `hw-audio`, `hw-audio-reset` |
| 429 | Print Spooler, Ghost Port & Point-and-Print (`0x0000011b`/`0x00000bcb`) Repair Suite (Extended AutoRepair / Ne | Built | `prn-list`, `prn-spooler-reset`, `prn-share-errors`, `prn-share-fix`, `prn-ghost-ports`, `prn-ghost-clean` ... |
| 430 | Laptop Battery Health, Modern Standby (`S0ix`) Drain & SleepStudy Analyzer (Extended Diagnostics / Hardware) | Built | `hw-battery`, `hw-sleep` |
| 431 | Entra ID / Hybrid AD `dsregcmd` Join Health, PRT & Intune MDM Sync Repair (Extended Enterprise / Network) | Built | `sec-dsreg`, `sec-intune-sync` |
| 432 | Corrupted User Profile & `ProfileList` `.bak` Temp-Logon Recovery Engine (Extended AutoRepair / Backup) | Built | `sys-profiles`, `sys-profile-fix-bak` |
| 433 | BitLocker TPM PCR Validator, Recovery Key Escrow & Suspended Protection Auditor (Extended Security) | Built | `sec-bitlocker`, `sec-bitlocker-keys` |
| 434 | Volume Shadow Copy (`VSS`) Writer Repair & Snapshot Space Reclaimer (Extended Backup / AutoRepair) | Built | `sto-vss`, `sto-vss-fix` |
| 435 | Rogue DHCP Server Detector, IP Conflict & 802.1X EAP Auth Profiler (Extended Network) | Built | `net-rogue-dhcp` |
| 436 | LocalMachine & User Certificate Store, VPN/Wi-Fi Cert & CRL Reachability Auditor (Extended Security / Network) | Built | `sec-certs`, `sec-cert-urlfetch` |
| 437 | Outlook `.OST`/`.PST`, `Autodiscover` & Modern Auth (`OAuth2`) Repair Engine (Extended Office) | Built | `off-pst`, `off-scanpst`, `off-outlook-auth`, `off-identity-reset` |
| 438 | NVMe/SSD SMART Wear, PCIe Link Speed/Width & Thermal Throttling Bench Tester (Extended Diagnostics / Hardware) | Built | `sto-smart`, `sto-pcie-link` |
| 439 | SMBv2/v3 Mapped Drive, NAS Guest-Auth & Credential Reconnect Fixer (Extended Network / Storage) | Built | `net-smb-doctor`, `net-mapped-drives` |
| 440 | Microsoft Store, `winget` Source & AppX Dependency (`VCLibs`) Repair Engine (Extended Apps / AutoRepair) | Built | `sys-store`, `sys-store-reset`, `app-winget-repair` |
| 441 | Corporate VPN MTU Black-Hole, Split-Tunnel & TAP/Wintun Adapter Diagnostics (Extended Network) | Built | `net-mtu`, `net-vpn-adapters` |
| 442 | Windows Recovery Environment (`WinRE`) Partition & `ReAgentC` Repairer (Extended AutoRepair / Imaging) | Built | `sto-winre`, `sto-winre-enable`, `sto-winre-resize` |
| 443 | EFI System Partition (`ESP`) Space Cleaner & `bcdedit` Bootloader Auditor (Extended AutoRepair / SysUtils) | Built | `sto-esp`, `sto-esp-fonts`, `sto-bcd`, `sto-bcd-backup` |
| 444 | RDP `TermService`, CredSSP Encryption Oracle & Black-Screen Session Repairer (Extended Network / Remote) | Built | `net-rdp-check`, `net-rdp-udp-off`, `net-rdp-clip` |
| 445 | Windows Installer (`msiserver`) Stuck Mutex, Error `1719`/`1618` & Orphaned Patch Cleaner (Extended Apps / Aut | Built | `app-msi-busy`, `app-msi-unstick`, `app-msi-orphans` |
| 446 | Group Policy (`GPO`) RSoP & Intune MDM Policy Conflict Diff Inspector (Extended Enterprise / Security) | Built | `sec-gpresult` |
| 447 | Multi-Browser Profile Migrator, Hijack & Extension Auditor (Chrome/Edge/Firefox) (Extended Backup / Security) | Built | `sec-browser-policies`, `sec-browser-policies-clear` |
| 448 | Ghost PnP Device Purger, USB Hub Power-Surge & `USBXHCI` Controller Reset (Extended Drivers / Hardware) | Built | `hw-usb-reset`, `hw-ghost`, `hw-ghost-remove` |
| 449 | Fast Startup (`Hiberboot`) & Fake-Reboot Uptime Diagnostic & Fixer | Built | `hw-faststartup`, `hw-faststartup-off` |
| 450 | Technician Bench Intake & Post-Repair QA Sign-Off Suite | Built | `lab-before`, `lab-after`, `lab-ticket-open`, `lab-ticket-close`, `lab-qa-signoff` |
| 451 | Local Admin Account, `Netplwiz` Auto-Logon & OOBE Provisioning Helper | Built | `sec-local-admins`, `ent-kiosk`, `ent-unattend-gallery`, `sys-autologon`, `sys-autologon-off` |
| 452 | `WinSxS` Component Store Shrinker, `Pending.xml` Lock Breaker & Update Cache Cleaner | Built | `sto-winsxs`, `sto-winsxs-resetbase`, `upd-reset-deep`, `upd-pending` |
| 453 | Locked File / Open Handle Inspector (`RestartManager`) & Safe Unlocker | Built | `sys-file-lock`, `sys-delete-on-reboot` |
| 454 | DNS-over-HTTPS (DoH), `hosts` File Hijack & Split-DNS Latency Inspector | Built | `net-hosts-portproxy`, `net-name-matrix`, `net-split-dns`, `net-dns-cache`, `net-dns-flush`, `net-doh-bypass` |
| 455 | NTFS File/Folder Ownership (`icacls`) & Broken ACL Inheritance Repairer | Built | `sto-takeown` |
| 456 | Online `CHKDSK /scan`, NTFS Dirty-Bit & `$MFT` File-System Health Auditor | Built | `sto-dirty`, `sto-chkdsk-scan`, `sto-chkdsk-loop-fix`, `sto-ntfs-health` |
| 457 | M365 / Intune / Teams Enterprise Endpoint Port & TLS 1.2/1.3 Reachability Matrix | Built | `net-port-matrix`, `net-ms-endpoints`, `sec-cert-urlfetch`, `net-tls-inspect` |
| 458 | RAM Stability, `WHEA` Correctable ECC Error & Pagefile Sizing Tuner | Built | `hw-whea`, `hw-memtest`, `hw-pagefile`, `hw-ram-slots` |
| 459 | Webcam, Microphone & Windows Privacy Capability (`CapabilityAccessManager`) Auditor | Built | `hw-webcam`, `hw-camera-allow`, `hw-frameserver-restart` |
| 460 | Wi-Fi 6/6E `netsh wlan` Channel Overlap, Roaming Aggressiveness & Dropouts Tuner | Built | `net-wifi-scan`, `net-wifi-nic`, `net-nic-power`, `net-wifi-drops` |
| 461 | 100% Disk / High-CPU `svchost` Service Splitter & Bottleneck Profiler | Built | `hw-dpc`, `hw-svchost-top` |
| 462 | Unattended Remote Support Handoff & Quick Assist / ScreenConnect Pre-Flight Checker | Built | `sec-remote-tools`, `ent-remote-agent`, `net-remote-preflight`, `ent-temp-admin` |
| 463 | Offline `DISM /RestoreHealth` Source Auto-Matcher (`install.wim` / `install.esd`) | Built | `sto-dism-source` |

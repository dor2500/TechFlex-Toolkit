#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use eframe::egui;
use std::io::{BufRead, BufReader};
use std::os::windows::process::CommandExt;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::{Arc, Mutex};
use std::thread;

const CREATE_NO_WINDOW: u32 = 0x08000000;

#[derive(Clone, Copy, PartialEq)]
enum Tab {
    Network,
    Diagnostics,
    Software,
    Office,
    IsoUsb,
    Drivers,
    Security,
    Backup,
    Offline,
    SystemUpdates,
}

struct SharedState {
    logs: Vec<String>,
    is_running: bool,
    status: String,
    computer_name: String,
    ipv4: String,
    mac: String,
    windows_ver: String,
}

struct TechFlexRustApp {
    app_root: PathBuf,
    lang_he: bool,
    dark_mode: bool,
    active_tab: Tab,
    shared: Arc<Mutex<SharedState>>,

    // AI / Symptom
    ai_prompt: String,
    // Software
    winstall_cmd: String,
    // Office
    office_ver: usize,
    office_lang: usize,
    office_arch: usize,
    office_key: String,
    // ISO & USB
    iso_os: usize,
    iso_rel: usize,
    iso_lang: usize,
    iso_user: String,
    iso_pass: String,
    iso_bypass: bool,
    iso_oobe: bool,
    iso_debloat: bool,
}

impl TechFlexRustApp {
    fn new(cc: &eframe::CreationContext<'_>, app_root: PathBuf) -> Self {
        // Load Segoe UI so Hebrew & English render cleanly
        let mut fonts = egui::FontDefinitions::default();
        if let Ok(font_bytes) = std::fs::read(r"C:\Windows\Fonts\segoeui.ttf") {
            fonts
                .font_data
                .insert("segoe_ui".to_owned(), egui::FontData::from_owned(font_bytes));
            fonts
                .families
                .entry(egui::FontFamily::Proportional)
                .or_default()
                .insert(0, "segoe_ui".to_owned());
        }
        cc.egui_ctx.set_fonts(fonts);

        let shared = Arc::new(Mutex::new(SharedState {
            logs: vec![format!("[OK] TechFlex Toolkit (Rust Native UI v1.5.12) | Root: {}", app_root.display())],
            is_running: false,
            status: "Ready".to_string(),
            computer_name: std::env::var("COMPUTERNAME").unwrap_or_else(|_| "WORKSTATION".into()),
            ipv4: "...".to_string(),
            mac: "...".to_string(),
            windows_ver: "Windows 10/11".to_string(),
        }));

        let app = Self {
            app_root,
            lang_he: false,
            dark_mode: true,
            active_tab: Tab::Network,
            shared,
            ai_prompt: String::new(),
            winstall_cmd: String::new(),
            office_ver: 0,
            office_lang: 0,
            office_arch: 0,
            office_key: String::new(),
            iso_os: 0,
            iso_rel: 0,
            iso_lang: 0,
            iso_user: "Admin".to_string(),
            iso_pass: String::new(),
            iso_bypass: true,
            iso_oobe: true,
            iso_debloat: true,
        };
        app.refresh_sysinfo();
        app
    }

    fn run_ps(&self, label: &str, ps_body: String) {
        let shared = Arc::clone(&self.shared);
        let root = self.app_root.clone();
        let lbl = label.to_string();

        {
            let mut st = shared.lock().unwrap();
            if st.is_running {
                st.logs.push("[WARN] Another task is currently running.".to_string());
                return;
            }
            st.is_running = true;
            st.status = format!("Running: {}", lbl);
            st.logs.push(format!("[INFO] >>> {}", lbl));
        }

        thread::spawn(move || {
            let modules_dir = root.join("modules");
            let full_script = format!(
                "$ErrorActionPreference='Continue'; \
                . '{}\\sysinfo.ps1'; . '{}\\network.ps1'; . '{}\\apps.ps1'; \
                . '{}\\office.ps1'; . '{}\\sysutils.ps1'; . '{}\\diagnostics.ps1'; \
                . '{}\\ai_agent.ps1'; . '{}\\autorepair.ps1'; . '{}\\iso.ps1'; \
                . '{}\\debloat.ps1'; . '{}\\drivers.ps1'; . '{}\\security.ps1'; \
                . '{}\\backup.ps1'; . '{}\\updates.ps1'; \
                $logCb = {{ param($m,$l='INFO') Write-Host \"[$l] $m\" }}; \
                {}",
                modules_dir.display(), modules_dir.display(), modules_dir.display(),
                modules_dir.display(), modules_dir.display(), modules_dir.display(),
                modules_dir.display(), modules_dir.display(), modules_dir.display(),
                modules_dir.display(), modules_dir.display(), modules_dir.display(),
                modules_dir.display(), modules_dir.display(),
                ps_body
            );

            let child = Command::new("powershell.exe")
                .args(["-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", &full_script])
                .stdout(Stdio::piped())
                .stderr(Stdio::piped())
                .creation_flags(CREATE_NO_WINDOW)
                .spawn();

            match child {
                Ok(mut proc) => {
                    if let Some(stdout) = proc.stdout.take() {
                        let reader = BufReader::new(stdout);
                        for line in reader.lines().flatten() {
                            let mut st = shared.lock().unwrap();
                            st.status = line.clone();
                            st.logs.push(line);
                        }
                    }
                    let _ = proc.wait();
                    let mut st = shared.lock().unwrap();
                    st.logs.push(format!("[OK] Finished: {}", lbl));
                    st.status = "Ready".to_string();
                    st.is_running = false;
                }
                Err(e) => {
                    let mut st = shared.lock().unwrap();
                    st.logs.push(format!("[ERR] Failed to launch PowerShell: {}", e));
                    st.status = "Error".to_string();
                    st.is_running = false;
                }
            }
        });
    }

    fn refresh_sysinfo(&self) {
        let shared = Arc::clone(&self.shared);
        let root = self.app_root.clone();
        thread::spawn(move || {
            let cmd = format!(
                ". '{}\\modules\\sysinfo.ps1'; Get-SystemDashboardInfo | ConvertTo-Json -Compress",
                root.display()
            );
            if let Ok(out) = Command::new("powershell.exe")
                .args(["-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", &cmd])
                .creation_flags(CREATE_NO_WINDOW)
                .output()
            {
                if let Ok(txt) = String::from_utf8(out.stdout) {
                    if let Ok(val) = serde_json::from_str::<serde_json::Value>(txt.trim()) {
                        let mut st = shared.lock().unwrap();
                        if let Some(s) = val.get("ComputerName").and_then(|v| v.as_str()) { st.computer_name = s.to_string(); }
                        if let Some(s) = val.get("IPv4").and_then(|v| v.as_str()) { st.ipv4 = s.to_string(); }
                        if let Some(s) = val.get("MAC").and_then(|v| v.as_str()) { st.mac = s.to_string(); }
                        if let Some(s) = val.get("WindowsVersion").and_then(|v| v.as_str()) { st.windows_ver = s.to_string(); }
                    }
                }
            }
        });
    }
}

impl eframe::App for TechFlexRustApp {
    fn update(&mut self, ctx: &egui::Context, _frame: &mut eframe::Frame) {
        if self.dark_mode {
            ctx.set_visuals(egui::Visuals::dark());
        } else {
            ctx.set_visuals(egui::Visuals::light());
        }
        ctx.request_repaint_after(std::time::Duration::from_millis(200));

        let he = self.lang_he;

        // TOP HEADER
        egui::TopBottomPanel::top("header").show(ctx, |ui| {
            ui.add_space(6.0);
            ui.horizontal(|ui| {
                ui.heading(egui::RichText::new("TechFlex Toolkit v1.5.12 (Rust Native UI)").strong().color(egui::Color32::from_rgb(56, 189, 248)));
                ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                    if ui.button(if he { "English / EN" } else { "עברית / HE" }).clicked() {
                        self.lang_he = !self.lang_he;
                    }
                    if ui.button(if self.dark_mode { "Light" } else { "Dark" }).clicked() {
                        self.dark_mode = !self.dark_mode;
                    }
                    if ui.button(if he { "רענן מערכת" } else { "Refresh" }).clicked() {
                        self.refresh_sysinfo();
                    }
                });
            });
            ui.add_space(4.0);
            let st = self.shared.lock().unwrap();
            ui.horizontal(|ui| {
                ui.label(format!("PC: {}", st.computer_name));
                ui.separator();
                ui.label(format!("IPv4: {}", st.ipv4));
                ui.separator();
                ui.label(format!("MAC: {}", st.mac));
                ui.separator();
                ui.label(format!("OS: {}", st.windows_ver));
            });
            ui.add_space(4.0);
        });

        // BOTTOM LIVE CONSOLE
        egui::TopBottomPanel::bottom("console").resizable(true).min_height(150.0).show(ctx, |ui| {
            let (logs, status, running) = {
                let st = self.shared.lock().unwrap();
                (st.logs.clone(), st.status.clone(), st.is_running)
            };
            ui.horizontal(|ui| {
                ui.label(egui::RichText::new(if he { "קונסולת ביצוע חיה" } else { "Live Execution Console" }).strong());
                if running { ui.spinner(); }
                ui.label(status);
                ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                    if ui.button(if he { "נקה לוג" } else { "Clear" }).clicked() {
                        self.shared.lock().unwrap().logs.clear();
                    }
                });
            });
            egui::ScrollArea::vertical().stick_to_bottom(true).max_height(140.0).show(ui, |ui| {
                for line in logs.iter().rev().take(200).rev() {
                    let color = if line.contains("[OK]") {
                        egui::Color32::from_rgb(74, 222, 128)
                    } else if line.contains("[WARN]") {
                        egui::Color32::from_rgb(251, 191, 36)
                    } else if line.contains("[ERR]") {
                        egui::Color32::from_rgb(248, 113, 113)
                    } else {
                        ui.visuals().text_color()
                    };
                    ui.label(egui::RichText::new(line).monospace().color(color));
                }
            });
        });

        // LEFT SIDEBAR
        egui::SidePanel::left("sidebar").min_width(210.0).show(ctx, |ui| {
            ui.add_space(8.0);
            let nav_items = [
                (Tab::Network, if he { "רשת ואבחון" } else { "Network & Ping" }),
                (Tab::Diagnostics, if he { "אבחון עומק + AI" } else { "Deep Diagnostics + AI" }),
                (Tab::Software, if he { "תוכנות + winstall" } else { "Software + winstall" }),
                (Tab::Office, if he { "חבילות אופיס" } else { "Microsoft Office" }),
                (Tab::IsoUsb, if he { "Windows ISO ו-USB" } else { "Windows ISO & USB" }),
                (Tab::Drivers, if he { "דרייברים וחומרה" } else { "Drivers & Hardware" }),
                (Tab::Security, if he { "אבטחה ו-Startup" } else { "Security & Startup" }),
                (Tab::Backup, if he { "גיבוי והעברה" } else { "Backup & Migration" }),
                (Tab::Offline, if he { "תיקיית אופליין" } else { "Offline Repository" }),
                (Tab::SystemUpdates, if he { "מערכת, עדכונים ודיבלוט" } else { "System, Updates & Debloat" }),
            ];
            for (tab, label) in nav_items {
                if ui.selectable_label(self.active_tab == tab, label).clicked() {
                    self.active_tab = tab;
                }
            }
        });

        // MAIN CONTENT
        egui::CentralPanel::default().show(ctx, |ui| {
            egui::ScrollArea::vertical().show(ui, |ui| {
                match self.active_tab {
                    Tab::Network => {
                        ui.heading(if he { "תיקון ואבחון רשת" } else { "Network Repair & Diagnostics" });
                        ui.add_space(8.0);
                        ui.horizontal_wrapped(|ui| {
                            if ui.button("Release IP").clicked() { self.run_ps("Release IP", "Invoke-NetReleaseIP -LogCallback $logCb".into()); }
                            if ui.button("Renew IP").clicked() { self.run_ps("Renew IP", "Invoke-NetRenewIP -LogCallback $logCb".into()); }
                            if ui.button("Flush DNS").clicked() { self.run_ps("Flush DNS", "Invoke-NetFlushDNS -LogCallback $logCb".into()); }
                            if ui.button("Full Network Reset").clicked() { self.run_ps("Full Network Reset", "Invoke-NetFullReset -LogCallback $logCb".into()); }
                            if ui.button("Quick Ping Test").clicked() { self.run_ps("Ping Test", "Invoke-NetPingTest -LogCallback $logCb".into()); }
                            if ui.button("ncpa.cpl").clicked() { let _ = Command::new("cmd").args(["/c", "start", "ncpa.cpl"]).creation_flags(CREATE_NO_WINDOW).spawn(); }
                        });
                    }
                    Tab::Diagnostics => {
                        ui.heading(if he { "אבחון עומק, BSOD וסוכן AI מקומי" } else { "Deep Diagnostics, BSOD & Offline AI Agent" });
                        ui.add_space(8.0);
                        ui.horizontal(|ui| {
                            if ui.button(if he { "הרץ סריקת עומק" } else { "Run Full Deep Scan" }).clicked() {
                                let root = self.app_root.display().to_string();
                                let lang = if he { "he" } else { "en" };
                                self.run_ps("Deep Scan + AI", format!("$r = Invoke-DeepSystemDiagnostics -LogCallback $logCb; $a = Invoke-AiDiagnosticAgent -AppRoot '{}' -Report $r -Lang '{}' -LogCallback $logCb; Write-Host $a.SummaryText", root, lang));
                            }
                            if ui.button(if he { "סרוק ותקן אוטומטית" } else { "Auto-Fix Issues" }).clicked() {
                                self.run_ps("Auto-Fix", "$r = Invoke-DeepSystemDiagnostics -LogCallback $logCb; $f = @(Get-FixableSystemIssues -DiagReport $r -LogCallback $logCb); if ($f.Count -gt 0) { Invoke-AutoFixPlan -Fixes $f -LogCallback $logCb }".into());
                            }
                        });
                        ui.add_space(8.0);
                        ui.horizontal(|ui| {
                            ui.label(if he { "תאר תקלה ל-AI (ללא API):" } else { "Ask AI (Zero API):" });
                            ui.text_edit_singleline(&mut self.ai_prompt);
                            if ui.button(if he { "שלח ל-AI" } else { "Ask AI" }).clicked() {
                                let root = self.app_root.display().to_string();
                                let lang = if he { "he" } else { "en" };
                                let q = self.ai_prompt.replace('\'', "''");
                                self.run_ps("AI Symptom Check", format!("$res = Invoke-LocalAiSymptomCheck -AppRoot '{}' -UserPrompt '{}' -Lang '{}' -LogCallback $logCb; Write-Host $res.AiResult.SummaryText", root, q, lang));
                            }
                        });
                    }
                    Tab::Software => {
                        ui.heading(if he { "התקנות תוכנה, חבילת טכנאי ו-winstall" } else { "Software, Tech Pack & winstall.app" });
                        ui.add_space(8.0);
                        if ui.button(if he { "התקן חבילת טכנאי (Sysinternals, DDU, BlueScreenView, CrystalDiskInfo, WizTree, 7zip...)" } else { "Install Core Tech Pack (Sysinternals, DDU, BlueScreenView, CrystalDiskInfo, WizTree, 7zip...)" }).clicked() {
                            let off = self.app_root.join("OfflineApps").display().to_string();
                            self.run_ps("Install Tech Pack", format!("foreach ($a in (Get-TechFlexAppCatalog | Where-Object {{ $_.TechPack }})) {{ Install-ToolkitApp -App $a -OfflineDir '{}' -LogCallback $logCb | Out-Null }}", off));
                        }
                        ui.add_space(8.0);
                        ui.horizontal(|ui| {
                            ui.label("winstall.app:");
                            ui.text_edit_singleline(&mut self.winstall_cmd);
                            if ui.button(if he { "הרץ winstall" } else { "Run winstall" }).clicked() {
                                let off = self.app_root.join("OfflineApps").display().to_string();
                                let txt = self.winstall_cmd.replace('\'', "''");
                                self.run_ps("winstall Bundle", format!("Install-WinstallBundle -InputText '{}' -OfflineDir '{}' -LogCallback $logCb | Out-Null", txt, off));
                            }
                        });
                    }
                    Tab::Office => {
                        ui.heading("Microsoft Office Deployment (2013–2024 / M365)");
                        ui.add_space(8.0);
                        let vers = ["M365 (O365ProPlusRetail)", "2024 (ProPlus2024Volume)", "2021 (ProPlus2021Volume)", "2019 (ProPlus2019Volume)", "2016 (ProPlusRetail)", "2013 (ProPlusRetail)"];
                        egui::ComboBox::from_label("Version").selected_text(vers[self.office_ver]).show_ui(ui, |ui| {
                            for (i, v) in vers.iter().enumerate() { ui.selectable_value(&mut self.office_ver, i, *v); }
                        });
                        ui.horizontal(|ui| {
                            ui.label("Product Key:");
                            ui.text_edit_singleline(&mut self.office_key);
                        });
                        ui.horizontal(|ui| {
                            if ui.button("Install Office").clicked() {
                                let key = self.office_key.replace('\'', "''");
                                let (vid, pid, ch) = match self.office_ver {
                                    0 => ("M365", "O365ProPlusRetail", "Current"),
                                    1 => ("2024", "ProPlus2024Volume", "PerpetualVL2024"),
                                    2 => ("2021", "ProPlus2021Volume", "PerpetualVL2021"),
                                    3 => ("2019", "ProPlus2019Volume", "PerpetualVL2019"),
                                    4 => ("2016", "ProPlusRetail", "Broad"),
                                    _ => ("2013", "ProPlusRetail", "Current"),
                                };
                                self.run_ps("Deploy Office", format!("$xml = New-TechFlexOfficeXml -VersionId '{}' -ProductId '{}' -Channel '{}' -ProductKey '{}'; Invoke-OfficeDeployment -Engine 'ODT' -XmlContent $xml -Mode 'Configure' -LogCallback {{ param($m) Write-Host $m }}", vid, pid, ch, key));
                            }
                            if ui.button("Scrub Existing Office").clicked() {
                                self.run_ps("Scrub Office", "Invoke-TechFlexOfficeScrub -WorkDir (Join-Path $env:TEMP 'TechFlexOffice') -LogCallback $logCb".into());
                            }
                        });
                    }
                    Tab::IsoUsb => {
                        ui.heading(if he { "הורדת Windows ISO וצריבה / Custom ISO" } else { "Windows ISO Downloader & Custom USB Builder" });
                        ui.add_space(8.0);
                        let os_list = ["Win11", "Win10", "Win81", "Srv2025", "Srv2022", "Srv2019"];
                        let rels = ["Latest", "26H2", "25H2", "24H2", "23H2", "22H2", "21H2"];
                        let langs = ["English", "Hebrew"];
                        egui::ComboBox::from_label("OS").selected_text(os_list[self.iso_os]).show_ui(ui, |ui| {
                            for (i, o) in os_list.iter().enumerate() { ui.selectable_value(&mut self.iso_os, i, *o); }
                        });
                        egui::ComboBox::from_label("Exact Release / Build").selected_text(rels[self.iso_rel]).show_ui(ui, |ui| {
                            for (i, r) in rels.iter().enumerate() { ui.selectable_value(&mut self.iso_rel, i, *r); }
                        });
                        egui::ComboBox::from_label("Language").selected_text(langs[self.iso_lang]).show_ui(ui, |ui| {
                            for (i, l) in langs.iter().enumerate() { ui.selectable_value(&mut self.iso_lang, i, *l); }
                        });
                        ui.checkbox(&mut self.iso_bypass, "Bypass Win11 TPM / SecureBoot / RAM / CPU");
                        ui.checkbox(&mut self.iso_oobe, "Skip OOBE & Microsoft Account (BypassNRO)");
                        ui.checkbox(&mut self.iso_debloat, "Auto-Debloat on First Boot");
                        ui.horizontal(|ui| {
                            ui.label("Local User:");
                            ui.text_edit_singleline(&mut self.iso_user);
                            ui.label("Password:");
                            ui.text_edit_singleline(&mut self.iso_pass);
                        });
                        if ui.button("Download ISO").clicked() {
                            let os_id = os_list[self.iso_os];
                            let rel = rels[self.iso_rel];
                            let lng = langs[self.iso_lang];
                            let out = self.app_root.join("OfflineISOs").display().to_string();
                            self.run_ps("Download ISO", format!("$item = Get-WindowsIsoCatalog | Where-Object {{ $_.Id -eq '{}' }} | Select-Object -First 1; Invoke-DownloadWindowsIso -CatalogItem $item -Release '{}' -Language '{}' -OutDir '{}' -LogCallback $logCb", os_id, rel, lng, out));
                        }
                    }
                    Tab::Drivers => {
                        ui.heading(if he { "דרייברים, BIOS וזיהוי חומרה" } else { "Drivers, BIOS & Hardware Inventory" });
                        if ui.button("Show Full Hardware & License Inventory").clicked() {
                            self.run_ps("Hardware Inventory", "Get-FullHardwareInventory | ForEach-Object { Write-Host \"[$($_.Category)] $($_.Component): $($_.Value)\" }".into());
                        }
                    }
                    Tab::Security => {
                        ui.heading(if he { "אבטחה, תוכניות הפעלה ומשתמשים" } else { "Security, Startup & Local Users" });
                        ui.horizontal(|ui| {
                            if ui.button("Defender Quick Scan").clicked() { self.run_ps("Defender Scan", "Invoke-DefenderQuickScan -LogCallback $logCb".into()); }
                            if ui.button("Enable All Firewalls").clicked() { self.run_ps("Enable Firewalls", "Enable-AllFirewallProfiles -LogCallback $logCb".into()); }
                        });
                    }
                    Tab::Backup => {
                        ui.heading(if he { "גיבוי, נקודת שחזור והעברה" } else { "Backup, Restore Point & Migration" });
                        ui.horizontal(|ui| {
                            if ui.button("Create Restore Point").clicked() { self.run_ps("Restore Point", "Invoke-CreateRestorePoint -LogCallback $logCb".into()); }
                            if ui.button("Export Wi-Fi Profiles").clicked() {
                                let out = self.app_root.join("WifiProfiles.txt").display().to_string();
                                self.run_ps("Export Wi-Fi", format!("Export-WifiProfilesBackup -OutTxtPath '{}' -LogCallback $logCb", out));
                            }
                        });
                    }
                    Tab::Offline => {
                        ui.heading(if he { "מאגר אופליין" } else { "Offline Repository" });
                        if ui.button("Open OfflineApps Folder").clicked() {
                            let p = self.app_root.join("OfflineApps").display().to_string();
                            let _ = Command::new("explorer.exe").arg(p).spawn();
                        }
                    }
                    Tab::SystemUpdates => {
                        ui.heading(if he { "כלי מערכת, עדכונים ודיבלוט" } else { "System Tools, Update Control & Debloat" });
                        ui.horizontal_wrapped(|ui| {
                            if ui.button("SFC /scannow").clicked() { self.run_ps("SFC", "Invoke-SfcScan -LogCallback $logCb".into()); }
                            if ui.button("DISM /RestoreHealth").clicked() { self.run_ps("DISM", "Invoke-DismRestoreHealth -LogCallback $logCb".into()); }
                            if ui.button("Reset Windows Update").clicked() { self.run_ps("Reset WU", "Invoke-ResetWindowsUpdate -LogCallback $logCb".into()); }
                            if ui.button("Pause WU (35 Days)").clicked() { self.run_ps("Pause WU", "Set-WindowsUpdatesPaused -Days 35 -LogCallback $logCb".into()); }
                            if ui.button("Resume WU").clicked() { self.run_ps("Resume WU", "Resume-WindowsUpdates -LogCallback $logCb".into()); }
                            if ui.button("Block Driver Updates").clicked() { self.run_ps("Block Driver WU", "Set-DriverUpdatesBlocked -Block $true -LogCallback $logCb".into()); }
                            if ui.button("Disable Auto-Reboot").clicked() { self.run_ps("Disable Auto-Reboot", "Set-NoAutoRebootPolicy -DisableReboot $true -LogCallback $logCb".into()); }
                            if ui.button("Update All Apps (winget)").clicked() { self.run_ps("winget upgrade --all", "Invoke-WingetUpgradeAll -LogCallback $logCb".into()); }
                            if ui.button("Safe Windows Debloat").clicked() { self.run_ps("Debloat", "Invoke-WindowsDebloat -LogCallback $logCb".into()); }
                        });
                    }
                }
            });
        });
    }
}

fn resolve_app_root() -> PathBuf {
    if let Ok(exe) = std::env::current_exe() {
        if let Some(dir) = exe.parent() {
            if dir.join("modules").exists() {
                return dir.to_path_buf();
            }
            if let Some(p1) = dir.parent().and_then(|d| d.parent()).and_then(|d| d.parent()) {
                if p1.join("modules").exists() {
                    return p1.to_path_buf();
                }
            }
        }
    }
    Path::new(".").to_path_buf()
}

fn main() -> eframe::Result<()> {
    let app_root = resolve_app_root();
    let options = eframe::NativeOptions {
        viewport: egui::ViewportBuilder::default().with_inner_size([1160.0, 760.0]),
        ..Default::default()
    };
    eframe::run_native(
        "TechFlex Toolkit (Rust Native UI)",
        options,
        Box::new(move |cc| Ok(Box::new(TechFlexRustApp::new(cc, app_root)))),
    )
}

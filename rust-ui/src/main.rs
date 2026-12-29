#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod native;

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
    CmdHub,
    Offline,
    SystemUpdates,
    Pro,
    Native,
}

// One Pro tool, read from modules/pro.ps1 (the same 570 tools as the WPF Pro Tools page).
#[derive(Clone)]
struct ProItem {
    id: String,
    cat: String,
    mode: String,
    sensitive: bool,
    en: String,
    he: String,
    plan: String,
    params: Vec<String>,
}

fn json_str(v: &serde_json::Value, k: &str) -> String {
    v.get(k).and_then(|x| x.as_str()).unwrap_or("").to_string()
}

fn ps_quote(s: &str) -> String {
    s.replace('\'', "''")
}

struct SharedState {
    logs: Vec<String>,
    is_running: bool,
    task_started: Option<std::time::Instant>,
    status: String,
    computer_name: String,
    ipv4: String,
    mac: String,
    windows_ver: String,
    is_online: bool,
    is_admin: bool,
    pro_items: Vec<ProItem>,
    pro_loading: bool,
    pro_error: String,
    native_busy: bool,
}

struct TechFlexRustApp {
    ctx: egui::Context,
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
    iso_arch: usize,
    iso_user: String,
    iso_pass: String,
    iso_src_path: String,
    iso_out_path: String,
    iso_disk_num: String,
    iso_bypass: bool,
    iso_oobe: bool,
    iso_debloat: bool,
    // CmdHub
    cmd_custom: String,
    cmd_is_ps: bool,
    // Pro Tools
    pro_search: String,
    pro_cat: String,
    pro_sel: Option<String>,
    pro_dry: bool,
    pro_args: Vec<(String, String)>,
    pro_confirm: bool,
    pro_focus: bool,
    // Native checks
    nat_host: String,
    nat_ports: String,
    nat_file: String,
    nat_dir: String,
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
            fonts
                .families
                .entry(egui::FontFamily::Monospace)
                .or_default()
                .push("segoe_ui".to_owned());
        }
        if let Ok(cour_bytes) = std::fs::read(r"C:\Windows\Fonts\cour.ttf") {
            fonts
                .font_data
                .insert("courier_new".to_owned(), egui::FontData::from_owned(cour_bytes));
            fonts
                .families
                .entry(egui::FontFamily::Monospace)
                .or_default()
                .insert(0, "courier_new".to_owned());
        }
        cc.egui_ctx.set_fonts(fonts);

        let shared = Arc::new(Mutex::new(SharedState {
            logs: vec![format!("[OK] TechFlex Toolkit (Rust Native UI v1.12.1) | Root: {}", app_root.display())],
            is_running: false,
            task_started: None,
            status: "Ready".to_string(),
            computer_name: std::env::var("COMPUTERNAME").unwrap_or_else(|_| "WORKSTATION".into()),
            ipv4: "...".to_string(),
            mac: "...".to_string(),
            windows_ver: "Windows 10/11".to_string(),
            is_online: true,
            is_admin: false,
            pro_items: Vec::new(),
            pro_loading: false,
            pro_error: String::new(),
            native_busy: false,
        }));

        let app = Self {
            ctx: cc.egui_ctx.clone(),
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
            iso_arch: 0,
            iso_user: "Admin".to_string(),
            iso_pass: String::new(),
            iso_src_path: String::new(),
            iso_out_path: String::new(),
            iso_disk_num: "1".to_string(),
            iso_bypass: true,
            iso_oobe: true,
            iso_debloat: true,
            cmd_custom: "ipconfig /all".to_string(),
            cmd_is_ps: false,
            pro_search: String::new(),
            pro_cat: String::new(),
            pro_sel: None,
            pro_dry: false,
            pro_args: Vec::new(),
            pro_confirm: false,
            pro_focus: false,
            nat_host: "127.0.0.1".to_string(),
            nat_ports: "21,22,53,80,135,139,443,445,3389,5985,8080,9100".to_string(),
            nat_file: String::new(),
            nat_dir: std::env::var("USERPROFILE").unwrap_or_else(|_| "C:\\".to_string()),
        };
        app.refresh_sysinfo();
        app
    }

    fn run_ps(&self, label: &str, ps_body: String) {
        let shared = Arc::clone(&self.shared);
        let root = self.app_root.clone();
        let ctx = self.ctx.clone();
        let lbl = label.to_string();

        {
            let mut st = shared.lock().unwrap();
            if st.is_running {
                st.logs.push("[WARN] Another task is currently running.".to_string());
                return;
            }
            st.is_running = true;
            st.task_started = Some(std::time::Instant::now());
            st.status = format!("Running: {}", lbl);
            st.logs.push(format!("[INFO] >>> {}", lbl));
        }
        ctx.request_repaint();

        thread::spawn(move || {
            let modules_dir = ps_quote(&root.join("modules").display().to_string());
            let full_script = format!(
                "$ErrorActionPreference='Continue'; \
                . '{m}\\sysinfo.ps1'; . '{m}\\network.ps1'; . '{m}\\apps.ps1'; \
                . '{m}\\office.ps1'; . '{m}\\sysutils.ps1'; . '{m}\\diagnostics.ps1'; \
                . '{m}\\ai_agent.ps1'; . '{m}\\autorepair.ps1'; . '{m}\\iso.ps1'; \
                . '{m}\\debloat.ps1'; . '{m}\\drivers.ps1'; . '{m}\\security.ps1'; \
                . '{m}\\backup.ps1'; . '{m}\\updates.ps1'; . '{m}\\cmdhub.ps1'; \
                $logCb = {{ param($m,$l='INFO') Write-Host \"[$l] $m\" }}; \
                {body}",
                m = modules_dir,
                body = ps_body
            );

            let child = Command::new("powershell.exe")
                .args(["-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", &full_script])
                .stdout(Stdio::piped())
                .stderr(Stdio::piped())
                .creation_flags(CREATE_NO_WINDOW)
                .spawn();

            match child {
                Ok(mut proc) => {
                    let stderr_handle = proc.stderr.take().map(|stderr| {
                        let sh_err = Arc::clone(&shared);
                        let ctx_err = ctx.clone();
                        thread::spawn(move || {
                            let reader = BufReader::new(stderr);
                            for line in reader.lines().flatten() {
                                let t = line.trim().to_string();
                                if !t.is_empty() {
                                    let mut st = sh_err.lock().unwrap();
                                    st.logs.push(format!("[ERR] {}", t));
                                    if st.logs.len() > 2000 { st.logs.drain(0..400); }
                                    ctx_err.request_repaint();
                                }
                            }
                        })
                    });

                    if let Some(stdout) = proc.stdout.take() {
                        let reader = BufReader::new(stdout);
                        for line in reader.lines().flatten() {
                            let mut st = shared.lock().unwrap();
                            st.status = line.clone();
                            st.logs.push(line);
                            if st.logs.len() > 2000 { st.logs.drain(0..400); }
                            ctx.request_repaint();
                        }
                    }
                    if let Some(h) = stderr_handle { let _ = h.join(); }
                    let exit_ok = proc.wait().map(|s| s.success()).unwrap_or(false);
                    let mut st = shared.lock().unwrap();
                    if exit_ok {
                        st.logs.push(format!("[OK] Finished: {}", lbl));
                        st.status = "Ready".to_string();
                    } else {
                        st.logs.push(format!("[WARN] Finished with non-zero exit status: {}", lbl));
                        st.status = "Finished (Warnings)".to_string();
                    }
                    st.is_running = false;
                    st.task_started = None;
                    ctx.request_repaint();
                }
                Err(e) => {
                    let mut st = shared.lock().unwrap();
                    st.logs.push(format!("[ERR] Failed to launch PowerShell: {}", e));
                    st.status = "Error".to_string();
                    st.is_running = false;
                    st.task_started = None;
                    ctx.request_repaint();
                }
            }
        });
    }

    fn run_native<F: FnOnce() -> Vec<String> + Send + 'static>(&self, label: &str, f: F) {
        {
            let mut st = self.shared.lock().unwrap();
            if st.native_busy { st.logs.push("[WARN] A native check is already running.".into()); return; }
            st.native_busy = true;
            st.logs.push(format!("[Native] {} ...", label));
        }
        let shared = Arc::clone(&self.shared);
        let ctx = self.ctx.clone();
        let label = label.to_string();
        thread::spawn(move || {
            let t0 = std::time::Instant::now();
            let lines = f();
            let mut st = shared.lock().unwrap();
            for l in lines { st.logs.push(l); }
            st.logs.push(format!("[OK] [Native] {} done in {:.1} s", label, t0.elapsed().as_secs_f32()));
            st.native_busy = false;
            ctx.request_repaint();
        });
    }

    fn load_pro(&self) {
        {
            let mut st = self.shared.lock().unwrap();
            if st.pro_loading || !st.pro_items.is_empty() { return; }
            st.pro_loading = true;
        }
        let shared = Arc::clone(&self.shared);
        let ctx = self.ctx.clone();
        let pro = ps_quote(&self.app_root.join("modules").join("pro.ps1").display().to_string());
        thread::spawn(move || {
            let script = format!(
                "[Console]::OutputEncoding = [Text.Encoding]::UTF8; . '{}'; ConvertTo-Json -Depth 3 -Compress @(Get-TfxProFeatures | Select-Object Id, Cat, Mode, Sensitive, En, He, Plan, @{{ n = 'Params'; e = {{ @($_.Params) }} }})",
                pro
            );
            let out = Command::new("powershell.exe")
                .args(["-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", &script])
                .creation_flags(CREATE_NO_WINDOW)
                .output();
            let mut st = shared.lock().unwrap();
            st.pro_loading = false;
            match out {
                Ok(o) => {
                    let txt = String::from_utf8_lossy(&o.stdout).to_string();
                    match serde_json::from_str::<serde_json::Value>(txt.trim()) {
                        Ok(serde_json::Value::Array(arr)) => {
                            st.pro_items = arr.iter().map(|v| ProItem {
                                id: json_str(v, "Id"),
                                cat: json_str(v, "Cat"),
                                mode: json_str(v, "Mode"),
                                sensitive: v.get("Sensitive").and_then(|x| x.as_bool()).unwrap_or(false),
                                en: json_str(v, "En"),
                                he: json_str(v, "He"),
                                plan: json_str(v, "Plan"),
                                params: match v.get("Params") {
                                    Some(serde_json::Value::Array(a)) => a.iter().filter_map(|x| x.as_str().map(|s| s.to_string())).collect(),
                                    Some(serde_json::Value::String(s1)) if !s1.is_empty() => vec![s1.clone()],
                                    _ => Vec::new(),
                                },
                            }).collect();
                            let n = st.pro_items.len();
                            st.logs.push(format!("[OK] Pro Tools: {} tools loaded", n));
                        }
                        _ => {
                            st.pro_error = format!("Could not read the Pro tools list. {}", String::from_utf8_lossy(&o.stderr).lines().next().unwrap_or(""));
                        }
                    }
                }
                Err(e) => { st.pro_error = format!("Failed to launch PowerShell: {}", e); }
            }
            ctx.request_repaint();
        });
    }

    fn run_pro(&self, item: &ProItem, dry: bool, args: &[(String, String)]) {
        let pro = ps_quote(&self.app_root.join("modules").join("pro.ps1").display().to_string());
        let mut h = String::from("$a = @{}; ");
        for (k, v) in args {
            if !v.trim().is_empty() {
                h.push_str(&format!("$a['{}'] = '{}'; ", ps_quote(k), ps_quote(v.trim())));
            }
        }
        let body = format!(
            ". '{}'; {}(Invoke-TfxPro -Id '{}' -DryRun:${} -Arguments $a) -split \"`r?`n\" | ForEach-Object {{ Write-Host $_ }}",
            pro, h, ps_quote(&item.id), if dry { "true" } else { "false" }
        );
        let label = format!("Pro: {}{}", item.id, if dry { " (dry-run)" } else { "" });
        self.run_ps(&label, body);
    }

    fn refresh_sysinfo(&self) {
        let shared = Arc::clone(&self.shared);
        let root = self.app_root.clone();
        let ctx = self.ctx.clone();
        thread::spawn(move || {
            let cmd = format!(
                ". '{}\\modules\\sysinfo.ps1'; Get-SystemDashboardInfo | ConvertTo-Json -Compress",
                ps_quote(&root.display().to_string())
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
                        if let Some(b) = val.get("IsOnline").and_then(|v| v.as_bool()) { st.is_online = b; }
                        if let Some(b) = val.get("IsAdmin").and_then(|v| v.as_bool()) { st.is_admin = b; }
                        ctx.request_repaint();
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

        // Keyboard shortcuts: F5 refresh, Ctrl+L clear, Ctrl+1..9 switch tabs
        let ctrl_k = ctx.input(|i| i.modifiers.ctrl && i.key_pressed(egui::Key::K));
        if ctrl_k { self.active_tab = Tab::Pro; self.pro_focus = true; }
        let (f5, ctrl_l, num_key) = ctx.input(|i| {
            let f5 = i.key_pressed(egui::Key::F5);
            let ctrl_l = i.modifiers.ctrl && i.key_pressed(egui::Key::L);
            let mut n = None;
            if i.modifiers.ctrl {
                let keys = [
                    egui::Key::Num1, egui::Key::Num2, egui::Key::Num3,
                    egui::Key::Num4, egui::Key::Num5, egui::Key::Num6,
                    egui::Key::Num7, egui::Key::Num8, egui::Key::Num9,
                ];
                for (idx, k) in keys.iter().enumerate() {
                    if i.key_pressed(*k) { n = Some(idx); break; }
                }
            }
            (f5, ctrl_l, n)
        });
        if f5 { self.refresh_sysinfo(); }
        if ctrl_l { self.shared.lock().unwrap().logs.clear(); }
        if let Some(idx) = num_key {
            let tabs = [
                Tab::Network, Tab::Diagnostics, Tab::Software, Tab::Office,
                Tab::IsoUsb, Tab::Drivers, Tab::Security, Tab::Backup, Tab::CmdHub,
            ];
            if let Some(t) = tabs.get(idx) { self.active_tab = *t; }
        }

        let he = self.lang_he;

        // TOP HEADER
        egui::TopBottomPanel::top("header").show(ctx, |ui| {
            ui.add_space(6.0);
            ui.horizontal(|ui| {
                ui.heading(egui::RichText::new("TechFlex Toolkit v1.12.1 (Rust Native UI)").strong().color(egui::Color32::from_rgb(56, 189, 248)));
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
                ui.separator();
                let net_txt = if st.is_online { if he { "מחובר" } else { "Online" } } else { if he { "אופליין" } else { "Offline" } };
                let net_col = if st.is_online { egui::Color32::from_rgb(74, 222, 128) } else { egui::Color32::from_rgb(251, 191, 36) };
                ui.label(egui::RichText::new(net_txt).strong().color(net_col));
                ui.separator();
                let adm_txt = if st.is_admin { "Admin" } else { "User" };
                ui.label(egui::RichText::new(adm_txt).color(if st.is_admin { egui::Color32::from_rgb(56, 189, 248) } else { egui::Color32::from_rgb(248, 113, 113) }));
            });
            ui.add_space(4.0);
        });

        // BOTTOM LIVE CONSOLE
        egui::TopBottomPanel::bottom("console").resizable(true).min_height(155.0).show(ctx, |ui| {
            let (logs, status, running, started) = {
                let st = self.shared.lock().unwrap();
                (st.logs.clone(), st.status.clone(), st.is_running, st.task_started)
            };
            ui.horizontal(|ui| {
                ui.label(egui::RichText::new(if he { "קונסולת ביצוע חיה" } else { "Live Execution Console" }).strong());
                if running {
                    ui.spinner();
                    if let Some(t0) = started {
                        let secs = t0.elapsed().as_secs();
                        ui.label(egui::RichText::new(format!("{:02}:{:02}", secs / 60, secs % 60)).monospace().color(egui::Color32::from_rgb(56, 189, 248)));
                    }
                }
                ui.label(status);
                ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                    if ui.button(if he { "נקה לוג" } else { "Clear" }).clicked() {
                        self.shared.lock().unwrap().logs.clear();
                    }
                    if ui.button(if he { "העתק לוג" } else { "Copy Log" }).clicked() {
                        ctx.copy_text(logs.join("\n"));
                    }
                });
            });
            if running {
                let t = started.map(|s| (s.elapsed().as_secs_f32() * 0.6) % 1.0).unwrap_or(0.5);
                ui.add(egui::ProgressBar::new(t).desired_height(4.0).animate(true));
            }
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

        // SIDEBAR (Right in Hebrew RTL, Left in English LTR)
        let nav_items = [
            (Tab::Network, if he { "רשת ואבחון" } else { "Network & Ping" }),
            (Tab::Diagnostics, if he { "אבחון עומק + AI" } else { "Deep Diagnostics + AI" }),
            (Tab::Software, if he { "תוכנות + winstall" } else { "Software + winstall" }),
            (Tab::Office, if he { "חבילות אופיס" } else { "Microsoft Office" }),
            (Tab::IsoUsb, if he { "Windows ISO ו-USB" } else { "Windows ISO & USB" }),
            (Tab::Drivers, if he { "דרייברים וחומרה" } else { "Drivers & Hardware" }),
            (Tab::Security, if he { "אבטחה ו-Startup" } else { "Security & Startup" }),
            (Tab::Backup, if he { "גיבוי והעברה" } else { "Backup & Migration" }),
            (Tab::CmdHub, if he { "פקודות CMD / PS" } else { "CMD & PowerShell Hub" }),
            (Tab::Offline, if he { "תיקיית אופליין" } else { "Offline Repository" }),
            (Tab::SystemUpdates, if he { "מערכת, עדכונים ודיבלוט" } else { "System, Updates & Debloat" }),
            (Tab::Pro, if he { "כלי Pro (Ctrl+K)" } else { "Pro Tools (Ctrl+K)" }),
            (Tab::Native, if he { "בדיקות מהירות (Rust)" } else { "Fast native checks" }),
        ];
        let side_panel = if he { egui::SidePanel::right("sidebar") } else { egui::SidePanel::left("sidebar") };
        side_panel.min_width(210.0).show(ctx, |ui| {
            ui.add_space(8.0);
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
                            if ui.button("DNS Benchmark").clicked() { self.run_ps("DNS Benchmark", "Invoke-DnsLatencyBenchmark -LogCallback $logCb | Out-Null".into()); }
                            if ui.button("Apply Cloudflare DNS (1.1.1.1)").clicked() { self.run_ps("Set DNS 1.1.1.1", "Set-PrimaryDnsPreset -Preset Cloudflare -LogCallback $logCb | Out-Null".into()); }
                            if ui.button("Apply Google DNS (8.8.8.8)").clicked() { self.run_ps("Set DNS 8.8.8.8", "Set-PrimaryDnsPreset -Preset Google -LogCallback $logCb | Out-Null".into()); }
                            if ui.button("Reset DNS to DHCP").clicked() { self.run_ps("Reset DNS DHCP", "Set-PrimaryDnsPreset -Preset DHCP -LogCallback $logCb | Out-Null".into()); }
                            if ui.button("Wi-Fi Signal & Packet Loss").clicked() { self.run_ps("Wi-Fi & Loss", "Invoke-WifiSignalAndLossCheck -LogCallback $logCb".into()); }
                            if ui.button("Listening TCP Ports").clicked() { self.run_ps("Listening Ports", "Get-ListeningTcpPortsWithProcess | ForEach-Object { Write-Host \"Port $($_.Port) ($($_.Address)) -> $($_.ProcessName) [PID $($_.PID)]\" }".into()); }
                            if ui.button("ncpa.cpl").clicked() { let _ = Command::new("cmd").args(["/c", "start", "ncpa.cpl"]).creation_flags(CREATE_NO_WINDOW).spawn(); }
                        });
                    }
                    Tab::Diagnostics => {
                        ui.heading(if he { "אבחון עומק, BSOD וסוכן AI מקומי" } else { "Deep Diagnostics, BSOD & Offline AI Agent" });
                        ui.add_space(8.0);
                        ui.horizontal(|ui| {
                            if ui.button(if he { "הרץ סריקת עומק" } else { "Run Full Deep Scan" }).clicked() {
                                let root = ps_quote(&self.app_root.display().to_string());
                                let lang = if he { "he" } else { "en" };
                                self.run_ps("Deep Scan + AI", format!("$r = Invoke-DeepSystemDiagnostics -LogCallback $logCb; $a = Invoke-AiDiagnosticAgent -AppRoot '{}' -Report $r -Lang '{}' -LogCallback $logCb; Write-Host $a.SummaryText", root, lang));
                            }
                            if ui.button(if he { "סרוק ותקן אוטומטית" } else { "Auto-Fix Issues" }).clicked() {
                                self.run_ps("Auto-Fix", "$r = Invoke-DeepSystemDiagnostics -LogCallback $logCb; $f = @(Get-FixableSystemIssues -DiagReport $r -LogCallback $logCb); if ($f.Count -gt 0) { Invoke-AutoFixPlan -Fixes $f -LogCallback $logCb }".into());
                            }
                            if ui.button(if he { "ייצא דוח HTML" } else { "Export HTML Report" }).clicked() {
                                let out = ps_quote(&self.app_root.join("TechFlex-Diagnostics.html").display().to_string());
                                let root = ps_quote(&self.app_root.display().to_string());
                                let lang = if he { "he" } else { "en" };
                                self.run_ps("HTML Report", format!("$r = Invoke-DeepSystemDiagnostics -LogCallback $logCb; $a = Invoke-AiDiagnosticAgent -AppRoot '{}' -Report $r -Lang '{}' -LogCallback $logCb; $p = Export-DiagnosticsHtmlReport -Report $r -OutHtmlPath '{}' -AiSummary $a.SummaryText; Start-Process $p; Write-Host \"[OK] Opened $p\"", root, lang, out));
                            }
                            if ui.button("Domain / Entra Status").clicked() {
                                self.run_ps("Domain / Entra", "$d = Get-DomainEntraJoinStatus; Write-Host \"DomainJoined: $($d.DomainJoined) | AzureAdJoined: $($d.AzureAdJoined) | Tenant: $($d.TenantName)\"".into());
                            }
                            if ui.button("Top 24h Event Errors").clicked() {
                                self.run_ps("Top 24h Errors", "Get-TopRecentEventErrors | ForEach-Object { Write-Host \"[$($_.Count)x] $($_.Source)\" }".into());
                            }
                        });
                        ui.add_space(8.0);
                        ui.horizontal(|ui| {
                            ui.label(if he { "תאר תקלה ל-AI (ללא API):" } else { "Ask AI (Zero API):" });
                            ui.text_edit_singleline(&mut self.ai_prompt);
                            if ui.button(if he { "שלח ל-AI" } else { "Ask AI" }).clicked() {
                                let root = ps_quote(&self.app_root.display().to_string());
                                let lang = if he { "he" } else { "en" };
                                let q = ps_quote(&self.ai_prompt);
                                self.run_ps("AI Symptom Check", format!("$res = Invoke-LocalAiSymptomCheck -AppRoot '{}' -UserPrompt '{}' -Lang '{}' -LogCallback $logCb; Write-Host $res.AiResult.SummaryText", root, q, lang));
                            }
                        });
                    }
                    Tab::Software => {
                        ui.heading(if he { "התקנות תוכנה, חבילת טכנאי ו-winstall" } else { "Software, Tech Pack & winstall.app" });
                        ui.add_space(8.0);
                        ui.horizontal_wrapped(|ui| {
                            if ui.button(if he { "התקן חבילת טכנאי (Sysinternals, DDU, BlueScreenView, CrystalDiskInfo, WizTree, 7zip...)" } else { "Install Core Tech Pack (Sysinternals, DDU, BlueScreenView, CrystalDiskInfo, WizTree, 7zip...)" }).clicked() {
                                let off = ps_quote(&self.app_root.join("OfflineApps").display().to_string());
                                self.run_ps("Install Tech Pack", format!("foreach ($a in (Get-TechFlexAppCatalog | Where-Object {{ $_.TechPack }})) {{ Install-ToolkitApp -App $a -OfflineDir '{}' -LogCallback $logCb | Out-Null }}", off));
                            }
                            if ui.button(if he { "תקן / התקן WinGet" } else { "Repair WinGet" }).clicked() {
                                self.run_ps("Repair WinGet", "Repair-WinGetEnvironment -LogCallback $logCb | Out-Null".into());
                            }
                            if ui.button(if he { "תקן Microsoft Store" } else { "Repair MS Store" }).clicked() {
                                self.run_ps("Repair Store", "Invoke-RepairMicrosoftStore -LogCallback $logCb | Out-Null".into());
                            }
                        });
                        ui.add_space(8.0);
                        ui.horizontal(|ui| {
                            ui.label("winstall.app:");
                            ui.text_edit_singleline(&mut self.winstall_cmd);
                            if ui.button(if he { "הרץ winstall" } else { "Run winstall" }).clicked() {
                                let off = ps_quote(&self.app_root.join("OfflineApps").display().to_string());
                                let txt = ps_quote(&self.winstall_cmd);
                                self.run_ps("winstall Bundle", format!("Install-WinstallBundle -InputText '{}' -OfflineDir '{}' -LogCallback $logCb | Out-Null", txt, off));
                            }
                        });
                    }
                    Tab::Office => {
                        ui.heading("Microsoft Office Deployment (2013–2024 / M365)");
                        ui.add_space(8.0);
                        let vers = ["M365 (O365ProPlusRetail)", "2024 (ProPlus2024Volume)", "2021 (ProPlus2021Volume)", "2019 (ProPlus2019Volume)", "2016 (ProPlusRetail)", "2013 (ProPlusRetail)"];
                        let o_langs = ["Hebrew (he-il)", "English (en-us)", "Both (he-il + en-us)"];
                        let o_archs = ["64-bit", "32-bit"];
                        egui::ComboBox::from_label("Version").selected_text(vers[self.office_ver]).show_ui(ui, |ui| {
                            for (i, v) in vers.iter().enumerate() { ui.selectable_value(&mut self.office_ver, i, *v); }
                        });
                        egui::ComboBox::from_label("Language").selected_text(o_langs[self.office_lang]).show_ui(ui, |ui| {
                            for (i, l) in o_langs.iter().enumerate() { ui.selectable_value(&mut self.office_lang, i, *l); }
                        });
                        egui::ComboBox::from_label("Architecture").selected_text(o_archs[self.office_arch]).show_ui(ui, |ui| {
                            for (i, a) in o_archs.iter().enumerate() { ui.selectable_value(&mut self.office_arch, i, *a); }
                        });
                        ui.horizontal(|ui| {
                            ui.label("Product Key:");
                            ui.text_edit_singleline(&mut self.office_key);
                        });
                        ui.horizontal(|ui| {
                            if ui.button("Install Office").clicked() {
                                let key = ps_quote(self.office_key.trim());
                                let (vid, pid, ch, eng) = match self.office_ver {
                                    0 => ("M365", "O365ProPlusRetail", "Current", "ODT"),
                                    1 => ("2024", "ProPlus2024Volume", "PerpetualVL2024", "ODT"),
                                    2 => ("2021", "ProPlus2021Volume", "PerpetualVL2021", "ODT"),
                                    3 => ("2019", "ProPlus2019Volume", "PerpetualVL2019", "ODT"),
                                    4 => ("2016", "ProPlusRetail", "Broad", "ODT"),
                                    _ => ("2013", "ProPlusRetail", "Current", "ODT2013"),
                                };
                                let lang_arr = match self.office_lang {
                                    0 => "@('he-il')",
                                    1 => "@('en-us')",
                                    _ => "@('he-il','en-us')",
                                };
                                let arch = if self.office_arch == 1 { "32" } else { "64" };
                                self.run_ps("Deploy Office", format!("$xml = New-TechFlexOfficeXml -VersionId '{}' -ProductId '{}' -Channel '{}' -Architecture '{}' -Languages {} -ProductKey '{}'; Invoke-OfficeDeployment -Engine '{}' -XmlContent $xml -Mode 'Configure' -LogCallback {{ param($m) Write-Host \"[INFO] $m\" }}", vid, pid, ch, arch, lang_arr, key, eng));
                            }
                            if ui.button("Scrub Existing Office").clicked() {
                                self.run_ps("Scrub Office", "Invoke-TechFlexOfficeScrub -WorkDir (Join-Path $env:TEMP 'TechFlexOffice') -LogCallback $logCb".into());
                            }
                            if ui.button("Quick Repair Office").clicked() {
                                self.run_ps("Office Quick Repair", "Invoke-OfficeRepair -RepairType QuickRepair -LogCallback $logCb | Out-Null".into());
                            }
                            if ui.button("Online Repair Office").clicked() {
                                self.run_ps("Office Online Repair", "Invoke-OfficeRepair -RepairType FullRepair -LogCallback $logCb | Out-Null".into());
                            }
                        });
                    }
                    Tab::IsoUsb => {
                        ui.heading(if he { "הורדת Windows ISO וצריבה / Custom ISO" } else { "Windows ISO Downloader & Custom USB Builder" });
                        ui.add_space(8.0);
                        let os_list = ["Win11", "Win10", "Win81", "Srv2025", "Srv2022", "Srv2019"];
                        let rels = ["Latest", "26H2", "25H2", "24H2", "23H2", "22H2", "21H2"];
                        let langs = ["English", "Hebrew"];
                        let archs = ["x64", "x86", "arm64"];
                        egui::ComboBox::from_label("OS").selected_text(os_list[self.iso_os]).show_ui(ui, |ui| {
                            for (i, o) in os_list.iter().enumerate() { ui.selectable_value(&mut self.iso_os, i, *o); }
                        });
                        egui::ComboBox::from_label("Exact Release / Build").selected_text(rels[self.iso_rel]).show_ui(ui, |ui| {
                            for (i, r) in rels.iter().enumerate() { ui.selectable_value(&mut self.iso_rel, i, *r); }
                        });
                        egui::ComboBox::from_label("Language").selected_text(langs[self.iso_lang]).show_ui(ui, |ui| {
                            for (i, l) in langs.iter().enumerate() { ui.selectable_value(&mut self.iso_lang, i, *l); }
                        });
                        egui::ComboBox::from_label("Arch").selected_text(archs[self.iso_arch]).show_ui(ui, |ui| {
                            for (i, a) in archs.iter().enumerate() { ui.selectable_value(&mut self.iso_arch, i, *a); }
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
                        ui.horizontal(|ui| {
                            ui.label("Source ISO:");
                            ui.text_edit_singleline(&mut self.iso_src_path);
                            ui.label("USB Disk #:");
                            ui.text_edit_singleline(&mut self.iso_disk_num);
                        });
                        ui.horizontal(|ui| {
                            ui.label("Custom Output ISO:");
                            ui.text_edit_singleline(&mut self.iso_out_path);
                        });
                        ui.horizontal_wrapped(|ui| {
                            if ui.button("Download ISO").clicked() {
                                let os_id = os_list[self.iso_os];
                                let rel = rels[self.iso_rel];
                                let lng = langs[self.iso_lang];
                                let arch = archs[self.iso_arch];
                                let out = ps_quote(&self.app_root.join("OfflineISOs").display().to_string());
                                self.run_ps("Download ISO", format!("$item = Get-WindowsIsoCatalog | Where-Object {{ $_.Id -eq '{}' }} | Select-Object -First 1; Invoke-DownloadWindowsIso -CatalogItem $item -Release '{}' -Language '{}' -Architecture '{}' -OutDir '{}' -LogCallback $logCb", os_id, rel, lng, arch, out));
                            }
                            if ui.button("Build Custom .ISO").clicked() {
                                let src = ps_quote(self.iso_src_path.trim());
                                let dst = if self.iso_out_path.trim().is_empty() {
                                    ps_quote(&self.app_root.join("OfflineISOs\\TechFlex-Custom.iso").display().to_string())
                                } else {
                                    ps_quote(self.iso_out_path.trim())
                                };
                                let off = ps_quote(&self.app_root.join("OfflineApps").display().to_string());
                                let arch = if archs[self.iso_arch] == "x86" { "x86" } else if archs[self.iso_arch] == "arm64" { "arm64" } else { "amd64" };
                                self.run_ps("Build Custom ISO", format!("$opts = @{{ BypassWin11=${}; SkipOobe=${}; AutoDebloat=${}; LocalUsername='{}'; LocalPassword='{}'; Architecture='{}'; OfflineAppsDir='{}'; AutoLogon=$true }}; New-CustomWindowsIso -SourceIsoPath '{}' -OutputIsoPath '{}' -CustomOptions $opts -LogCallback $logCb", self.iso_bypass, self.iso_oobe, self.iso_debloat, ps_quote(self.iso_user.trim()), ps_quote(&self.iso_pass), arch, off, src, dst));
                            }
                            if ui.button("Burn Local ISO to USB").clicked() {
                                let src = ps_quote(self.iso_src_path.trim());
                                let dnum: u32 = self.iso_disk_num.trim().parse().unwrap_or(1);
                                let off = ps_quote(&self.app_root.join("OfflineApps").display().to_string());
                                let arch = if archs[self.iso_arch] == "x86" { "x86" } else if archs[self.iso_arch] == "arm64" { "arm64" } else { "amd64" };
                                self.run_ps("Burn ISO to USB", format!("$opts = @{{ BypassWin11=${}; SkipOobe=${}; AutoDebloat=${}; LocalUsername='{}'; LocalPassword='{}'; Architecture='{}'; OfflineAppsDir='{}'; AutoLogon=$true }}; Write-IsoToUsb -IsoPath '{}' -DiskNumber {} -CustomOptions $opts -LogCallback $logCb", self.iso_bypass, self.iso_oobe, self.iso_debloat, ps_quote(self.iso_user.trim()), ps_quote(&self.iso_pass), arch, off, src, dnum));
                            }
                        });
                    }
                    Tab::Drivers => {
                        ui.heading(if he { "דרייברים, לוח אם וזיהוי חומרה" } else { "Drivers, Motherboard & Hardware Inventory" });
                        ui.horizontal_wrapped(|ui| {
                            if ui.button(if he { "סרוק לוח אם ודרייברים" } else { "Scan Motherboard & Drivers" }).clicked() {
                                let root = ps_quote(&self.app_root.display().to_string());
                                self.run_ps("Driver Scan", format!("$s = Invoke-DriverHardwareScan -AppRoot '{}' -LogCallback $logCb; $s.Rows | ForEach-Object {{ Write-Host \"[$($_.Status)] $($_.Category) | $($_.Device) | $($_.CurrentDriver) -> $($_.AvailableUpdate)\" }}", root));
                            }
                            if ui.button(if he { "הורד והתקן חסרים אוטומטית" } else { "Auto-Download & Install Drivers" }).clicked() {
                                let root = ps_quote(&self.app_root.display().to_string());
                                let off = ps_quote(&self.app_root.join("OfflineApps").display().to_string());
                                self.run_ps("Auto-Install Drivers", format!("Invoke-AutoInstallDrivers -AppRoot '{}' -OfflineAppsDir '{}' -LogCallback $logCb | Out-Null", root, off));
                            }
                            if ui.button("Show Full Hardware & License Inventory").clicked() {
                                self.run_ps("Hardware Inventory", "Get-FullHardwareInventory | ForEach-Object { Write-Host \"[$($_.Category)] $($_.Component): $($_.Value)\" }".into());
                            }
                            if ui.button("Backup All Drivers").clicked() {
                                let dst = ps_quote(&self.app_root.join("DriverBackup").display().to_string());
                                self.run_ps("Backup Drivers", format!("Invoke-BackupAllDrivers -DestinationDir '{}' -LogCallback $logCb", dst));
                            }
                        });
                    }
                    Tab::Security => {
                        ui.heading(if he { "אבטחה, תוכניות הפעלה ומשתמשים" } else { "Security, Startup & Local Users" });
                        ui.horizontal(|ui| {
                            if ui.button("Defender Quick Scan").clicked() { self.run_ps("Defender Scan", "Invoke-DefenderQuickScan -LogCallback $logCb".into()); }
                            if ui.button("Enable All Firewalls").clicked() { self.run_ps("Enable Firewalls", "Enable-AllFirewallProfiles -LogCallback $logCb".into()); }
                            if ui.button("Security Summary").clicked() { self.run_ps("Security Summary", "$s = Get-SecurityStatusSummary; Write-Host \"Defender: $($s.Defender) | Firewall: $($s.Firewall) | BitLocker: $($s.BitLocker)\"".into()); }
                            if ui.button("RDP Health Audit").clicked() { self.run_ps("RDP Audit", "Get-RdpHealthAudit -LogCallback $logCb".into()); }
                            if ui.button("Inspect Hosts File").clicked() { self.run_ps("Hosts Audit", "Get-CustomHostsEntries -LogCallback $logCb | Out-Null".into()); }
                        });
                    }
                    Tab::Backup => {
                        ui.heading(if he { "גיבוי, נקודת שחזור והעברה" } else { "Backup, Restore Point & Migration" });
                        ui.horizontal_wrapped(|ui| {
                            if ui.button("Create Restore Point").clicked() { self.run_ps("Restore Point", "Invoke-CreateRestorePoint -LogCallback $logCb".into()); }
                            if ui.button("Export Wi-Fi Profiles").clicked() {
                                let out = ps_quote(&self.app_root.join("WifiProfiles.txt").display().to_string());
                                self.run_ps("Export Wi-Fi", format!("Export-WifiProfilesBackup -OutTxtPath '{}' -LogCallback $logCb", out));
                            }
                            if ui.button("Export Installed Apps CSV").clicked() {
                                let out = ps_quote(&self.app_root.join("InstalledApps.csv").display().to_string());
                                self.run_ps("Export Apps", format!("Export-InstalledAppsList -OutCsvPath '{}' -LogCallback $logCb", out));
                            }
                            if ui.button("Export BitLocker Keys").clicked() {
                                let out = ps_quote(&self.app_root.join("BitLockerKeys.txt").display().to_string());
                                self.run_ps("BitLocker Keys", format!("Export-BitLockerRecoveryKeys -OutTxtPath '{}' -LogCallback $logCb", out));
                            }
                            if ui.button("Export WinGet JSON").clicked() {
                                let out = ps_quote(&self.app_root.join("winget-packages.json").display().to_string());
                                self.run_ps("WinGet Export", format!("Export-WingetBundleJson -OutJsonPath '{}' -LogCallback $logCb", out));
                            }
                            if ui.button(if he { "חבילת גיבוי מלאה לפני פרמוט" } else { "Full Pre-Format Rescue Bundle" }).clicked() {
                                let out = ps_quote(&self.app_root.display().to_string());
                                self.run_ps("Pre-Format Rescue", format!("Invoke-PreFormatRescueBundle -TargetRoot '{}' -LogCallback $logCb", out));
                            }
                        });
                    }
                    Tab::CmdHub => {
                        ui.heading(if he { "מרכז פקודות CMD ו-PowerShell" } else { "CMD & PowerShell Command Hub" });
                        ui.add_space(6.0);
                        ui.horizontal(|ui| {
                            ui.checkbox(&mut self.cmd_is_ps, "PowerShell");
                            ui.text_edit_singleline(&mut self.cmd_custom);
                            if ui.button(if he { "הרץ פקודה" } else { "Run Command" }).clicked() {
                                let shell = if self.cmd_is_ps { "PowerShell" } else { "CMD" };
                                let cmd_txt = ps_quote(self.cmd_custom.trim());
                                self.run_ps("Custom Command", format!("Invoke-TechFlexCustomCommand -CommandText '{}' -ShellType '{}' -LogCallback $logCb", cmd_txt, shell));
                            }
                        });
                        ui.add_space(6.0);
                        if ui.button(if he { "הצג קטלוג פקודות (75+)" } else { "List All 75+ Categorized Commands" }).clicked() {
                            self.run_ps("Command Catalog", "Get-TechFlexCommandCatalog | ForEach-Object { Write-Host \"[$($_.Category) | $($_.Type)] $($_.Command) -- $($_.Description)\" }".into());
                        }
                    }
                    Tab::Offline => {
                        ui.heading(if he { "מאגר אופליין" } else { "Offline Repository" });
                        ui.horizontal_wrapped(|ui| {
                            if ui.button("Open OfflineApps Folder").clicked() {
                                let p = self.app_root.join("OfflineApps");
                                let _ = std::fs::create_dir_all(&p);
                                let _ = Command::new("explorer.exe").arg(p).spawn();
                            }
                            if ui.button("Open OfflineOffice Folder").clicked() {
                                let p = self.app_root.join("OfflineOffice");
                                let _ = std::fs::create_dir_all(&p);
                                let _ = Command::new("explorer.exe").arg(p).spawn();
                            }
                            if ui.button("Open OfflineISOs Folder").clicked() {
                                let p = self.app_root.join("OfflineISOs");
                                let _ = std::fs::create_dir_all(&p);
                                let _ = Command::new("explorer.exe").arg(p).spawn();
                            }
                        });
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
                            if ui.button("Pin Win11 24H2").clicked() { self.run_ps("Pin 24H2", "Set-TargetReleaseVersionPolicy -TargetRelease '24H2' -LogCallback $logCb".into()); }
                            if ui.button("Pin Win11 25H2").clicked() { self.run_ps("Pin 25H2", "Set-TargetReleaseVersionPolicy -TargetRelease '25H2' -LogCallback $logCb".into()); }
                            if ui.button("Reset Print Spooler").clicked() { self.run_ps("Reset Spooler", "Invoke-ResetPrintSpooler -LogCallback $logCb".into()); }
                            if ui.button("NTP Time Sync").clicked() { self.run_ps("Time Sync", "Invoke-TimeSyncRepair -LogCallback $logCb".into()); }
                            if ui.button("Ultimate Performance Power").clicked() { self.run_ps("Ultimate Power", "Set-TechFlexPowerPlan -Plan UltimatePerformance -LogCallback $logCb".into()); }
                            if ui.button("Disable Hibernation (Free SSD)").clicked() { self.run_ps("Disable Hibernation", "Set-HibernationEnabled -Enable $false -LogCallback $logCb".into()); }
                            if ui.button("Deep Cache Cleanup").clicked() { self.run_ps("Deep Cache", "Invoke-DeepCacheCleanup -LogCallback $logCb".into()); }
                            if ui.button("Safe Windows Debloat").clicked() { self.run_ps("Debloat", "Invoke-WindowsDebloat -LogCallback $logCb".into()); }
                            if ui.button("Restore Debloat Defaults").clicked() { self.run_ps("Restore Debloat", "Restore-WindowsDebloatDefaults -LogCallback $logCb".into()); }
                        });
                    }
                    Tab::Native => {
                        let busy = self.shared.lock().unwrap().native_busy;
                        ui.heading(if he { "בדיקות מהירות בלי PowerShell" } else { "Fast checks without PowerShell" });
                        ui.label(if he { "הבדיקות רצות בתוך התוכנה עצמה (Rust) ורק קוראות. התוצאות בקונסולה." } else { "These run inside this program (Rust) and only read. Results go to the console." });
                        if busy { ui.horizontal(|ui| { ui.spinner(); ui.label(if he { "בודק..." } else { "Checking..." }); }); }
                        ui.add_space(6.0);
                        ui.horizontal_wrapped(|ui| {
                            if ui.button(if he { "מצב מערכת" } else { "System snapshot" }).clicked() { self.run_native("System snapshot", native::system_snapshot); }
                            if ui.button(if he { "דיסקים ומקום פנוי" } else { "Disks and free space" }).clicked() { self.run_native("Disks", native::disks); }
                            if ui.button(if he { "תהליכים כבדים" } else { "Heaviest processes" }).clicked() { self.run_native("Top processes", native::top_processes); }
                        });
                        ui.separator();
                        ui.label(egui::RichText::new(if he { "סריקת פורטים" } else { "Port scan" }).strong());
                        ui.horizontal(|ui| {
                            ui.label(if he { "כתובת:" } else { "Host:" });
                            ui.add(egui::TextEdit::singleline(&mut self.nat_host).desired_width(160.0));
                            ui.label(if he { "פורטים:" } else { "Ports:" });
                            ui.add(egui::TextEdit::singleline(&mut self.nat_ports).desired_width(320.0));
                            if ui.button(if he { "סרוק" } else { "Scan" }).clicked() {
                                let host = self.nat_host.trim().to_string();
                                let ports = native::parse_ports(&self.nat_ports);
                                self.run_native("Port scan", move || native::port_scan(&host, &ports));
                            }
                        });
                        ui.separator();
                        ui.label(egui::RichText::new("SHA-256").strong());
                        ui.horizontal(|ui| {
                            ui.label(if he { "קובץ:" } else { "File:" });
                            ui.add(egui::TextEdit::singleline(&mut self.nat_file).desired_width(480.0));
                            if ui.button(if he { "חשב" } else { "Hash" }).clicked() {
                                let p = PathBuf::from(self.nat_file.trim().trim_matches('"'));
                                self.run_native("SHA-256", move || native::sha256_file(&p));
                            }
                        });
                        ui.separator();
                        ui.label(egui::RichText::new(if he { "קבצים ותיקיות גדולים" } else { "Largest files and folders" }).strong());
                        ui.horizontal(|ui| {
                            ui.label(if he { "תיקייה:" } else { "Folder:" });
                            ui.add(egui::TextEdit::singleline(&mut self.nat_dir).desired_width(480.0));
                            if ui.button(if he { "סרוק" } else { "Scan" }).clicked() {
                                let p = PathBuf::from(self.nat_dir.trim().trim_matches('"'));
                                self.run_native("Largest files", move || native::largest_files(&p));
                            }
                        });
                    }
                    Tab::Pro => {
                        self.load_pro();
                        let (items, loading, err) = {
                            let st = self.shared.lock().unwrap();
                            (st.pro_items.clone(), st.pro_loading, st.pro_error.clone())
                        };
                        ui.heading(if he { "כלי Pro" } else { "Pro Tools" });
                        ui.label(if he {
                            "כלי קריאה רק בודקים. כלי שינוי מציגים מה ישתנה ומבקשים אישור. הפלט מופיע בקונסולה."
                        } else {
                            "Read tools only look. Change tools show what they will change and ask first. Output goes to the console."
                        });
                        ui.add_space(6.0);
                        if loading { ui.horizontal(|ui| { ui.spinner(); ui.label(if he { "טוען כלים..." } else { "Loading tools..." }); }); }
                        if !err.is_empty() { ui.colored_label(egui::Color32::from_rgb(248, 113, 113), &err); }
                        let mut cats: Vec<String> = Vec::new();
                        for it in &items { if !cats.contains(&it.cat) { cats.push(it.cat.clone()); } }
                        ui.horizontal(|ui| {
                            ui.label(if he { "חיפוש:" } else { "Search:" });
                            let r = ui.add(egui::TextEdit::singleline(&mut self.pro_search).desired_width(320.0));
                            if self.pro_focus { r.request_focus(); self.pro_focus = false; }
                            egui::ComboBox::from_id_salt("pro_cat")
                                .selected_text(if self.pro_cat.is_empty() { if he { "כל הקטגוריות".to_string() } else { "All categories".to_string() } } else { self.pro_cat.clone() })
                                .show_ui(ui, |ui| {
                                    ui.selectable_value(&mut self.pro_cat, String::new(), if he { "כל הקטגוריות" } else { "All categories" });
                                    for c in &cats { ui.selectable_value(&mut self.pro_cat, c.clone(), c.as_str()); }
                                });
                            ui.checkbox(&mut self.pro_dry, if he { "הדמיה בלבד" } else { "Dry-run" });
                        });
                        let q = self.pro_search.to_lowercase();
                        let words: Vec<&str> = q.split_whitespace().collect();
                        let shown: Vec<&ProItem> = items.iter().filter(|it| {
                            (self.pro_cat.is_empty() || it.cat == self.pro_cat) && {
                                let hay = format!("{} {} {} {}", it.id, it.en, it.he, it.cat).to_lowercase();
                                words.iter().all(|w| hay.contains(w))
                            }
                        }).collect();
                        ui.label(format!("{} / {}", shown.len(), items.len()));
                        ui.add_space(4.0);
                        ui.columns(2, |cols| {
                            egui::ScrollArea::vertical().id_salt("pro_list").max_height(360.0).show(&mut cols[0], |ui| {
                                for it in &shown {
                                    let (tag, col) = match it.mode.as_str() {
                                        "change" => (if he { "שינוי" } else { "CHANGE" }, egui::Color32::from_rgb(251, 146, 60)),
                                        "launch" => (if he { "פותח" } else { "OPENS" }, egui::Color32::from_rgb(96, 165, 250)),
                                        _ => (if he { "קריאה" } else { "READ" }, egui::Color32::from_rgb(74, 222, 128)),
                                    };
                                    ui.horizontal(|ui| {
                                        ui.label(egui::RichText::new(tag).small().strong().color(col));
                                        let name = format!("{}{}", if he { &it.he } else { &it.en }, if it.sensitive { "  ⚠" } else { "" });
                                        if ui.selectable_label(self.pro_sel.as_deref() == Some(it.id.as_str()), name).clicked() {
                                            self.pro_sel = Some(it.id.clone());
                                            self.pro_args = it.params.iter().map(|p| (p.clone(), String::new())).collect();
                                            self.pro_confirm = false;
                                        }
                                    });
                                }
                            });
                            let ui = &mut cols[1];
                            let sel = self.pro_sel.as_ref().and_then(|id| items.iter().find(|x| &x.id == id)).cloned();
                            match sel {
                                None => { ui.label(if he { "בחר כלי מהרשימה." } else { "Pick a tool from the list." }); }
                                Some(it) => {
                                    ui.label(egui::RichText::new(if he { &it.he } else { &it.en }).strong().size(16.0));
                                    ui.label(egui::RichText::new(format!("{} | {} | {}", it.mode, it.cat, it.id)).small());
                                    if it.sensitive {
                                        ui.colored_label(egui::Color32::from_rgb(251, 191, 36), if he { "⚠ הפלט מכיל סודות. אל תשתף אותו." } else { "⚠ The output contains secrets. Do not share it." });
                                    }
                                    if it.mode == "change" && !it.plan.is_empty() {
                                        ui.add_space(4.0);
                                        ui.label(egui::RichText::new(if he { "מה ישתנה:" } else { "Plan:" }).strong());
                                        ui.label(egui::RichText::new(&it.plan).monospace().small());
                                    }
                                    for (k, v) in self.pro_args.iter_mut() {
                                        ui.horizontal(|ui| {
                                            ui.label(format!("{}:", k));
                                            let secret = k.contains("Pass") || k.contains("Secret") || k.ends_with("Key");
                                            ui.add(egui::TextEdit::singleline(v).password(secret).desired_width(260.0));
                                        });
                                    }
                                    ui.add_space(6.0);
                                    let args = self.pro_args.clone();
                                    if self.pro_confirm {
                                        ui.colored_label(egui::Color32::from_rgb(251, 146, 60), if he { "הכלי ישנה את המחשב לפי התוכנית למעלה. להמשיך?" } else { "This changes the PC as the plan above says. Continue?" });
                                        ui.horizontal(|ui| {
                                            if ui.button(if he { "כן, הרץ" } else { "Yes, run it" }).clicked() { self.run_pro(&it, false, &args); self.pro_confirm = false; }
                                            if ui.button(if he { "ביטול" } else { "Cancel" }).clicked() { self.pro_confirm = false; }
                                        });
                                    } else {
                                        ui.horizontal(|ui| {
                                            if ui.button(if he { "הרצה" } else { "Run" }).clicked() {
                                                if it.mode == "change" && !self.pro_dry { self.pro_confirm = true; } else { self.run_pro(&it, self.pro_dry, &args); }
                                            }
                                            if it.mode == "change" && ui.button(if he { "הצגת התוכנית" } else { "Preview plan" }).clicked() {
                                                self.run_pro(&it, true, &args);
                                            }
                                        });
                                    }
                                }
                            }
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
            if let Some(parent1) = dir.parent() {
                if parent1.join("modules").exists() {
                    return parent1.to_path_buf();
                }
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
